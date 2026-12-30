--!strict
-- What the person chose: ~/.config/fitocromo/config.json, each key a
-- signal a binding follows. Keys it does not know (a newer Fitocromo's)
-- stay in the file.
local g = require("@genoma")

local M = {}

local dir = (g.env("XDG_CONFIG_HOME") or ((g.env("HOME") or "") .. "/.config")) .. "/fitocromo"
M.path = dir .. "/config.json"

M.defaults = {
    -- Seconds a picture stays in a slideshow.
    slideshow = 5,
    -- What is around a picture: the theme's background, or black.
    background = "theme",
    -- A video starts again at its end.
    loop = false,
    -- What opened each type before Fitocromo did: { [mime] = app id }.
    before = {},
} :: { [string]: any }

M.SLIDESHOW = { 3, 5, 10, 20 }
local CHOICES: { [string]: { any } } = {
    background = { "theme", "black" },
    slideshow = M.SLIDESHOW,
}

local file = g.file { path = M.path, watch = false }

local function valid(key: string, value: any): boolean
    if type(value) ~= type(M.defaults[key]) then return false end
    local choices = CHOICES[key]
    return choices == nil or table.find(choices, value) ~= nil
end

local kept: { [string]: any } = {}
local signals: { [string]: any } = {}
do
    if file.text then
        local ok, parsed = pcall(g.json.decode, file.text)
        if ok and type(parsed) == "table" then kept = parsed end
    end
    for key, default in M.defaults do
        local value = kept[key]
        if not valid(key, value) then value = default end
        signals[key] = g.signal(value)
    end
end

function M.get(key: string): any return signals[key].value end

local saving: any = nil
function M.set(key: string, value: any)
    if not valid(key, value) then return end
    signals[key].value = value
    if saving then saving:stop() end
    saving = g.after(0.4, function()
        saving = nil
        local out = table.clone(kept)
        for k, s in signals do out[k] = g.untracked(function() return s.value end) end
        file:write(g.json.encode(out, true))
    end)
end

return M
