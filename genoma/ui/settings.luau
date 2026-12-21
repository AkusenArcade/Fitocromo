--!strict
-- Fitocromo's own choices, from the round button with its glyph in the
-- bottom right corner (the suite's place for them): the slideshow's
-- seconds, what is around a picture, a video that starts again, and
-- whether it is what opens pictures and videos.
local g = require("@genoma")
local walk = require("core/walk")
local config = require("core/config")
local desktop = require("core/desktop")
local look = require("ui/look")
local ui = require("ui/controls")

local M = {}

M.open = g.signal(false)

local WIDTH = 350
local LABEL_W = 110

local function row(name: string, control: any, present: (() -> boolean)?): any
    return g.box {
        present = present,
        direction = "row",
        align = "center",
        gap = 12,
        height = 32,
        g.box { width = LABEL_W, ui.label(name) },
        control,
    }
end

-- `t`: area(), awake(), on_hold(inside).
function M.new(t: { [string]: any }): (any, any)
    local seconds: { { [string]: any } } = {}
    for _, s in config.SLIDESHOW do table.insert(seconds, { key = s, label = `{s} s` }) end
    local cell = g.box {
        overlay = true,
        left = 0,
        top = 0,
        present = function() return M.open.value end,
        width = function() return t.area().w end,
        height = function() return t.area().h - look.cell_height - look.margin_edge * 2 - 8 end,
        direction = "column",
        justify = "end",
        align = "end",
        padding_right = look.margin_edge * 2,
        g.capsule {
            id = "settings-cell",
            width = WIDTH,
            direction = "column",
            align = "stretch",
            gap = 6,
            padding = 14,
            radius = look.round(look.radius_panel),
            fill = look.glass_over,
            rim_top = look.rim,
            rim_bottom = look.line,
            backdrop_blur = look.glass_blur,
            on_hover = function(inside: boolean) t.on_hold(inside) end,
            row("Slideshow", ui.segmented {
                id = "slideshow-seconds",
                options = seconds,
                current = function() return config.get("slideshow") end,
                on_choose = function(s: number) config.set("slideshow", s) end,
            }),
            row("Around", ui.segmented {
                id = "background",
                options = { { key = "theme", label = "Theme" }, { key = "black", label = "Black" } },
                current = function() return config.get("background") end,
                on_choose = function(k: string) config.set("background", k) end,
            }),
            row("Loop videos", ui.switch {
                id = "switch-loop",
                name = "A video starts again at its end",
                on = function() return config.get("loop") end,
                on_toggle = function(on: boolean) config.set("loop", on) end,
            }),
            row("Default", ui.switch {
                id = "switch-default",
                name = "Pictures and videos open here",
                on = desktop.is_default,
                on_toggle = desktop.set_default,
            }, desktop.can_be_default),
        },
    }
    local button = ui.round {
        id = "settings",
        name = "Fitocromo",
        glyph = "fitocromo",
        glyph_size = 20,
        lit = function() return M.open.value end,
        on_click = function() M.open.value = not g.untracked(function() return M.open.value end) end,
        props = {
            overlay = true,
            attach = "corner",
            offset_x = function() return t.area().w - look.cell_height - look.margin_edge * 2 end,
            offset_y = function() return t.area().h - look.cell_height - look.margin_edge * 2 end,
            backdrop_blur = look.glass_blur,
            present = function() return walk.current.value ~= "" or M.open.value end,
            opacity = function() return if t.awake() then 1 else 0 end,
            transition = { opacity = "ui_change" },
        },
    }
    return cell, button
end

return M
