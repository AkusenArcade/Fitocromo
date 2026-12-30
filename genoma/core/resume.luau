--!strict
-- Where each video was left, so it is offered again from there: kept in
-- $XDG_STATE_HOME/fitocromo/places.json, the last 300 videos left halfway.
local g = require("@genoma")

local M = {}

local MOST = 300
-- Left in the first seconds, or at the end, it starts over next time.
local LEAST_IN, LEAST_LEFT = 10, 15

local home = g.env("HOME") or ""
local state = g.env("XDG_STATE_HOME") or (home .. "/.local/state")
local file = g.file { path = state .. "/fitocromo/places.json" }

type Place = { at: number, when: number }
local places: { [string]: Place } = {}
do
    local text = file:read()
    if text and text ~= "" then
        local ok, read = pcall(g.json.decode, text)
        if ok and type(read) == "table" then
            for path, p in read do
                if type(path) == "string" and type(p) == "table" and type(p.at) == "number" then
                    places[path] = { at = p.at, when = tonumber(p.when) or 0 }
                end
            end
        end
    end
end

local function save()
    -- The latest kept, the oldest let go.
    local all: { { path: string, place: Place } } = {}
    for path, p in places do table.insert(all, { path = path, place = p }) end
    table.sort(all, function(a, b) return a.place.when > b.place.when end)
    local out: { [string]: Place } = {}
    for i, e in all do
        if i > MOST then
            places[e.path] = nil
        else
            out[e.path] = e.place
        end
    end
    pcall(function() file:write(g.json.encode(out)) end)
end

-- Where it was left, or nil to start from the beginning.
function M.at(path: string): number?
    local p = places[path]
    return if p then p.at else nil
end

-- Left at `at` of `length` seconds.
function M.leave(path: string, at: number, length: number?)
    if path == "" then return end
    local before = places[path]
    if at >= LEAST_IN and (length == nil or at <= length - LEAST_LEFT) then
        if before and math.abs(before.at - at) < 1 then return end
        places[path] = { at = math.floor(at * 10) / 10, when = os.time() }
    elseif before then
        places[path] = nil
    else
        return
    end
    save()
end

return M
