--!strict
-- A size, a moment and a figure as the desktop writes them: the hours, the
-- order of a date and the decimal separator of Bioma's Settings → Appearance →
-- FORMATS, in the theme file the kit follows. With no desktop that says so: 24
-- hours, the day first, a point.
local kit = require("@genoma/kit")

local M = {}

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

local function desktop(what: string): boolean
    local d = kit.theme.desktop()
    return d ~= nil and type(d.formats) == "table" and d.formats[what] == true
end

-- `string.format`, with the desktop's decimal separator.
function M.figure(pattern: string, ...: any): string
    local s = string.format(pattern, ...)
    if desktop("decimal_comma") then s = string.gsub(s, "(%d)%.(%d)", "%1,%2") end
    return s
end

function M.size(n: number): string
    if n < 1000 then return `{n} B` end
    local units = { "kB", "MB", "GB", "TB" }
    local v, i = n / 1000, 1
    while v >= 1000 and i < #units do
        v /= 1000
        i += 1
    end
    return M.figure(if v < 10 then "%.1f %s" else "%.0f %s", v, units[i])
end

-- "8 Aug 2026, 13:25", or "Aug 8, 2026, 1:25 PM".
local function written(year: number, month: number, day: number, hour: number, min: number): string
    local name = MONTHS[month] or tostring(month)
    local date = if desktop("month_first") then `{name} {day}, {year}` else `{day} {name} {year}`
    local clock = if desktop("twelve_hours")
        then string.format("%d:%02d %s", if hour % 12 == 0 then 12 else hour % 12, min, if hour < 12 then "AM" else "PM")
        else string.format("%02d:%02d", hour, min)
    return `{date}, {clock}`
end

function M.moment(seconds: number): string
    local t = os.date("*t", math.floor(seconds)) :: any
    return written(t.year, t.month, t.day, t.hour, t.min)
end

-- A photograph's, "2026:08:08 13:25:27 +02:00": the hour it was where it was
-- taken, never brought to the hour here.
function M.exif(when: string): string
    local y, mo, d, h, mi = string.match(when, "^(%d+):(%d+):(%d+)%s+(%d+):(%d+)")
    if not y then return when end
    return written(tonumber(y) :: number, tonumber(mo) :: number, tonumber(d) :: number, tonumber(h) :: number, tonumber(mi) :: number)
end

return M
