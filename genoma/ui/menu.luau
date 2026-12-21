--!strict
-- What can be done with the file shown (core/actions), as a cell: from its
-- round button bottom left, or where the pointer is for a right click.
-- "Open with" and "Send to" open their lists in place.
local g = require("@genoma")
local walk = require("core/walk")
local actions = require("core/actions")
local look = require("ui/look")
local ui = require("ui/controls")

local M = {}

local WIDTH = 240

-- Where it is: nil closed; at = { x, y } for the pointer, else from the
-- button.
M.at = g.signal(nil :: { x: number, y: number }?)
M.open = g.signal(false)
local unfolded = g.signal("")

function M.show(at: { x: number, y: number }?)
    unfolded.value = ""
    M.at.value = at
    M.open.value = true
end
function M.close() M.open.value = false end

local function row(t: { [string]: any }): any
    local over = g.signal(false)
    return g.capsule {
        id = t.id,
        role = "button",
        name = t.label,
        height = look.row_height,
        direction = "row",
        align = "center",
        justify = "between",
        padding_x = 12,
        radius = look.round(look.row_height / 2),
        fill = function() return if over.value then look.hovered() else look.CLEAR end,
        transition = { fill = "ui_change" },
        on_hover = function(on: boolean) over.value = on end,
        on_press = function() end,
        on_click = function(button: number)
            if button ~= 272 then return end
            t.act()
        end,
        g.text {
            text = t.label,
            max_width = WIDTH - 60,
            color = function() return if t.danger then look.alert() else look.text() end,
            font = look.expressive,
            size = look.font_menu,
        },
        g.text {
            present = t.keys ~= nil or t.more ~= nil,
            text = function() return if t.more then (if t.more() then "‹" else "›") else t.keys or "" end,
            color = look.text_faint,
            font = look.technical,
            size = look.font_meta,
        },
    }
end

-- A list in place, under its row.
local function sublist(name: string, items: () -> { any }, label: (any) -> string, act: (any) -> ()): any
    return g.each {
        direction = "column",
        align = "stretch",
        gap = 2,
        padding_left = 12,
        items = function(): { any }
            if unfolded.value ~= name then return {} end
            return items()
        end,
        key = function(a: any) return label(a) end,
        row = function(a: any)
            local item = g.untracked(a)
            return row {
                label = label(item),
                act = function()
                    M.close()
                    act(item)
                end,
            }
        end,
    }
end

local function fold(name: string): () -> ()
    return function() unfolded.value = if unfolded.value == name then "" else name end
end

-- `t`: area().
function M.cell(t: { [string]: any }): any
    local function path(): string return g.untracked(function() return walk.current.value end) end
    local tall = g.signal(0)
    local function x(): number
        local at = M.at.value
        if at == nil then return look.margin_edge * 2 end
        return math.clamp(at.x, 8, math.max(8, t.area().w - WIDTH - 8))
    end
    local function y(): number
        local at = M.at.value
        local h = tall.value
        if at == nil then return t.area().h - look.cell_height - look.margin_edge * 2 - 8 - h end
        return math.clamp(at.y, 8, math.max(8, t.area().h - h - 8))
    end
    return g.capsule {
        id = "actions-cell",
        overlay = true,
        attach = "corner",
        present = function() return M.open.value and walk.current.value ~= "" end,
        offset_x = x,
        offset_y = y,
        width = WIDTH,
        direction = "column",
        align = "stretch",
        gap = 2,
        padding = 8,
        radius = look.round(look.radius_panel),
        fill = look.glass_over,
        rim_top = look.rim,
        rim_bottom = look.line,
        backdrop_blur = look.glass_blur,
        on_size = function(_: number, h: number) tall.value = h end,
        row {
            id = "open-with",
            label = "Open with",
            more = function() return unfolded.value == "open" end,
            act = fold("open"),
        },
        sublist("open", function() return actions.openers(walk.current.value) end, function(a: any) return a.name end, function(a: any)
            actions.open_with(a, path())
        end),
        row {
            id = "show-in-folder",
            label = "Show in folder",
            act = function()
                M.close()
                actions.show_in_folder(path())
            end,
        },
        row {
            id = "copy",
            label = "Copy",
            keys = "CTRL C",
            act = function()
                M.close()
                actions.copy(path())
            end,
        },
        g.box {
            present = function() return #actions.devices() > 0 end,
            direction = "column",
            align = "stretch",
            gap = 2,
            row {
                id = "send-to",
                label = "Send to",
                more = function() return unfolded.value == "send" end,
                act = fold("send"),
            },
            sublist("send", actions.devices, function(d: any) return d.alias end, function(d: any) actions.send(d, path()) end),
        },
        g.box {
            present = function() return not walk.video.value end,
            row {
                id = "wallpaper",
                label = "Set as wallpaper",
                act = function()
                    M.close()
                    actions.wallpaper(path())
                end,
            },
        },
        row {
            id = "trash",
            label = "Move to trash",
            keys = "DEL",
            danger = true,
            act = function()
                M.close()
                actions.trash(path())
            end,
        },
    }
end

-- What is said of what was done: top centre, for a moment.
function M.notice(t: { [string]: any }): any
    return g.box {
        overlay = true,
        attach = "corner",
        offset_x = 0,
        offset_y = look.margin_edge * 2,
        width = function() return t.area().w end,
        direction = "row",
        justify = "center",
        present = function() return actions.notice.value ~= nil end,
        g.capsule {
            id = "notice",
            height = look.cell_height,
            direction = "row",
            align = "center",
            padding_x = 18,
            radius = look.round(look.cell_height / 2),
            fill = look.glass_over,
            rim_top = look.rim,
            rim_bottom = look.line,
            backdrop_blur = look.glass_blur,
            g.text {
                text = function()
                    local n = actions.notice.value
                    return if n then n.text else ""
                end,
                max_width = function() return t.area().w - 80 end,
                color = look.text,
                font = look.expressive,
                size = look.font_text,
            },
        },
    }
end

-- The round buttons, bottom left: what it is, what can be done.
function M.buttons(t: { [string]: any }): any
    return g.box {
        overlay = true,
        attach = "corner",
        offset_x = look.margin_edge * 2,
        offset_y = function() return t.area().h - look.cell_height - look.margin_edge * 2 end,
        direction = "row",
        gap = 8,
        present = function() return walk.current.value ~= "" end,
        opacity = function() return if t.awake() then 1 else 0 end,
        transition = { opacity = "ui_change" },
        on_hover = function(inside: boolean) t.on_hold(inside) end,
        ui.round {
            id = "info",
            name = "What it is",
            glyph = "info",
            lit = t.info_open,
            on_click = t.on_info,
            props = { backdrop_blur = look.glass_blur },
        },
        ui.round {
            id = "actions",
            name = "What can be done",
            glyph = "actions",
            lit = function() return M.open.value and M.at.value == nil end,
            on_click = function()
                if M.open.value and M.at.value == nil then M.close() else M.show(nil) end
            end,
            props = { backdrop_blur = look.glass_blur },
        },
    }
end

return M
