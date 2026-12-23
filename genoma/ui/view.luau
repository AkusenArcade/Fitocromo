--!strict
-- The picture shown, filling the window: fitted at first, zoomed from 1/4
-- of the fit to 16 of its own pixels to one of the screen's, anchored
-- where the pointer or the fingers are, moved by dragging. A zoom is a
-- part of the picture already on the GPU (g.video's view): nothing is
-- decoded again. Three g.picture hold the one shown and the two beside it,
-- so the next is there when it is asked for.
local g = require("@genoma")
local thumbnails = require("@genoma/thumbnails")
local walk = require("core/walk")
local look = require("ui/look")
local play = require("ui/play")

local M = {}

-- ---- The pictures held -----------------------------------------------------------------

local SLOTS = 3
local pictures: { any } = {}
local holds: { any } = {}
for i = 1, SLOTS do
    pictures[i] = (g :: any).picture {}
    holds[i] = g.signal("")
end

local function slot_of(path: string): number?
    for i = 1, SLOTS do
        if g.untracked(function() return holds[i].value end) == path then return i end
    end
    return nil
end

-- The one shown first, then those beside it: each kept where it is held,
-- the others given the slots no one wants.
g.effect(function()
    -- Videos are the player's: a picture is not made of them.
    local function still(path: string?): string
        return if path and path ~= "" and not walk.is_video(path) then path else ""
    end
    local wanted = { still(walk.current.value), still(walk.beside(1)), still(walk.beside(-1)) }
    g.untracked(function()
        local free: { number } = {}
        for i = 1, SLOTS do
            local held = holds[i].value
            if held == "" or (held ~= wanted[1] and held ~= wanted[2] and held ~= wanted[3]) then table.insert(free, i) end
        end
        for _, path in wanted do
            if path ~= "" and slot_of(path) == nil then
                local i = table.remove(free, 1)
                if i == nil then break end
                holds[i].value = path
                pictures[i]:open(path)
            end
        end
    end)
end)

-- The slot showing the current picture, or nil while none holds it.
local shown = g.computed(function(): number?
    local c = walk.current.value
    for i = 1, SLOTS do
        if holds[i].value == c and c ~= "" then return i end
    end
    return nil
end)

local function picture(): any
    local i = shown.value
    return if i then pictures[i] else nil
end
-- The g.picture shown, for what is said of it (nil for a video).
M.picture = picture

-- ---- Zoom ----------------------------------------------------------------------------

-- The room the picture has, logical units.
M.area = g.signal({ w = 1, h = 1 })
-- How far in: 1 is the whole picture fitted; and the picture's point at
-- the middle of the room, fractions of it.
local zoom = g.signal(1)
local centre = g.signal({ x = 0.5, y = 0.5 })

-- Its own size, pixels (0, 0 until it is read).
local function size(): { w: number, h: number }
    local p = picture()
    if p == nil or p.state ~= "ready" then return { w = 0, h = 0 } end
    return { w = p.width, h = p.height }
end

-- Logical units one of the picture's pixels takes, fitted.
local function fitted(): number
    local own = size()
    local w, h = own.w, own.h
    if w == 0 or h == 0 then return 1 end
    local a = M.area.value
    return math.min(a.w / w, a.h / h)
end

local function scale(): number return fitted() * zoom.value end

-- Whether it is animated: g.image plays it, and it is not zoomed.
local function moving(): boolean
    local p = picture()
    return p ~= nil and p.state == "ready" and p.animated
end

-- The part seen, kept within the picture.
local function seen(): { [string]: number }
    local own = size()
    local w, h = own.w, own.h
    local a = M.area.value
    local s = scale()
    if w == 0 or h == 0 then return { x = 0, y = 0, w = 1, h = 1, scale = 1 } end
    local vw, vh = math.min(1, a.w / (w * s)), math.min(1, a.h / (h * s))
    local c = centre.value
    local x = math.clamp(c.x - vw / 2, 0, 1 - vw)
    local y = math.clamp(c.y - vh / 2, 0, 1 - vh)
    return { x = x, y = y, w = vw, h = vh, scale = s }
end

-- The centre put back within what can be seen.
local function settle()
    local v = g.untracked(seen)
    centre.value = { x = v.x + v.w / 2, y = v.y + v.h / 2 }
end

local LEAST = 0.25
local function most(): number
    -- 16 of the screen's units to one of the picture's, or 4 times the fit
    -- for one smaller than the window.
    return math.max(4, 16 / g.untracked(fitted))
end

-- Zoomed to `to` (times the fit), the picture's point under (`px`, `py`)
-- (room's units) staying under it.
function M.zoom_to(to: number, px: number?, py: number?)
    if g.untracked(moving) then return end
    local own = g.untracked(size)
    local w, h = own.w, own.h
    if w == 0 then return end
    local a = g.untracked(function() return M.area.value end)
    local ax, ay = px or a.w / 2, py or a.h / 2
    local before = g.untracked(scale)
    local v = g.untracked(seen)
    -- The point under the pointer, in the picture, before.
    local shown_w, shown_h = math.min(a.w, w * before), math.min(a.h, h * before)
    local left, top = (a.w - shown_w) / 2, (a.h - shown_h) / 2
    local fx = v.x + math.clamp((ax - left) / shown_w, 0, 1) * v.w
    local fy = v.y + math.clamp((ay - top) / shown_h, 0, 1) * v.h
    zoom.value = math.clamp(to, LEAST, most())
    local after = g.untracked(scale)
    -- Where that point must be for it to stay under the pointer.
    local nw, nh = math.min(a.w, w * after), math.min(a.h, h * after)
    local nleft, ntop = (a.w - nw) / 2, (a.h - nh) / 2
    local vw, vh = math.min(1, a.w / (w * after)), math.min(1, a.h / (h * after))
    local x = fx - (ax - nleft) / nw * vw
    local y = fy - (ay - ntop) / nh * vh
    centre.value = { x = x + vw / 2, y = y + vh / 2 }
    settle()
end

function M.zoom_by(k: number, px: number?, py: number?)
    M.zoom_to(g.untracked(function() return zoom.value end) * k, px, py)
end

-- One of its pixels to one of the room's units.
function M.actual(px: number?, py: number?) M.zoom_to(1 / g.untracked(fitted), px, py) end
function M.fit()
    zoom.value = 1
    centre.value = { x = 0.5, y = 0.5 }
end
function M.fitted_now(): boolean return math.abs(g.untracked(function() return zoom.value end) - 1) < 1e-3 end

-- Moved by `dx`, `dy` room units, as a hand moves it.
function M.pan(dx: number, dy: number)
    local own = g.untracked(size)
    local w, h = own.w, own.h
    if w == 0 then return end
    local s = g.untracked(scale)
    local c = g.untracked(function() return centre.value end)
    centre.value = { x = c.x - dx / (w * s), y = c.y - dy / (h * s) }
    settle()
end

-- A quarter turn more (or back), of the view only.
function M.turn(by: number)
    local p = g.untracked(picture)
    if p == nil then return end
    p.turn = (p.turn + by) % 4
    M.fit()
end

-- Another picture: seen whole.
g.watch(function() return walk.current.value end, function() M.fit() end)
-- The window resized: the same part stays seen.
g.watch(function() return M.area.value end, function() settle() end)

-- ---- Drawn --------------------------------------------------------------------------

-- The room's units the picture takes, as zoomed, centred in the room.
local function box(): (number, number)
    local own = size()
    local w, h = own.w, own.h
    local a = M.area.value
    local s = scale()
    return math.min(a.w, w * s), math.min(a.h, h * s)
end

-- What each slot shows, present only while it holds the one shown.
local function slot_node(i: number): any
    local p = pictures[i]
    local function on(): boolean return shown.value == i end
    return g.box {
        overlay = true,
        left = 0,
        top = 0,
        width = function() return M.area.value.w end,
        height = function() return M.area.value.h end,
        align = "center",
        justify = "center",
        present = on,
        (g :: any).video {
            present = function() return on() and not p.animated end,
            player = p,
            width = function() return (box()) end,
            height = function() return select(2, box()) end,
            fit = "fill",
            view = seen,
        },
        g.image {
            present = function() return on() and p.animated end,
            width = function() return M.area.value.w end,
            height = function() return M.area.value.h end,
            fit = "contain",
            src = function() return if on() and p.animated then holds[i].value else "" end,
        },
    }
end

-- What stands for it while it is read: its thumbnail, fitted.
local function waiting(): any
    local thumb = g.computed(function(): string?
        local c = walk.current.value
        if c == "" then return nil end
        return thumbnails:of(c, { size = "xx-large" })
    end)
    return g.image {
        overlay = true,
        left = 0,
        top = 0,
        present = function()
            if walk.video.value then return false end
            return shown.value == nil or (picture() ~= nil and picture().state == "loading")
        end,
        width = function() return M.area.value.w end,
        height = function() return M.area.value.h end,
        fit = "contain",
        src = function() return thumb.value or "" end,
    }
end

local function trouble(): any
    return g.box {
        overlay = true,
        left = 0,
        top = 0,
        width = function() return M.area.value.w end,
        height = function() return M.area.value.h end,
        align = "center",
        justify = "center",
        present = function()
            if walk.missing.value or #walk.list.value == 0 then return true end
            if walk.video.value then return play.player.state == "error" end
            local p = picture()
            return p ~= nil and p.state == "error"
        end,
        g.text {
            text = function()
                if walk.missing.value then return `There is no {walk.name(walk.current.value)} here` end
                if #walk.list.value == 0 then return "No pictures here" end
                if walk.video.value then return "This video could not be played" end
                return "This picture could not be shown"
            end,
            color = look.text_faint,
            font = look.expressive,
            italic = true,
            size = look.font_text,
        },
    }
end

-- `t`: on_active() when the pointer or a finger moves over it; awake();
-- on_full() for a double click on a video; on_menu(x, y) for the right
-- button; on_click() for any click of the left one.
function M.new(t: { [string]: any }): any
    local pinching: { zoom: number }? = nil
    local pointer = { x = 0, y = 0 }
    local held = { x = 0, y = 0 }
    local children: { any } = {}
    for i = 1, SLOTS do table.insert(children, slot_node(i)) end
    table.insert(children, play.node { area = function() return M.area.value end, awake = t.awake })
    table.insert(children, waiting())
    table.insert(children, trouble())
    -- Over it all, what the hand does.
    table.insert(children, g.box {
        id = "view-input",
        overlay = true,
        left = 0,
        top = 0,
        width = function() return M.area.value.w end,
        height = function() return M.area.value.h end,
        drag_threshold = 4,
        on_move = function(x: number, y: number)
            pointer.x, pointer.y = x, y
            t.on_active()
        end,
        on_press = function(_: number, x: number, y: number) held = { x = x, y = y } end,
        -- Where the hand is, not how far it went: the picture goes by the
        -- difference from the last.
        on_drag = function(x: number, y: number)
            M.pan(x - held.x, y - held.y)
            held = { x = x, y = y }
        end,
        -- Over a playing video, the pointer goes with the controls.
        cursor = function()
            return if walk.video.value and play.player.playing and not t.awake() then "none" else "default"
        end,
        on_wheel = function(dx: number, dy: number, steps: boolean): boolean?
            if walk.video.value then
                if steps and dy ~= 0 then play.seek_by(if dy > 0 then -5 else 5) end
                return true
            end
            if steps then
                if dy ~= 0 then M.zoom_by(if dy > 0 then 1 / 1.2 else 1.2, pointer.x, pointer.y) end
            elseif not M.fitted_now() then
                M.pan(-dx, -dy)
            end
            return true
        end,
        on_pinch = function(k: number, _: number, phase: string, x: number, y: number)
            if phase == "begin" then
                pinching = { zoom = g.untracked(function() return zoom.value end) }
            elseif phase == "update" and pinching then
                M.zoom_to(pinching.zoom * k, x, y)
            else
                pinching = nil
            end
            t.on_active()
        end,
        on_swipe = function(direction: string)
            if not M.fitted_now() then return end
            if direction == "left" then walk.go(1) elseif direction == "right" then walk.go(-1) end
        end,
        on_click = function(button: number, x: number, y: number, count: number)
            -- The right button: what can be done, where the pointer is.
            if button == 273 then
                t.on_menu(x, y)
                return
            end
            if button ~= 272 then return end
            t.on_click()
            t.on_active()
            -- A video: a click plays or pauses it, two the whole screen.
            if walk.video.value then
                play.toggle()
                if count == 2 then t.on_full() end
                return
            end
            if count == 2 then
                if M.fitted_now() then M.actual(x, y) else M.fit() end
            end
        end,
    })
    local node: { [any]: any } = {
        grow = 1,
        on_size = function(w: number, h: number) M.area.value = { w = w, h = h } end,
    }
    for _, c in children do table.insert(node, c) end
    return g.box(node)
end

-- What is shown of the picture, for the title and the foot.
function M.state(): string
    local p = picture()
    return if p then p.state else "empty"
end

return M
