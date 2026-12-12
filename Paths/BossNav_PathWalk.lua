-- Walking a saved path: the HUD leads you to one mark at a time, like a
-- path through a maze. Outside the arrow points at the mark and it is ticked
-- off when you are within ARRIVE_YD. Inside a dungeon (position hidden) the
-- HUD names the room and landmark; reaching a new room or targeting the
-- landmark ticks it off, else the Next Path Step key does.
local ADDON, ns = ...
-- from the files loaded before this one
local DirectionWord          = ns.DirectionWord
local GetMinimapPin          = ns.GetMinimapPin
local HideMinimapPins        = ns.HideMinimapPins
local HideMinimapPinsFrom    = ns.HideMinimapPinsFrom
local MapWorldSize           = ns.MapWorldSize
local MarkText               = ns.MarkText
local Paths                  = ns.Paths
local PlaceMinimapPin        = ns.PlaceMinimapPin
local PlayerFacing           = ns.PlayerFacing
local PlayerMapID            = ns.PlayerMapID
local PlayerPos              = ns.PlayerPos
local Print                  = ns.Print
local SetIcon                = ns.SetIcon
local TargetLandmark         = ns.TargetLandmark
local atan2                  = ns.atan2
local hud                    = ns.hud
local state                  = ns.state

local ARRIVE_YD = 5
local PATH_ICON = "Interface\\Icons\\INV_Misc_Map_01"

-- state.pathWalk = { name = "...", step = n, startTarget = "..." }
local function Walking()
    local walk = state.pathWalk
    local path = walk and Paths()[walk.name]
    if not path or not path.marks[walk.step] then return nil end
    return walk, path, path.marks[walk.step]
end

local function PathActive()
    return Walking() ~= nil
end

local function TargetKey()
    local name, npc = TargetLandmark()
    if not name and not npc then return nil end
    return tostring(npc or name)
end

local function SayStep()
    local walk, path, mark = Walking()
    if not walk then return end
    Print(string.format("Path |cffffd100%s|r step %d/%d: %s", walk.name, walk.step, #path.marks, MarkText(mark)))
end

local function StopWalk(quiet)
    if not state.pathWalk then
        if not quiet then Print("Not walking a path.") end
        return
    end
    state.pathWalk = nil
    HideMinimapPins()
    ns.PathsChanged()
    if not quiet then Print("Path navigation off.") end
    ns.UpdateHUDVisibility()
    if BossNav_UpdateLive then pcall(BossNav_UpdateLive, true) end
end

-- Jump to a step (clamped). Past the last mark the path is finished.
local function GoToStep(step)
    local walk, path = state.pathWalk, state.pathWalk and Paths()[state.pathWalk.name]
    if not path then return end
    if step > #path.marks then
        Print("Path |cffffd100" .. walk.name .. "|r finished.")
        StopWalk(true)
        return
    end
    walk.step = math.max(1, step)
    walk.startTarget = TargetKey()   -- a mob already targeted does not count as arriving
    SayStep()
    ns.PathsChanged()
end

local function StartWalk(name, step)
    local path = Paths()[name]
    if not path or #path.marks == 0 then Print("Path '" .. tostring(name) .. "' has no marks.") return end
    state.pathRec = nil   -- walking and recording at once would mix them up
    state.pathWalk = { name = name, step = 1 }
    state.pathSel = name
    GoToStep(step or 1)
    ns.UpdateHUDVisibility()
end

local function StepWalk(delta)
    if not state.pathWalk then Print("Not walking a path: /bnav path go <name>.") return end
    GoToStep(state.pathWalk.step + delta)
end

-- Yards east and south from you to an outside mark, or nil.
local function OffsetToMark(mark, mapID, px, py)
    if not (mark.mapID and mapID and px) then return nil end
    local cont, wx, wy = ns.WorldPos(mapID, px, py)
    local mcont, mx, my = ns.WorldPos(mark.mapID, mark.x, mark.y)
    if cont and mcont then
        if cont ~= mcont then return nil end
        -- world x grows north, y grows west
        return -(my - wy), -(mx - wx)
    end
    if mark.mapID == mapID then
        local ww, wh = MapWorldSize(mapID)
        if ww then return (mark.x - px) * ww, (mark.y - py) * wh end
    end
    return nil
end

-- Inside: reached when you step into the mark's room (if the room is new
-- compared to the mark before) or target its landmark.
local function RoomReached(walk, path, mark)
    local key = TargetKey()
    if key ~= walk.startTarget then walk.startTarget = nil end
    if key and walk.startTarget == nil and (key == tostring(mark.npc) or key == mark.landmark) then
        return true
    end
    local prev = path.marks[walk.step - 1]
    local roomIsNew = not prev or prev.sub ~= mark.sub
    if mark.sub and roomIsNew and GetSubZoneText() == mark.sub then return true end
    return false
end

local function CanAutoTick(walk, path, mark)
    if mark.landmark or mark.npc then return true end
    local prev = path.marks[walk.step - 1]
    return mark.sub ~= nil and (not prev or prev.sub ~= mark.sub)
end

local function ShowHUD(walk, path, mark, sub)
    SetIcon(hud.icon, PATH_ICON)
    hud.icon:SetSize(34, 34)
    hud.main:SetText(string.format("|cffffd100Path: %s|r  |cff888888step %d/%d|r", walk.name, walk.step, #path.marks))
    hud.sub:SetText(sub)
end

-- Called by the live ticker instead of the boss / travel arrow while a path is walked.
local function UpdatePathLive()
    local walk, path, mark = Walking()
    if not walk then return end
    local mapID = PlayerMapID()
    local px, py
    if mapID then px, py = PlayerPos(mapID) end
    local dxE, dyS
    if mark.kind == "spot" then dxE, dyS = OffsetToMark(mark, mapID, px, py) end

    if dxE then
        local yards = math.sqrt(dxE * dxE + dyS * dyS)
        if yards < ARRIVE_YD then GoToStep(walk.step + 1) return end
        local facing = PlayerFacing()
        local rel = atan2(-dxE, -dyS) - (facing or 0)
        if hud.arrow.SetRotation then hud.arrow:SetRotation(rel) end
        hud.arrow:Show()
        local dir = facing and DirectionWord(rel) or "see map"
        ShowHUD(walk, path, mark, string.format("%d yd, %s  |cff888888%s|r", math.floor(yards), dir, mark.note or mark.sub or ""))
        local p = GetMinimapPin(1)
        local clamped = PlaceMinimapPin(p, dxE, dyS, facing)
        p:SetSize(16, 16)
        SetIcon(p.icon, PATH_ICON)
        p.icon:SetAlpha(clamped and 0.55 or 1)
        p.ring:Show()
        p:Show()
        HideMinimapPinsFrom(2)
        return
    end

    hud.arrow:Hide()
    HideMinimapPins()
    if mark.kind == "room" and RoomReached(walk, path, mark) then GoToStep(walk.step + 1) return end
    local hint = CanAutoTick(walk, path, mark) and "" or "  |cff888888(Next Path Step key when there)|r"
    if mark.kind == "spot" then hint = "  |cff888888(your position is hidden here)|r" end
    ShowHUD(walk, path, mark, MarkText(mark) .. hint)
end

-- shared with the other BossNav files
ns.PathActive = PathActive
ns.StartWalk = StartWalk
ns.StepWalk = StepWalk
ns.StopWalk = StopWalk
ns.UpdatePathLive = UpdatePathLive
