--!strict
-- Fitocromo as what opens pictures and videos, or back to what did before:
-- each type it serves (its desktop file's MimeType) set in mimeapps.list,
-- what opened it before kept to be put back.
local g = require("@genoma")
local apps = require("@genoma/apps")
local mime = require("@genoma/mime")
local config = require("core/config")

local M = {}

M.ID = "dev.akusen.fitocromo"

-- The types it opens, as its desktop file says.
function M.types(): { string }
    local app = apps:find(M.ID)
    if app == nil then return {} end
    local out: { string } = {}
    local text = g.file { path = app.file, watch = false }.text or ""
    local line = string.match(text, "\nMimeType=([^\n]*)") or ""
    for t in string.gmatch(line, "[^;]+") do table.insert(out, t) end
    return out
end

-- Looked at again after a change of ours.
local turned = g.signal(0)

-- Installed: its desktop file is found.
function M.can_be_default(): boolean return apps:find(M.ID) ~= nil end

-- What opens a photograph and a film is Fitocromo.
function M.is_default(): boolean
    local _ = turned.value
    for _, t in { "image/jpeg", "video/mp4" } do
        local app = mime:default(t)
        if app == nil or app.id ~= M.ID then return false end
    end
    return true
end

function M.set_default(on: boolean)
    if not M.can_be_default() then return end
    local before = table.clone(g.untracked(function() return config.get("before") end))
    for _, t in M.types() do
        if on then
            local was = mime:default(t)
            if was and was.id ~= M.ID then before[t] = was.id end
            pcall(function() mime:set_default(t, M.ID) end)
        else
            local id = before[t]
            if id and id ~= "" then pcall(function() mime:set_default(t, id) end) end
        end
    end
    if not on then before = {} end
    config.set("before", before)
    g.after(0.3, function() turned.value += 1 end)
end

return M
