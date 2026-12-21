--!strict
-- What comes with the pointer and goes after it: at the foot, the picture's
-- name and where it is among the others, between the ways to the one
-- before and the one after; in the top right corner, the slideshow and the
-- whole screen.
local g = require("@genoma")
local walk = require("core/walk")
local look = require("ui/look")
local ui = require("ui/controls")

local M = {}

-- `t`: awake(), area(), full(), on_full(), showing(), on_show(),
-- on_active() as the pointer moves over them, on_hold(inside) as it comes
-- and goes.
function M.new(t: { [string]: any }): any
    local function place(): string
        local i, n = walk.index.value, #walk.list.value
        return if i then `{i} / {n}` elseif n > 0 then `– / {n}` else ""
    end
    local foot = g.box {
        overlay = true,
        attach = "corner",
        offset_x = 0,
        offset_y = function() return t.area().h - look.cell_height - look.margin_edge * 2 end,
        width = function() return t.area().w end,
        direction = "row",
        justify = "center",
        present = function() return walk.current.value ~= "" and not walk.video.value end,
        g.capsule {
            id = "foot",
            on_move = function() t.on_active() end,
            on_hover = function(inside: boolean) t.on_hold(inside) end,
            height = look.cell_height,
            direction = "row",
            align = "center",
            gap = 10,
            opacity = function() return if t.awake() then 1 else 0 end,
            transition = { opacity = "ui_change" },
            ui.round {
                id = "previous",
                name = "Previous",
                glyph = "chevron-left",
                disabled = function() return walk.beside(-1) == nil end,
                on_click = function() walk.go(-1) end,
            },
            -- The plate behind the name and the place: no rim, just enough
            -- background to read them over any picture.
            g.capsule {
                height = look.cell_height,
                direction = "row",
                align = "center",
                gap = 10,
                padding_x = 16,
                radius = look.round(look.cell_height / 2),
                fill = look.glass_over,
                backdrop_blur = look.glass_blur,
                g.text {
                    text = function() return walk.name(walk.current.value) end,
                    max_width = function() return math.max(60, math.min(t.area().w * 0.5, t.area().w - 400)) end,
                    ellipsize = "middle",
                    color = look.text,
                    font = look.expressive,
                    size = look.font_text,
                },
                g.text { text = place, color = look.text_faint, font = look.technical, size = look.font_meta, tabular = true },
            },
            ui.round {
                id = "next",
                name = "Next",
                glyph = "chevron-right",
                disabled = function() return walk.beside(1) == nil end,
                on_click = function() walk.go(1) end,
            },
        },
    }
    local corner = g.box {
        overlay = true,
        attach = "corner",
        offset_x = function() return t.area().w - look.cell_height * 2 - 8 - look.margin_edge * 2 end,
        offset_y = look.margin_edge * 2,
        direction = "row",
        gap = 8,
        opacity = function() return if t.awake() then 1 else 0 end,
        transition = { opacity = "ui_change" },
        on_hover = function(inside: boolean) t.on_hold(inside) end,
        ui.round {
            id = "slideshow",
            name = "Slideshow",
            glyph = "carousel",
            lit = t.showing,
            disabled = function() return #walk.list.value < 2 end,
            on_click = t.on_show,
            props = { backdrop_blur = look.glass_blur },
        },
        ui.round {
            id = "fullscreen",
            name = "Whole screen",
            glyph = "fullscreen",
            lit = t.full,
            on_click = t.on_full,
            props = { backdrop_blur = look.glass_blur },
        },
    }
    return foot, corner
end

return M
