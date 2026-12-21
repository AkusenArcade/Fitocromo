--!strict
-- The video on the session bus while one is shown (MPRIS): Bioma's media
-- cell shows it and the media keys drive it. Off the bus when a picture
-- is shown, so a still never stands as a player.
local g = require("@genoma")
local thumbnails = require("@genoma/thumbnails")
local walk = require("core/walk")
local play = require("ui/play")

local M = {}

local ROOT = "org.mpris.MediaPlayer2"
local PLAYER = "org.mpris.MediaPlayer2.Player"
local player = play.player
local v = g.dbus.variant

local function us(seconds: number?): number return math.floor((seconds or 0) * 1e6) end

local function status(): string
    if player.playing then return "Playing" end
    if player.state == "paused" then return "Paused" end
    return "Stopped"
end

-- A file:// URI of a path, its odd bytes escaped.
local function uri(path: string): string
    return "file://" .. string.gsub(path, "[^%w%-%._~/]", function(c: string) return string.format("%%%02X", string.byte(c)) end)
end

local track = 0
local function metadata(): { [string]: any }
    local path = walk.current.value
    local out: { [string]: any } = {
        ["mpris:trackid"] = v("o", `/dev/akusen/fitocromo/track/{track}`),
        ["xesam:title"] = v("s", walk.name(path)),
        ["xesam:url"] = v("s", uri(path)),
    }
    if player.duration then out["mpris:length"] = v("x", us(player.duration)) end
    local art = thumbnails:of(path, { size = "large" })
    if art then out["mpris:artUrl"] = v("s", uri(art)) end
    return out
end

local function serve(): any
    local function can(): boolean return true end
    return g.dbus.serve {
        bus = "session",
        name = "org.mpris.MediaPlayer2.fitocromo",
        path = "/org/mpris/MediaPlayer2",
        queue = true,
        interfaces = {
            [ROOT] = {
                methods = {
                    Raise = { args = "", returns = "", call = function() end },
                    Quit = { args = "", returns = "", call = function() end },
                },
                properties = {
                    CanQuit = { signature = "b", get = function() return false end },
                    CanRaise = { signature = "b", get = function() return false end },
                    HasTrackList = { signature = "b", get = function() return false end },
                    Identity = { signature = "s", get = function() return "Fitocromo" end },
                    DesktopEntry = { signature = "s", get = function() return "dev.akusen.fitocromo" end },
                    SupportedUriSchemes = { signature = "as", get = function() return g.array({ "file" }) end },
                    SupportedMimeTypes = { signature = "as", get = function() return g.array({}) end },
                },
            },
            [PLAYER] = {
                methods = {
                    Next = { args = "", returns = "", call = function() walk.go(1) end },
                    Previous = { args = "", returns = "", call = function() walk.go(-1) end },
                    Pause = { args = "", returns = "", call = function() player:pause() end },
                    Play = { args = "", returns = "", call = function() player:play() end },
                    PlayPause = { args = "", returns = "", call = function() play.toggle() end },
                    Stop = { args = "", returns = "", call = function() player:pause() end },
                    Seek = { args = "x", returns = "", call = function(by: number) play.seek_by(by / 1e6) end },
                    SetPosition = { args = "ox", returns = "", call = function(_: string, at: number) play.seek_to(at / 1e6, true) end },
                    OpenUri = { args = "s", returns = "", call = function() end },
                },
                properties = {
                    PlaybackStatus = { signature = "s", get = status },
                    Rate = { signature = "d", get = function() return player.rate end, set = function(r: number) player.rate = math.clamp(r, 0.25, 4) end },
                    MinimumRate = { signature = "d", get = function() return 0.25 end },
                    MaximumRate = { signature = "d", get = function() return 4 end },
                    Metadata = { signature = "a{sv}", get = metadata },
                    Volume = { signature = "d", get = function() return player.volume end, set = function(x: number) player.volume = math.clamp(x, 0, 1) end },
                    Position = { signature = "x", get = function() return us(player.position) end },
                    CanGoNext = { signature = "b", get = function() return walk.beside(1) ~= nil end },
                    CanGoPrevious = { signature = "b", get = function() return walk.beside(-1) ~= nil end },
                    CanPlay = { signature = "b", get = can },
                    CanPause = { signature = "b", get = can },
                    CanSeek = { signature = "b", get = can },
                    CanControl = { signature = "b", get = can },
                },
                signals = { Seeked = "x" },
            },
        },
    }
end

local served: any = nil

g.effect(function()
    local video = walk.video.value
    g.untracked(function()
        if video and served == nil then
            served = serve()
        elseif not video and served ~= nil then
            served:close()
            served = nil
        end
    end)
end)

local function changed(names: { string })
    if served then served:changed(PLAYER, names) end
end

g.watch(function() return status() end, function() changed({ "PlaybackStatus" }) end)
g.watch(function() return { walk.current.value, player.duration } end, function()
    track += 1
    changed({ "Metadata", "CanGoNext", "CanGoPrevious" })
end)
g.watch(function() return player.volume end, function() changed({ "Volume" }) end)
g.watch(function() return player.rate end, function() changed({ "Rate" }) end)

play.on_seeked = function(at: number)
    if served then served:emit(PLAYER, "Seeked", us(at)) end
end

g.cleanup(function()
    if served then served:close() end
end)

return M
