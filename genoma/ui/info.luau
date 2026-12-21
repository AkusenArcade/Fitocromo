--!strict
-- What the file is: its name, type, size, dimensions and date; for a
-- photograph, how it was taken (camera, lens, exposure) and where, as
-- coordinates with a link to a map; for a video, its length. A cell that
-- buds from its round button, bottom left.
local g = require("@genoma")
local mime = require("@genoma/mime")
local walk = require("core/walk")
local look = require("ui/look")
local ui = require("ui/controls")

local M = {}

M.open = g.signal(false)

local function bytes(n: number): string
    if n < 1000 then return `{n} B` end
    local units = { "kB", "MB", "GB", "TB" }
    local v, i = n / 1000, 1
    while v >= 1000 and i < #units do
        v /= 1000
        i += 1
    end
    return string.format(if v < 10 then "%.1f %s" else "%.0f %s", v, units[i])
end

-- "2026:08:08 13:25:27 +02:00" → "2026-08-08 13:25".
local function exif_when(when: string): string
    local y, mo, d, h, mi = string.match(when, "^(%d+):(%d+):(%d+)%s+(%d+):(%d+)")
    if y then return `{y}-{mo}-{d} {h}:{mi}` end
    return when
end

local function exposure(s: number): string
    if s >= 1 then return string.format("%g s", math.floor(s * 10 + 0.5) / 10) end
    return string.format("1/%d s", math.floor(1 / s + 0.5))
end

local function camera(make: string?, model: string?): string?
    if model and make and string.lower(string.sub(model, 1, #make)) == string.lower(make) then return model end
    if make and model then return `{make} {model}` end
    return model or make
end

export type Row = { label: string, value: string, link: string? }

-- `picture()`: the g.picture shown (nil for a video); `player`: the video's.
function M.rows(picture: any, player: any): { Row }
    local path = walk.current.value
    if path == "" then return {} end
    local out: { Row } = {}
    local function add(label: string, value: string?, link: string?)
        if value and value ~= "" then table.insert(out, { label = label, value = value, link = link }) end
    end
    local e = walk.entry(path)
    local kind = walk.kind(path)
    add("Type", if kind ~= "" then mime:description(kind) else nil)
    if e then add("Size", bytes(e.size)) end
    if walk.video.value then
        if player.width > 0 then add("Dimensions", `{player.width} × {player.height}`) end
        local d = player.duration
        if d then
            local s = math.floor(d)
            add("Length", if s >= 3600 then string.format("%d:%02d:%02d", s // 3600, (s // 60) % 60, s % 60) else string.format("%d:%02d", s // 60, s % 60))
        end
        if e then add("Modified", os.date("%Y-%m-%d %H:%M", e.modified) :: string) end
        return out
    end
    if picture and picture.state == "ready" then
        add("Dimensions", `{picture.width} × {picture.height}`)
        local t = picture.taken
        if t then
            add("Taken", if t.when then exif_when(t.when) else nil)
            add("Camera", camera(t.make, t.model))
            add("Lens", t.lens)
            local how: { string } = {}
            if t.exposure then table.insert(how, exposure(t.exposure)) end
            if t.aperture then table.insert(how, string.format("f/%g", t.aperture)) end
            if t.iso then table.insert(how, `ISO {t.iso}`) end
            if t.focal then table.insert(how, string.format("%g mm", t.focal)) end
            if #how > 0 then add("Exposure", table.concat(how, "  ·  ")) end
            if t.latitude and t.longitude then
                add(
                    "Place",
                    string.format("%.5f, %.5f", t.latitude, t.longitude),
                    string.format("https://www.openstreetmap.org/?mlat=%.6f&mlon=%.6f#map=16/%.6f/%.6f", t.latitude, t.longitude, t.latitude, t.longitude)
                )
            end
        end
    end
    if e then add("Modified", os.date("%Y-%m-%d %H:%M", e.modified) :: string) end
    return out
end

local WIDTH = 300

local function line(r: Row): any
    local over = g.signal(false)
    return g.box {
        direction = "column",
        align = "stretch",
        gap = 1,
        ui.label(r.label),
        g.text {
            text = r.value,
            max_width = WIDTH - 28,
            wrap = true,
            role = if r.link then "button" else nil,
            color = function()
                if r.link then return if over.value then look.primary() else look.secondary() end
                return look.text()
            end,
            font = look.expressive,
            size = look.font_text,
            on_hover = if r.link then function(on: boolean) over.value = on end else nil,
            cursor = if r.link then "pointer" else nil,
            on_click = if r.link
                then function(button: number)
                    if button == 272 then g.process { command = { "xdg-open", r.link :: string } } end
                end
                else nil,
        },
    }
end

-- `t`: area(), picture(), player, bottom (where the button's top is).
function M.cell(t: { [string]: any }): any
    return g.box {
        overlay = true,
        left = 0,
        top = 0,
        present = function() return M.open.value and walk.current.value ~= "" end,
        width = function() return t.area().w end,
        height = function() return t.area().h - look.cell_height - look.margin_edge * 2 - 8 end,
        direction = "column",
        justify = "end",
        align = "start",
        padding_left = look.margin_edge * 2,
        g.capsule {
            id = "info-cell",
            width = WIDTH,
            direction = "column",
            align = "stretch",
            padding = 14,
            radius = look.round(look.radius_panel),
            fill = look.glass_over,
            rim_top = look.rim,
            rim_bottom = look.line,
            backdrop_blur = look.glass_blur,
            g.text {
                text = function() return walk.name(walk.current.value) end,
                max_width = WIDTH - 28,
                wrap = true,
                color = look.text,
                font = look.expressive,
                size = look.font_name,
                weight = look.weight_name,
            },
            g.box { height = 10 },
            g.each {
                direction = "column",
                align = "stretch",
                gap = 8,
                items = function(): { Row } return M.rows(t.picture(), t.player) end,
                key = function(r: Row) return r.label .. "\0" .. r.value end,
                row = function(r: any) return line(g.untracked(r)) end,
            },
        },
    }
end

return M
