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
local strip = require("ui/strip")
local info = require("ui/info")
local menu = require("ui/menu")
local actions = require("core/actions")
local config = require("core/config")
local settings = require("ui/settings")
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
local function out(): boolean
    return awake.value or held.value or play.tracks_open.value or info.open.value or menu.open.value or settings.open.value
end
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

-- One cell at a time, bottom left.
local function toggle_info()
    menu.close()
    info.open.value = not g.untracked(function() return info.open.value end)
end
local function show_menu(at: { x: number, y: number }?)
    info.open.value = false
    play.tracks_open.value = false
    menu.show(at)
end

-- ---- Slideshow: each picture for a while, each video played through, round
-- and round.
local showing = g.signal(false)
local function toggle_show() showing.value = not g.untracked(function() return showing.value end) end
local function next_slide()
    local to = walk.beside(1)
    if to then walk.current.value = to else walk.first() end
end
local slide: any = nil
g.effect(function()
    local on = showing.value
    local _ = walk.current.value
    local video = walk.video.value
    local state = view.state()
    g.untracked(function()
        if slide then
            slide:stop()
            slide = nil
        end
        if on and not video and state ~= "loading" and state ~= "empty" then slide = g.after(config.get("slideshow"), next_slide) end
    end)
end)
g.watch(function() return play.player.state end, function(state: string)
    if state == "ended" and g.untracked(function() return showing.value and walk.video.value end) then next_slide() end
end)

g.watch(function() return menu.open.value end, function(on: boolean)
    if on then info.open.value = false end
end)
-- The right side's cells, one at a time too.
g.watch(function() return settings.open.value end, function(on: boolean)
    if on then play.tracks_open.value = false end
end)
g.watch(function() return play.tracks_open.value end, function(on: boolean)
    if on then settings.open.value = false end
end)
-- A video starts again at its end, if so chosen (not in a slideshow).
g.effect(function()
    local loop = config.get("loop") and not showing.value
    g.untracked(function() play.player.loop = loop end)
end)

-- What Escape closes, the nearest first.
local function escape(): boolean
    if menu.open.value then menu.close()
    elseif info.open.value then info.open.value = false
    elseif settings.open.value then settings.open.value = false
    elseif play.tracks_open.value then play.tracks_open.value = false
    elseif showing.value then showing.value = false
    elseif full.value then full.value = false
    else return false
    end
    return true
end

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
    if name == "Escape" then
        g.untracked(escape)
        return
    end
    local path = g.untracked(function() return walk.current.value end)
    if mods.ctrl and name == "c" then
        if path ~= "" then actions.copy(path) end
        return
    end
    if name == "Delete" then
        if path ~= "" then actions.trash(path) end
        return
    end
    if name == "i" then toggle_info() return end
    if name == "s" then toggle_show() return end
    if g.untracked(function() return walk.video.value end) and video_key(name, mods) then return end
    if name == "Right" or name == "Page_Down" or name == "space" then walk.go(1)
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
    end
end

local foot, corner = foot_ui.new {
    awake = out,
    area = function() return view.area.value end,
    full = function() return full.value end,
    on_full = toggle_full,
    on_active = active,
    on_hold = hold,
    showing = function() return showing.value end,
    on_show = toggle_show,
}

local area = function() return view.area.value end
local settings_cell, settings_button = settings.new { area = area, awake = out, on_hold = hold }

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
        fill = function() return if config.get("background") == "black" then "#000000" else look.background() end,
        rim_top = look.CLEAR,
        rim_bottom = look.CLEAR,
        direction = "column",
        align = "stretch",
        catch = true,
        on_key = key,
        -- A slideshow keeps the session awake, as a video playing does.
        inhibit_idle = function() return showing.value end,
        view.new {
            on_active = active,
            awake = out,
            on_full = toggle_full,
            on_menu = function(x: number, y: number) show_menu({ x = x, y = y }) end,
            on_click = function() menu.close() end,
        },
        strip.new { area = area, awake = out, on_hold = hold },
        foot,
        play.foot {
            area = function() return view.area.value end,
            awake = out,
            on_active = active,
            on_hold = hold,
        },
        play.tracks { area = area },
        play.notice(),
        menu.buttons {
            area = area,
            awake = out,
            on_hold = hold,
            info_open = function() return info.open.value end,
            on_info = toggle_info,
        },
        info.cell { area = area, picture = view.picture, player = play.player },
        menu.cell { area = area },
        menu.notice { area = area },
        settings_cell,
        settings_button,
        corner,
    },
}
