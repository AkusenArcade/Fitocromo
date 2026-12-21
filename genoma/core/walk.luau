--!strict
-- What is shown, and what comes before and after it: the files asked for,
-- or the pictures of the folder of the one asked for (or of the folder
-- asked for), in the order names sort as people do, followed as the folder
-- changes.
local g = require("@genoma")
local mime = require("@genoma/mime")

local M = {}

-- What is walked through: pictures and videos.
M.KINDS = { "image/*", "video/*" }

-- What each file of the folder is, as the folder says.
local kinds: { [string]: string } = {}
-- And the rest the folder says of it: size, modified.
local entries: { [string]: any } = {}

local function parent(path: string): string
    local up = string.match(path, "^(.*)/[^/]*$")
    return if up == nil or up == "" then "/" else up
end

function M.name(path: string): string
    return string.match(path, "([^/]+)/*$") or path
end

-- The files asked for by name, when several were; else nil and the folder.
local fixed = g.signal(nil :: { string }?)
local folder = g.signal("")
-- The file shown, by path ("" for none).
M.current = g.signal("")

-- Made here, with the module: made inside the list below, it would be
-- stopped each time the list is worked out again.
local dir = g.directory {
    path = function() return if folder.value ~= "" then folder.value else "/" end,
    kinds = M.KINDS,
    folders_first = true,
    watch = true,
}
local function directory(): any return dir end

-- The paths walked through, in order.
M.list = g.computed(function(): { string }
    local f = fixed.value
    if f then return f end
    if folder.value == "" then return {} end
    local d = directory()
    -- The folder before, still shown while the one asked is read.
    if d.path ~= folder.value then return {} end
    local out: { string } = {}
    for _, e in d:slice(1, d.count) do
        if not e.dir and not e.broken then
            table.insert(out, e.path)
            kinds[e.path] = e.mime
            entries[e.path] = e
        end
    end
    return out
end)

-- Whether a file is a video: as its folder says, or as its name and its
-- beginning do.
function M.is_video(path: string): boolean
    if path == "" then return false end
    local kind = kinds[path]
    if kind == nil then
        local ok, found = pcall(function() return mime:of(path) end)
        kind = if ok then found else ""
        kinds[path] = kind
    end
    return string.sub(kind :: string, 1, 6) == "video/"
end

-- What the folder says of a file (size, modified, mime), or nil.
function M.entry(path: string): any
    local _ = M.list.value
    return entries[path]
end

-- Its type, as the folder or the file says.
function M.kind(path: string): string
    M.is_video(path)
    return kinds[path] or ""
end

-- Whether the one shown is a video.
M.video = g.computed(function(): boolean
    local c = M.current.value
    local _ = M.list.value
    return M.is_video(c)
end)

-- Where the one shown is in the list (1-based), or nil.
M.index = g.computed(function(): number?
    local c = M.current.value
    for i, p in M.list.value do
        if p == c then return i end
    end
    return nil
end)

-- The one `by` places from the one shown, or nil past either end. From
-- one that is not among them (asked for, but not there), the first or the
-- last.
function M.beside(by: number): string?
    local list = M.list.value
    local i = M.index.value
    if i == nil then
        if by > 0 then return list[by] end
        if by < 0 then return list[#list + 1 + by] end
        return nil
    end
    return list[i + by]
end

-- Whether the one shown was asked for but is not there: its folder is read
-- and it is not in it.
M.missing = g.computed(function(): boolean
    local c = M.current.value
    if c == "" or fixed.value ~= nil then return false end
    return dir.path == folder.value and not dir.loading and M.index.value == nil
end)

function M.go(by: number)
    local to = g.untracked(function() return M.beside(by) end)
    if to then M.current.value = to end
end

function M.first() local l = g.untracked(function() return M.list.value end) if #l > 0 then M.current.value = l[1] end end
function M.last() local l = g.untracked(function() return M.list.value end) if #l > 0 then M.current.value = l[#l] end end

-- Gone from the files asked for (thrown away); a folder forgets by itself.
function M.forget(path: string)
    local f = g.untracked(function() return fixed.value end)
    if f == nil then return end
    local kept: { string } = {}
    for _, p in f do
        if p ~= path then table.insert(kept, p) end
    end
    fixed.value = kept
end

-- What it is asked to show: lines "f:/path" (a file) or "d:/path" (a
-- folder), as the launcher writes them.
function M.open(asked: { string })
    local files: { string } = {}
    for _, line in asked do
        local kind, path = string.match(line, "^(%a):(.+)$")
        if kind == "d" then
            fixed.value = nil
            folder.value = path
            -- The first picture, once the folder is read.
            M.current.value = ""
            return
        elseif kind == "f" then
            table.insert(files, path)
        end
    end
    if #files == 1 then
        fixed.value = nil
        folder.value = parent(files[1])
        M.current.value = files[1]
    elseif #files > 1 then
        fixed.value = files
        M.current.value = files[1]
    end
end

-- A folder asked for shows its first picture once it is read.
g.watch(function() return M.list.value end, function(list: { string })
    if #list > 0 and g.untracked(function() return M.current.value end) == "" then M.first() end
end)

return M
