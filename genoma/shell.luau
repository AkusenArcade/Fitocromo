--!strict
-- Fitocromo, the suite's picture and video viewer (docs/plan.md).
--
--   fitocromo [file or folder …]          (the launcher)
--   genoma ipc fitocromo open <path>      (GENOMA_IPC=fitocromo: one window)
local g = require("@genoma")
-- The app's own drawings, by name (ui/controls.luau's glyph: "icons/…").
g.icon_dir(g.dir)
local walk = require("core/walk")
local look = require("ui/look")
local view = require("ui/view")
local play = require("ui/play")
local foot_ui = require("ui/foot")
-- On the bus while a video is shown.
require("core/mpris")

-- What the launcher asks: "f:/a/file" or "d:/a/folder", a line each.
do
    local asked: { string } = {}
    for line in string.gmatch(g.env("FITOCROMO_OPEN") or "", "[^\n]+") do table.insert(asked, line) end
    walk.open(asked)
end

-- Another file asked for while it is open: shown here, the window raised.
-- `open TOKEN LINE`: TOKEN the launcher's activation token ("-" for none),
-- LINE as FITOCROMO_OPEN's (spaces in it are its own).
g.ipc("fitocromo", {
    open = function(token: string, ...: string): string
        local line = table.concat({ ... }, " ")
        if line ~= "" then walk.open({ line }) end
        if token and token ~= "-" then g.activate(token) end
        return "ok"
    end,
})

-- The controls come with the pointer and go 2 s after it stops.
local REST = 2
local awake = g.signal(false)
-- The pointer over the controls keeps them.
local held = g.signal(false)
local function hold(inside: boolean) held.value = inside end
-- Whether the controls are out.
local function out(): boolean return awake.value or held.value or play.tracks_open.value end
local sleeping: any = nil
local function active()
    if sleeping then sleeping:stop() end
    if not g.untracked(function() return awake.value end) then awake.value = true end
    sleeping = g.after(REST, function()
        sleeping = nil
        awake.value = false
    end)
end

local full = g.signal(false)
local function toggle_full() full.value = not g.untracked(function() return full.value end) end

-- A video's keys; true when the key was one.
local function video_key(name: string, mods: any): boolean
    if mods.ctrl then
        if name == "Right" then walk.go(1) return true end
        if name == "Left" then walk.go(-1) return true end
        return false
    end
    if name == "space" or name == "k" then play.toggle()
    elseif name == "Right" then play.seek_by(5)
    elseif name == "Left" then play.seek_by(-5)
    elseif name == "Up" then play.volume_by(0.05)
    elseif name == "Down" then play.volume_by(-0.05)
    elseif name == "m" then play.mute()
    elseif name == "bracketleft" then play.rate_by(-1)
    elseif name == "bracketright" then play.rate_by(1)
    elseif name == "comma" then play.step(-1)
    elseif name == "period" then play.step(1)
    elseif name == "Home" then play.seek_to(0, true)
    else return false
    end
    active()
    return true
end

local function key(name: string, _: string?, mods: any)
    if mods.logo then return end
    if g.untracked(function() return walk.video.value end) and video_key(name, mods) then return end
    if name == "Escape" and g.untracked(function() return play.tracks_open.value end) then play.tracks_open.value = false
    elseif name == "Right" or name == "Page_Down" or name == "space" then walk.go(1)
    elseif name == "Left" or name == "Page_Up" or name == "BackSpace" then walk.go(-1)
    elseif name == "Home" then walk.first()
    elseif name == "End" then walk.last()
    elseif name == "plus" or name == "equal" or name == "KP_Add" then view.zoom_by(1.25)
    elseif name == "minus" or name == "KP_Subtract" then view.zoom_by(1 / 1.25)
    elseif name == "0" or name == "KP_0" then view.fit()
    elseif name == "1" or name == "KP_1" then view.actual()
    elseif name == "r" then view.turn(1)
    elseif name == "R" then view.turn(-1)
    elseif name == "f" or name == "F11" then toggle_full()
    elseif name == "Escape" and g.untracked(function() return full.value end) then full.value = false
    end
end

local foot, corner = foot_ui.new {
    awake = out,
    area = function() return view.area.value end,
    full = function() return full.value end,
    on_full = toggle_full,
    on_active = active,
    on_hold = hold,
}

return g.window {
    title = function()
        local c = walk.current.value
        return if c ~= "" then walk.name(c) else "Fitocromo"
    end,
    app_id = "dev.akusen.fitocromo",
    width = 1100,
    height = 750,
    min = { 360, 280 },
    fullscreen = function() return full.value end,
    on_fullscreen = function(on: boolean) full.value = on end,
    on_close = function()
        play.close()
        g.quit()
    end,
    g.capsule {
        grow = 1,
        radius = 0,
        -- Opaque: how much of the desktop shows through a window is the
        -- compositor's to say.
        fill = look.background,
        rim_top = look.CLEAR,
        rim_bottom = look.CLEAR,
        direction = "column",
        align = "stretch",
        catch = true,
        on_key = key,
        view.new {
            on_active = active,
            awake = out,
            on_full = toggle_full,
        },
        foot,
        play.foot {
            area = function() return view.area.value end,
            awake = out,
            on_active = active,
            on_hold = hold,
        },
        play.tracks { area = function() return view.area.value end },
        play.notice(),
        corner,
    },
}
