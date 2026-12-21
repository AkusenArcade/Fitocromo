--!strict
-- A video, seen and heard: one player for the window, opened when a video
-- is shown and closed when it is left, from where it was left the last
-- time. What it says is drawn low in Bioma's expressive voice; its foot
-- carries the line (the frame at the pointer above it), the time, the
-- sound and its tracks.
local g = require("@genoma")
local thumbnails = require("@genoma/thumbnails")
local walk = require("core/walk")
local resume = require("core/resume")
local look = require("ui/look")
local ui = require("ui/controls")

local M = {}

M.player = (g :: any).player { playing = true }
local player = M.player

-- ---- Opened and left --------------------------------------------------------------------

local opened = ""
-- The same, for bindings.
local opened_now = g.signal("")
-- Where to go once its length is known: where it was left.
local pending: number? = nil

local function leave()
    if opened == "" then return end
    local at, length = player.position, player.duration
    resume.leave(opened, at, length)
end

-- Seeked (for MPRIS's Seeked): set by the shell's MPRIS, called after a
-- seek of the user's.
M.on_seeked = nil :: ((at: number) -> ())?

local function seeked(at: number?)
    local f = M.on_seeked
    if f then f(at or player.position) end
end

g.effect(function()
    local path = walk.current.value
    local video = walk.video.value
    g.untracked(function()
        if video and path == opened then return end
        leave()
        if video then
            opened = path
            opened_now.value = path
            pending = resume.at(path)
            player:open(path)
            player:play()
        elseif opened ~= "" then
            opened = ""
            opened_now.value = ""
            pending = nil
            player:close()
        end
    end)
end)

g.watch(function() return player.duration end, function(length: number?)
    local at = pending
    if length and at then
        pending = nil
        if at < length then
            player:seek(at)
            M.resumed.value = at
            g.after(4, function() M.resumed.value = nil end)
        end
    end
end)

-- Where it was taken up again, said for a moment.
M.resumed = g.signal(nil :: number?)

-- Its place kept now and then, so a crash loses little.
g.timer { every = 10, on_tick = function()
    if opened ~= "" and player.playing then leave() end
end }

-- Left with the window.
function M.close() leave() end

-- ---- What the hand and the keys ask --------------------------------------------------

function M.toggle()
    if player.state == "ended" then
        player:seek(0)
        player:play()
    else
        player:toggle()
    end
end

function M.seek_to(at: number, exact: boolean?)
    local length = player.duration
    if length == nil then return end
    local to = math.clamp(at, 0, length)
    player:seek(to, { exact = exact })
    M.resumed.value = nil
    seeked(to)
end

function M.seek_by(seconds: number) M.seek_to(player.position + seconds, false) end

function M.step(n: number)
    player:step(n)
    seeked()
end

function M.volume_by(d: number)
    player.volume = math.clamp(player.volume + d, 0, 1)
    if player.muted and d > 0 then player.muted = false end
end

function M.mute() player.muted = not player.muted end

M.RATES = { 0.25, 0.5, 0.75, 1, 1.25, 1.5, 2, 3, 4 }
function M.rate_by(by: number)
    local now = player.rate
    local at = 4
    for i, r in M.RATES do
        if math.abs(r - now) < 1e-3 then at = i end
    end
    player.rate = M.RATES[math.clamp(at + by, 1, #M.RATES)]
end

-- ---- Time ------------------------------------------------------------------------------

function M.clock(seconds: number?): string
    if seconds == nil then return "–:––" end
    local s = math.max(0, math.floor(seconds))
    local h, m = s // 3600, (s // 60) % 60
    if h > 0 then return string.format("%d:%02d:%02d", h, m, s % 60) end
    return string.format("%d:%02d", m, s % 60)
end

local function along(): number
    local d = player.duration
    return if d and d > 0 then math.clamp(player.position / d, 0, 1) else 0
end

-- ---- Shown -----------------------------------------------------------------------------

local function subtitle_size(t: { [string]: any }): number return math.clamp(t.area().h / 28, 15, 30) end

-- `t`: area(), awake(). The video fitted in the room, what it says low.
function M.node(t: { [string]: any }): any
    local thumb = g.computed(function(): string?
        if not walk.video.value then return nil end
        return thumbnails:of(walk.current.value, { size = "xx-large" })
    end)
    return g.box {
        overlay = true,
        left = 0,
        top = 0,
        width = function() return t.area().w end,
        height = function() return t.area().h end,
        present = function() return walk.video.value end,
        -- Kept awake while it plays.
        inhibit_idle = function() return player.playing end,
        align = "center",
        justify = "center",
        -- Its thumbnail until its first frame.
        g.image {
            overlay = true,
            left = 0,
            top = 0,
            present = function() return player.frame == nil and thumb.value ~= nil end,
            width = function() return t.area().w end,
            height = function() return t.area().h end,
            fit = "contain",
            src = function() return thumb.value or "" end,
        },
        (g :: any).video {
            id = "player",
            player = player,
            width = function() return t.area().w end,
            height = function() return t.area().h end,
            fit = "contain",
        },
        -- What it says: low, lifted over the foot while it is out.
        g.box {
            overlay = true,
            left = 0,
            top = 0,
            width = function() return t.area().w end,
            height = function()
                local lift = if t.awake() then look.cell_height + look.margin_edge * 2 + 18 else 36
                return t.area().h - lift
            end,
            transition = { height = "ui_change" },
            direction = "column",
            align = "center",
            justify = "end",
            g.capsule {
                id = "subtitle",
                present = function() return player.subtitle ~= "" end,
                padding_x = 14,
                padding_y = 6,
                radius = look.round(10),
                fill = function() return g.colour.alpha(look.background(), 0.6) end,
                g.text {
                    text = function() return player.subtitle end,
                    -- As wide as its longest line, wrapped past 80% of the room.
                    max_width = function()
                        local most = math.min(t.area().w * 0.8, 900)
                        local widest = 0
                        for line in string.gmatch(player.subtitle, "[^\n]+") do
                            widest = math.max(widest, g.text_width { text = line, font = look.expressive(), size = subtitle_size(t) })
                        end
                        return math.min(most, math.ceil(widest) + 2)
                    end,
                    wrap = true,
                    text_align = "center",
                    color = look.text,
                    font = look.expressive,
                    size = function() return subtitle_size(t) end,
                },
            },
        },
    }
end

-- Taken up where it was left: said for a moment, over the hand's layer.
function M.notice(): any
    return g.capsule {
            id = "resumed",
            overlay = true,
            attach = "corner",
            offset_x = look.margin_edge * 2,
            offset_y = look.margin_edge * 2,
            present = function() return M.resumed.value ~= nil end,
            height = look.cell_height,
            direction = "row",
            align = "center",
            gap = 10,
            padding_left = 16,
            radius = look.round(look.cell_height / 2),
            fill = look.glass_over,
            rim_top = look.rim,
            rim_bottom = look.line,
            g.text {
                text = function() return `From {M.clock(M.resumed.value)}` end,
                color = look.text,
                font = look.expressive,
                size = look.font_text,
            },
            ui.action {
                id = "from-start",
                name = "From the start",
                label = "From the start",
                kind = "outline",
                on_click = function() M.seek_to(0, true) end,
            },
        }
end

-- ---- The line ------------------------------------------------------------------------

-- The frame at the pointer, from a second player that only seeks; seeks
-- spaced, the last one always made.
local peek: any = (g :: any).player { playing = false, muted = true }
local peek_opened = ""
local peek_wanted: number? = nil
local peek_spacing = false
local function peek_seek()
    if peek == nil or peek_wanted == nil or peek_spacing then return end
    local length = peek.duration
    if length == nil then return end
    peek:seek(peek_wanted * length, { exact = true })
    peek_wanted = nil
    peek_spacing = true
    g.after(0.08, function()
        peek_spacing = false
        peek_seek()
    end)
end

g.watch(function() return peek.duration end, function(length: number?) if length then peek_seek() end end)

local PEEK_W = 176

-- `width()`: the line's length.
local function line(width: () -> number): any
    local hover = g.signal(nil :: number?)
    local dragged = 0
    local function go(x: number)
        local d = g.untracked(function() return player.duration end)
        if d and d > 0 then M.seek_to(math.clamp(x / width(), 0, 1) * d, true) end
    end
    local function look_at(x: number?)
        hover.value = x
        if x == nil then return end
        if peek_opened ~= opened then
            peek_opened = opened
            peek:open(opened)
        end
        peek_wanted = math.clamp(x / width(), 0, 1)
        peek_seek()
    end
    local function peek_h(): number
        local p = peek
        if p.width > 0 and p.height > 0 then return PEEK_W * p.height / p.width end
        return PEEK_W * 9 / 16
    end
    return g.box {
        id = "line",
        role = "slider",
        name = "Where",
        width = width,
        height = look.cell_height,
        on_hover = function(inside: boolean) if not inside then look_at(nil) end end,
        on_move = function(x: number) look_at(x) end,
        on_press = function(button: number, x: number)
            if button ~= 272 then return end
            dragged = x
            go(x)
        end,
        on_drag = function(dx: number)
            dragged += dx
            go(dragged)
            look_at(math.clamp(dragged, 0, width()))
        end,
        g.capsule {
            overlay = true,
            left = 0,
            top = look.cell_height / 2 - 1.5,
            width = width,
            height = 3,
            radius = look.round(1.5),
            fill = look.line,
        },
        g.capsule {
            overlay = true,
            left = 0,
            top = look.cell_height / 2 - 1.5,
            height = 3,
            radius = look.round(1.5),
            width = function() return math.max(3, width() * along()) end,
            fill = look.primary,
        },
        -- The frame there, above.
        g.capsule {
            id = "peek",
            overlay = true,
            attach = "corner",
            present = function() return hover.value ~= nil end,
            offset_x = function() return math.clamp((hover.value or 0) - PEEK_W / 2 - 4, -24, math.max(-24, width() - PEEK_W + 16)) end,
            offset_y = function() return -(peek_h() + 8 + 26 + look.margin_edge) end,
            direction = "column",
            align = "center",
            gap = 4,
            padding = 4,
            radius = look.round(look.radius_well + 4),
            fill = look.glass_over,
            rim_top = look.rim,
            rim_bottom = look.line,
            (g :: any).video {
                player = peek,
                width = PEEK_W,
                height = peek_h,
                radius = look.round(look.radius_well),
                fit = "contain",
            },
            g.text {
                text = function()
                    local d = player.duration
                    local x = hover.value
                    if d == nil or x == nil then return "" end
                    return M.clock(math.clamp(x / width(), 0, 1) * d)
                end,
                color = look.text,
                font = look.technical,
                size = look.font_meta,
                tabular = true,
            },
        },
    }
end

-- ---- Its tracks: a cell budding from its button --------------------------------------

M.tracks_open = g.signal(false)

local function row(label: string, chosen: () -> boolean, choose: () -> ()): any
    local over = g.signal(false)
    return g.capsule {
        role = "button",
        name = label,
        height = look.row_height,
        direction = "row",
        align = "center",
        padding_x = 12,
        radius = look.round(look.row_height / 2),
        fill = function()
            if chosen() then return look.chosen() end
            return if over.value then look.hovered() else look.CLEAR
        end,
        transition = { fill = "ui_change" },
        on_hover = function(on: boolean) over.value = on end,
        on_press = function() end,
        on_click = function(button: number) if button == 272 then choose() end end,
        g.text {
            text = label,
            max_width = 240,
            color = function() return if chosen() then look.primary() else look.text() end,
            font = look.expressive,
            size = look.font_menu,
        },
    }
end

local function track_name(t: any, i: number, kind: string): string
    local parts: { string } = {}
    if t.title and t.title ~= "" then table.insert(parts, t.title) end
    if t.language and t.language ~= "" then table.insert(parts, string.upper(t.language)) end
    if #parts == 0 then return `{kind} {i}` end
    return table.concat(parts, " · ")
end

-- The foot's width in a room `w` wide.
-- Clear of the round buttons in the corners.
local function foot_width(w: number): number return math.clamp(w - 2 * (look.margin_edge * 2 + look.cell_height * 2 + 16), 300, 820) end

-- `t`: area(). Above the foot, its right edge on the foot's.
function M.tracks(t: { [string]: any }): any
    local function list(): any
        local rows: { [any]: any } = { direction = "column", align = "stretch", gap = 2 }
        table.insert(rows, ui.label("Sound"))
        local audio = player.audio_tracks
        if #audio == 0 then
            table.insert(rows, row("None", function() return true end, function() end))
        end
        for i, a in audio do
            table.insert(rows, row(track_name(a, i, "Track"), function() return player.audio_track == i end, function() player.audio_track = i end))
        end
        table.insert(rows, g.box { height = 8 })
        table.insert(rows, ui.label("Subtitles"))
        table.insert(rows, row("Off", function() return player.subtitle_track == 0 end, function() player.subtitle_track = 0 end))
        for i, s in player.subtitle_tracks do
            table.insert(rows, row(track_name(s, i, "Subtitles"), function() return player.subtitle_track == i end, function() player.subtitle_track = i end))
        end
        table.insert(rows, g.box { height = 8 })
        table.insert(rows, ui.label("Speed"))
        local speeds: { { [string]: any } } = {}
        for _, r in { 0.5, 1, 1.25, 1.5, 2 } do
            table.insert(speeds, { key = r, label = if r == 1 then "1×" else `{r}×` })
        end
        table.insert(rows, ui.segmented {
            options = speeds,
            current = function() return player.rate end,
            on_choose = function(r: number) player.rate = r end,
        })
        return g.box(rows)
    end
    return g.box {
        overlay = true,
        left = 0,
        top = 0,
        present = function() return M.tracks_open.value and walk.video.value end,
        width = function() return t.area().w end,
        height = function() return t.area().h - look.cell_height - look.margin_edge * 2 - 8 end,
        direction = "column",
        justify = "end",
        align = "end",
        padding_right = function() return (t.area().w - foot_width(t.area().w)) / 2 end,
      g.capsule {
        id = "tracks-cell",
        width = 280,
        direction = "column",
        align = "stretch",
        padding = 12,
        radius = look.round(look.radius_panel),
        fill = look.glass_over,
        rim_top = look.rim,
        rim_bottom = look.line,
        backdrop_blur = look.glass_blur,
        -- Made again when the file's tracks are known.
        g.each {
            direction = "column",
            align = "stretch",
            items = function(): { string }
                local names: { string } = { opened_now.value }
                for _, a in player.audio_tracks do table.insert(names, a.title .. "/" .. a.language) end
                for _, s in player.subtitle_tracks do table.insert(names, s.title .. "/" .. s.language) end
                return { table.concat(names, "|") }
            end,
            key = function(k: string) return k end,
            row = function() return list() end,
        },
      },
    }
end

-- ---- The foot ------------------------------------------------------------------------

local TIME = 54

-- `t`: area(), awake(), on_active() as the pointer moves over it,
-- on_hold(inside) as it comes and goes. Play,
-- the time, the line, the length, the sound, the tracks.
function M.foot(t: { [string]: any }): any
    local function wide(): number return foot_width(t.area().w) end
    local function line_w(): number
        return wide() - look.cell_height * 3 - 80 - TIME * 2 - 8 * 6
    end
    return g.box {
        overlay = true,
        attach = "corner",
        offset_x = 0,
        offset_y = function() return t.area().h - look.cell_height - look.margin_edge * 2 end,
        width = function() return t.area().w end,
        direction = "row",
        justify = "center",
        present = function() return walk.video.value end,
        g.capsule {
            id = "video-foot",
            on_move = function() t.on_active() end,
            on_hover = function(inside: boolean) t.on_hold(inside) end,
            height = look.cell_height,
            width = wide,
            direction = "row",
            align = "center",
            gap = 8,
            radius = look.round(look.cell_height / 2),
            fill = look.glass_over,
            rim_top = look.rim,
            rim_bottom = look.line,
            backdrop_blur = look.glass_blur,
            opacity = function() return if t.awake() then 1 else 0 end,
            transition = { opacity = "ui_change" },
            g.box {
                ui.round {
                    id = "play",
                    name = "Play",
                    glyph = "play",
                    present = function() return not player.playing end,
                    on_click = M.toggle,
                },
                ui.round {
                    id = "pause",
                    name = "Pause",
                    glyph = "pause",
                    present = function() return player.playing end,
                    on_click = M.toggle,
                },
            },
            g.box {
                width = TIME,
                justify = "end",
                direction = "row",
                g.text { text = function() return M.clock(player.position) end, color = look.text, font = look.technical, size = look.font_meta, tabular = true },
            },
            line(line_w),
            g.box {
                width = TIME,
                direction = "row",
                g.text { text = function() return M.clock(player.duration) end, color = look.text_faint, font = look.technical, size = look.font_meta, tabular = true },
            },
            g.box {
                on_wheel = function(_: number, dy: number): boolean?
                    M.volume_by(if dy > 0 then -0.05 else 0.05)
                    return true
                end,
                ui.round {
                    id = "sound",
                    name = "Sound",
                    glyph = "sound-on",
                    present = function() return not player.muted end,
                    on_click = M.mute,
                },
                ui.round {
                    id = "muted",
                    name = "Muted",
                    glyph = "sound-off",
                    present = function() return player.muted end,
                    on_click = M.mute,
                },
            },
            ui.slider {
                id = "volume",
                name = "Volume",
                width = 80,
                value = function() return if player.muted then 0 else player.volume end,
                step = 0.05,
                on_move = function(v: number)
                    player.volume = v
                    if v > 0 then player.muted = false end
                end,
            },
            ui.round {
                id = "tracks",
                name = "Sound, subtitles, speed",
                glyph = "tracks",
                lit = function() return M.tracks_open.value end,
                on_click = function() M.tracks_open.value = not M.tracks_open.value end,
            },
        },
    }
end

return M
