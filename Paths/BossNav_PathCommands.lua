-- /bnav path ... and the path keybinds: record marks, then walk them back.
local ADDON, ns = ...
-- from the files loaded before this one
local CaptureMark            = ns.CaptureMark
local FindPath               = ns.FindPath
local FreePathName           = ns.FreePathName
local MarkText               = ns.MarkText
local PathNames              = ns.PathNames
local Paths                  = ns.Paths
local Print                  = ns.Print
local RecordingPath          = ns.RecordingPath
local state                  = ns.state

local lastMarkTime            -- GetTime() of the last mark, for the walk-time hint

local function StartRecording(name, keep)
    if ns.PathActive() then ns.StopWalk(true) end
    local paths = Paths()
    if paths[name] and not keep then
        Print("Path |cffffd100" .. name .. "|r already exists: /bnav path add " .. name .. " adds to it, /bnav path del " .. name .. " removes it.")
        return
    end
    paths[name] = paths[name] or { marks = {} }
    state.pathRec = name
    state.pathSel = name
    lastMarkTime = nil
    ns.PathsChanged()
    Print(string.format("Recording path |cffffd100%s|r (%d marks). Press the Mark Path Spot key (or /bnav path mark [note]) at each turn; /bnav path stop when done.",
        name, #paths[name].marks))
end

-- The Mark key: adds a mark; with nothing recording it starts a path named after the zone.
local function AddMark(note)
    local name, path = RecordingPath()
    if not name then
        StartRecording(FreePathName(GetRealZoneText and GetRealZoneText() or "Path"))
        name, path = RecordingPath()
        if not name then return end
    end
    local now = GetTime()
    local secs = lastMarkTime and math.floor(now - lastMarkTime + 0.5) or nil
    lastMarkTime = now
    local mark = CaptureMark(note, secs)
    path.marks[#path.marks + 1] = mark
    Print(string.format("Mark %d: %s", #path.marks, MarkText(mark)))
    if mark.kind == "room" and not mark.landmark then
        Print("  |cff888888Tip: target a mob or NPC before marking; it becomes the landmark for this spot.|r")
    end
    ns.PathsChanged()
end

-- A mark placed by clicking the world map: mapID and x, y (0..1) of the shown map.
local function AddMapMark(mapID, x, y)
    local name, path = RecordingPath()
    if not name then
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
        StartRecording(FreePathName(info and info.name or "Path"))
        name, path = RecordingPath()
        if not name then return end
    end
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    local mark = { kind = "spot", mapID = mapID, x = x, y = y, zone = info and info.name or nil }
    path.marks[#path.marks + 1] = mark
    lastMarkTime = nil   -- a clicked spot says nothing about walking time
    Print(string.format("Mark %d: %s", #path.marks, MarkText(mark)))
    ns.PathsChanged()
end

-- Removes the last mark of the path being recorded, else of the path the
-- world map panel shows (a saved one picked there, or the one walked).
local function UndoMark()
    local name, path = RecordingPath()
    if not name then name, path = ns.ShownPath() end
    if not name then Print("No path to undo a mark in.") return end
    if #path.marks == 0 then Print("No marks to remove.") return end
    path.marks[#path.marks] = nil
    lastMarkTime = nil
    -- walking past the new end: stop at the last mark left
    local walk = state.pathWalk
    if walk and walk.name == name and walk.step > #path.marks then
        if #path.marks == 0 then ns.StopWalk(true) else walk.step = #path.marks end
    end
    Print("Removed the last mark of |cffffd100" .. name .. "|r (" .. #path.marks .. " left).")
    ns.PathsChanged()
end

local function StopRecording()
    local name, path = RecordingPath()
    if not name then Print("Not recording a path.") return end
    state.pathRec = nil
    if #path.marks == 0 then
        Paths()[name] = nil
        Print("Path |cffffd100" .. name .. "|r had no marks and was dropped.")
        ns.PathsChanged()
        return
    end
    Print(string.format("Saved path |cffffd100%s|r with %d marks. /bnav path go %s walks it.", name, #path.marks, name))
    ns.PathsChanged()
end

local function ListPaths()
    local names = PathNames()
    if #names == 0 then Print("No saved paths. Press the Mark Path Spot key to start one.") return end
    Print("Saved paths:")
    for i, name in ipairs(names) do
        local tag = (state.pathRec == name and " |cffff4040[recording]|r")
            or (state.pathWalk and state.pathWalk.name == name and " |cff40ff40[walking]|r") or ""
        Print(string.format("  %d. %s (%d marks)%s", i, name, #Paths()[name].marks, tag))
    end
end

local function ShowPath(arg)
    local name, path = FindPath(arg)
    if not name and state.pathWalk then name, path = state.pathWalk.name, Paths()[state.pathWalk.name] end
    if not name then Print("No path matching '" .. arg .. "'.") return end
    Print("Path |cffffd100" .. name .. "|r:")
    for i, m in ipairs(path.marks) do Print(string.format("  %d. %s", i, MarkText(m))) end
end

local HELP = {
    "  /bnav path new [name]  start recording a path (no name: named after the zone)",
    "  /bnav path mark [note] add a mark where you stand (also the Mark Path Spot key); inside a dungeon target a mob first",
    "  /bnav path undo | stop remove the last mark (of the recorded or shown path) | finish recording",
    "  /bnav path add <name>  record more marks at the end of a saved path",
    "  /bnav path list | show [name]  list saved paths | print a path's marks",
    "  /bnav path go <name|n> [step]  walk a path: the HUD leads you mark by mark",
    "  /bnav path next | prev | off   next / previous mark (also keybinds) | stop walking",
    "  /bnav path del <name>  delete a saved path",
}

ns.AddCommand({ "path", "paths" }, function(rest)
    local cmd, arg = rest:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    if cmd == "new" or cmd == "rec" or cmd == "record" then
        StartRecording(arg ~= "" and arg or FreePathName(GetRealZoneText and GetRealZoneText() or "Path"))
    elseif cmd == "add" then
        local name = FindPath(arg)
        if not name then Print("No path matching '" .. arg .. "'.") return end
        StartRecording(name, true)
    elseif cmd == "mark" or cmd == "m" then AddMark(arg)
    elseif cmd == "undo" then UndoMark()
    elseif cmd == "stop" or cmd == "save" or cmd == "done" then StopRecording()
    elseif cmd == "list" or cmd == "" then ListPaths()
    elseif cmd == "show" then ShowPath(arg)
    elseif cmd == "go" or cmd == "walk" then
        -- a trailing number is the step to start at: "/bnav path go Maze 3"
        local name = FindPath(arg)
        local step
        if not name then
            local base, n = arg:match("^(.-)%s+(%d+)$")
            if base then name, step = FindPath(base), tonumber(n) end
        end
        if not name then Print("No path matching '" .. arg .. "'. /bnav path list shows them.") return end
        if state.pathRec then StopRecording() end
        ns.StartWalk(name, step)
    elseif cmd == "next" then ns.StepWalk(1)
    elseif cmd == "prev" or cmd == "back" then ns.StepWalk(-1)
    elseif cmd == "off" then ns.StopWalk()
    elseif cmd == "del" or cmd == "delete" then
        local name = FindPath(arg)
        if not name then Print("No path matching '" .. arg .. "'.") return end
        if state.pathRec == name then state.pathRec = nil end
        if state.pathWalk and state.pathWalk.name == name then ns.StopWalk(true) end
        Paths()[name] = nil
        if state.pathSel == name then state.pathSel = nil end
        Print("Deleted path |cffffd100" .. name .. "|r.")
        ns.PathsChanged()
    else
        for _, line in ipairs(HELP) do Print(line) end
    end
end, HELP)

-- shared with the other BossNav files (the world map panel)
ns.AddMapMark = AddMapMark
ns.AddPathMark = AddMark
ns.StartPathRecording = StartRecording
ns.StopPathRecording = StopRecording
ns.UndoPathMark = UndoMark

-- keybinds (Bindings.xml)
function BossNav_PathMark() AddMark() end
function BossNav_PathNext() ns.StepWalk(1) end
function BossNav_PathPrev() ns.StepWalk(-1) end
