--!strict
-- The neighbours, above the foot while the controls are out: their
-- thumbnails, the one shown in the middle marked in the secondary colour
-- (what is chosen), a click to go to one. Pictures only: over a video the
-- room above its line is the frame at the pointer's.
local g = require("@genoma")
local thumbnails = require("@genoma/thumbnails")
local walk = require("core/walk")
local look = require("ui/look")

local M = {}

local SIZE = 52
local GAP = 6
local MOST = 7

local function thumb(path: string): any
    local over = g.signal(false)
    local src = g.computed(function(): string
        local e = walk.entry(path)
        return thumbnails:of(path, { size = "normal", modified = if e then e.modified else nil, mime = if e then e.mime else nil }) or ""
    end)
    local function chosen(): boolean return walk.current.value == path end
    return g.capsule {
        role = "button",
        name = walk.name(path),
        width = SIZE,
        height = SIZE,
        padding = 2,
        radius = look.round(look.radius_well + 2),
        fill = look.glass_over,
        rim_top = function() return if chosen() then look.secondary() elseif over.value then look.rim() else look.line() end,
        rim_bottom = function() return if chosen() then look.secondary() else look.line() end,
        opacity = function() return if chosen() or over.value then 1 else 0.72 end,
        transition = { opacity = "ui_change", rim_top = "ui_change", rim_bottom = "ui_change" },
        on_hover = function(on: boolean) over.value = on end,
        on_press = function() end,
        on_click = function(button: number)
            if button == 272 then walk.current.value = path end
        end,
        g.image {
            width = SIZE - 4,
            height = SIZE - 4,
            radius = look.round(look.radius_well),
            fit = "cover",
            src = function() return src.value end,
        },
    }
end

-- `t`: area(), awake(), on_hold(inside).
function M.new(t: { [string]: any }): any
    -- As many each side as the room holds, the one shown in the middle.
    local shown = g.computed(function(): { string }
        local list = walk.list.value
        local i = walk.index.value
        if i == nil or #list < 2 then return {} end
        local side = math.clamp(math.floor(((t.area().w * 0.7) / (SIZE + GAP) - 1) / 2), 1, MOST)
        local out: { string } = {}
        for k = i - side, i + side do
            if list[k] then table.insert(out, list[k]) end
        end
        return out
    end)
    -- Kept in the middle: the room left by the missing ones before the
    -- first, so the one shown stays under the foot's centre.
    local function shift(): number
        local list = walk.list.value
        local i = walk.index.value
        if i == nil then return 0 end
        local side = math.clamp(math.floor(((t.area().w * 0.7) / (SIZE + GAP) - 1) / 2), 1, MOST)
        local before = math.min(side, i - 1)
        local after = math.min(side, #list - i)
        return (after - before) * (SIZE + GAP) / 2
    end
    return g.box {
        overlay = true,
        attach = "corner",
        offset_x = function() return shift() end,
        offset_y = function() return t.area().h - look.cell_height - look.margin_edge * 2 - 10 - SIZE end,
        width = function() return t.area().w end,
        direction = "row",
        justify = "center",
        present = function() return not walk.video.value and #shown.value > 0 end,
        opacity = function() return if t.awake() then 1 else 0 end,
        transition = { opacity = "ui_change" },
        g.each {
            id = "strip",
            direction = "row",
            gap = GAP,
            on_hover = function(inside: boolean) t.on_hold(inside) end,
            items = function() return shown.value end,
            key = function(p: string) return p end,
            row = function(p: any) return thumb(g.untracked(p)) end,
        },
    }
end

return M
