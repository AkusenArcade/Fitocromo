--!strict
-- What can be done with the file shown: opened with another program,
-- shown in its folder, copied, sent to a device nearby, made the
-- wallpaper, thrown away. Each says how it went in a notice.
local g = require("@genoma")
local apps = require("@genoma/apps")
local mime = require("@genoma/mime")
local files = require("@genoma/files")
local clipboard = require("@genoma/clipboard")
local walk = require("core/walk")

local M = {}

-- ---- Said ----------------------------------------------------------------------------

export type Notice = { text: string, id: number }
M.notice = g.signal(nil :: Notice?)
local said = 0
function M.say(text: string)
    said += 1
    local id = said
    M.notice.value = { text = text, id = id }
    g.after(3.5, function()
        local n = g.untracked(function() return M.notice.value end)
        if n and n.id == id then M.notice.value = nil end
    end)
end

-- A file:// URI of a path, its odd bytes escaped.
function M.uri(path: string): string
    return "file://" .. string.gsub(path, "[^%w%-%._~/]", function(c: string) return string.format("%%%02X", string.byte(c)) end)
end

-- The genoma to ask other programs with (the one running this, by name).
local function genoma(): string
    local bin = g.env("FITOCROMO_GENOMA")
    return if bin and bin ~= "" then bin else "genoma"
end

-- ---- Open with ----------------------------------------------------------------------

-- The programs that open it, the default first, without this one.
function M.openers(path: string): { any }
    local out = {}
    local ok, list = pcall(function() return mime:apps(walk.kind(path)) end)
    if not ok then return out end
    for _, a in list do
        if a.id ~= "dev.akusen.fitocromo" then table.insert(out, a) end
    end
    return out
end

function M.open_with(app: any, path: string)
    apps:launch(app.id, nil, { path })
end

-- ---- Show in folder ------------------------------------------------------------------

-- The file manager the session names (FileManager1: Rizoma, Nautilus…),
-- the file chosen in its folder.
function M.show_in_folder(path: string)
    g.dbus.call {
        bus = "session",
        destination = "org.freedesktop.FileManager1",
        path = "/org/freedesktop/FileManager1",
        interface = "org.freedesktop.FileManager1",
        method = "ShowItems",
        signature = "ass",
        args = { g.array({ M.uri(path) }), "" },
        reply = function(ok: boolean)
            if not ok then M.say("No file manager answered") end
        end,
    }
end

-- ---- Copy --------------------------------------------------------------------------

-- A picture: its content, for pasting into a document, and the file, for
-- pasting into a folder. A video: the file.
function M.copy(path: string)
    local uri = M.uri(path)
    local kind = walk.kind(path)
    if string.sub(kind, 1, 6) == "image/" and not walk.is_video(path) then
        -- The picture as the file is (PNG, JPEG…), and the file.
        local ok = pcall(function() clipboard:set({ kind }, path) end)
        if ok then
            M.say("Picture copied")
            return
        end
    end
    clipboard:offer {
        ["text/uri-list"] = uri .. "\r\n",
        ["x-special/gnome-copied-files"] = "copy\n" .. uri,
        ["text/plain;charset=utf-8"] = path,
        ["text/plain"] = path,
        ["UTF8_STRING"] = path,
    }
    M.say("File copied")
end

-- ---- Nearby ------------------------------------------------------------------------

-- The devices Bioma's nearby cell sees (it writes them to the runtime
-- folder); none without Bioma or without that cell.
local runtime = g.env("XDG_RUNTIME_DIR") or "/tmp"
local nearby_file = g.file { path = runtime .. "/bioma-nearby.json", watch = true }

function M.devices(): { any }
    local text = nearby_file.text
    if not text or text == "" then return {} end
    local ok, parsed = pcall(g.json.decode, text)
    if not ok or type(parsed) ~= "table" or type(parsed.devices) ~= "table" then return {} end
    return parsed.devices
end

function M.send(device: any, path: string)
    local answer = ""
    g.process {
        command = { genoma(), "ipc", "nearby", "send", device.id, path },
        env = { GENOMA_IPC = "bioma" },
        on_line = function(line: string) answer = line end,
        on_exit = function(code: number)
            if code == 0 and string.find(answer, "sending", 1, true) then
                M.say(`Sending to {device.alias}`)
            else
                M.say(`Not sent to {device.alias}: {if answer ~= "" then answer else "Bioma did not answer"}`)
            end
        end,
    }
end

-- ---- Wallpaper ---------------------------------------------------------------------

-- Bioma's wallpaper, by its IPC.
function M.wallpaper(path: string)
    local answer = ""
    g.process {
        command = { genoma(), "ipc", "wallpaper", "set", path },
        env = { GENOMA_IPC = "bioma" },
        on_line = function(line: string) answer = line end,
        on_exit = function(code: number)
            if code == 0 and answer == "set" then
                M.say("Now the wallpaper")
            else
                M.say(`Not the wallpaper: {if answer ~= "" then answer else "Bioma did not answer"}`)
            end
        end,
    }
end

-- ---- Trash -------------------------------------------------------------------------

-- Thrown away, the next one shown (or the one before, at the end).
function M.trash(path: string)
    local after = walk.beside(1) or walk.beside(-1)
    files:trash({ path }, function(r: any)
        if r and #r.made > 0 then
            M.say(`{walk.name(path)} is in the trash`)
        elseif r and not r.cancelled then
            M.say(`{walk.name(path)} could not be thrown away`)
        end
    end)
    if after then walk.current.value = after end
    walk.forget(path)
end

return M
