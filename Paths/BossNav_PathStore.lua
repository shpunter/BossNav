-- Saved paths: your own chains of marks, recorded with the Mark Path Spot key
-- and walked back later mark by mark (BossNav_PathWalk.lua).
--
-- BossNavDB.paths[name] = { marks = { mark, mark, ... } }
-- A mark is one of two kinds (BossNav_PathMark.lua builds them):
--   kind "spot": outside, where the game shows your position:
--                mapID, x, y (0..1 of that map), zone, sub, note, secs
--   kind "room": inside a dungeon, where it hides your position:
--                zone, sub (room name), landmark (target name), npc (NPC ID), note, secs
-- secs: seconds since the mark before it was made (a walking-time hint).
local ADDON, ns = ...
-- from the files loaded before this one
local DB                     = ns.DB
local state                  = ns.state

local function Paths()
    local db = DB()
    db.paths = db.paths or {}
    return db.paths
end

-- Path names in a fixed order, so "/bnav path go 2" always means the same one.
local function PathNames()
    local names = {}
    for name in pairs(Paths()) do names[#names + 1] = name end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    return names
end

-- A path by number in the list, exact name, or the first name holding the text.
-- Returns name, path or nil.
local function FindPath(text)
    text = (text or ""):match("^%s*(.-)%s*$")
    if text == "" then return nil end
    local names = PathNames()
    local n = tonumber(text)
    if n and names[n] then return names[n], Paths()[names[n]] end
    local lower = text:lower()
    for _, name in ipairs(names) do
        if name:lower() == lower then return name, Paths()[name] end
    end
    for _, name in ipairs(names) do
        if name:lower():find(lower, 1, true) then return name, Paths()[name] end
    end
    return nil
end

-- A free name like "Wailing Caverns 2" for a path started without a name.
local function FreeName(base)
    base = (base and base ~= "") and base or "Path"
    local paths = Paths()
    if not paths[base] then return base end
    local i = 2
    while paths[base .. " " .. i] do i = i + 1 end
    return base .. " " .. i
end

-- Recording: state.pathRec is the name of the path the Mark key adds to.
local function RecordingPath()
    local name = state.pathRec
    local path = name and Paths()[name]
    if not path then state.pathRec = nil return nil end
    return name, path
end

-- The panel on the world map and the map pins redraw when a path changes.
local listeners = {}
local function OnPathsChanged(fn) listeners[#listeners + 1] = fn end
local function PathsChanged()
    for _, fn in ipairs(listeners) do pcall(fn) end
end

-- The path the world map panel shows: the one recorded or walked, else the
-- one you picked there (state.pathSel), else the first saved one.
local function ShownPath()
    local paths = Paths()
    local name = state.pathRec or (state.pathWalk and state.pathWalk.name) or state.pathSel
    if name and paths[name] then return name, paths[name] end
    local first = PathNames()[1]
    if first then return first, paths[first] end
    return nil
end

-- shared with the other BossNav files
ns.OnPathsChanged = OnPathsChanged
ns.PathsChanged = PathsChanged
ns.ShownPath = ShownPath
ns.FindPath = FindPath
ns.FreePathName = FreeName
ns.PathNames = PathNames
ns.Paths = Paths
ns.RecordingPath = RecordingPath
