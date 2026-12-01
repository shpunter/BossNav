-- /bnav pos: what the client reports about where you are (zone, map ID,
-- position, facing, map art), raw and filtered, so a map problem can be
-- pinned down.
local ADDON, ns = ...
-- from the files loaded before this one
local MapName                = ns.MapName
local MapWorldSize           = ns.MapWorldSize
local PlayerFacing           = ns.PlayerFacing
local PlayerMapID            = ns.PlayerMapID
local PlayerPos              = ns.PlayerPos
local Print                  = ns.Print
local state                  = ns.state

local function Diagnostics()
    local zone, sub = GetRealZoneText(), GetSubZoneText()
    local inInst, instType = IsInInstance()
    local mapID = PlayerMapID()
    local px, py = PlayerPos(mapID)
    local facing = PlayerFacing()
    Print(string.format("Zone: %s / %s  instance=%s(%s)", tostring(zone), tostring(sub), tostring(inInst), tostring(instType)))
    -- Raw client answers, unfiltered, so a failure can be pinned down
    local okB, rawBest = pcall(function() return C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") end)
    local okP, rawPos = pcall(function()
        if not (mapID and C_Map and C_Map.GetPlayerMapPosition) then return "no api/map" end
        local v = C_Map.GetPlayerMapPosition(mapID, "player")
        if not v then return "nil" end
        if v.GetXY then local x, y = v:GetXY() return string.format("%.4f, %.4f", x or -1, y or -1) end
        return tostring(v.x) .. ", " .. tostring(v.y)
    end)
    local okU, rawUnit = pcall(function()
        if not UnitPosition then return "no api" end
        local y, x, z, inst = UnitPosition("player")
        return string.format("%s, %s, %s inst=%s", tostring(x), tostring(y), tostring(z), tostring(inst))
    end)
    Print(string.format("raw: GetBestMapForUnit=%s  GetPlayerMapPosition=%s  UnitPosition=%s",
        okB and tostring(rawBest) or ("err " .. tostring(rawBest)),
        okP and tostring(rawPos) or ("err " .. tostring(rawPos)),
        okU and tostring(rawUnit) or ("err " .. tostring(rawUnit))))
    Print(string.format("uiMapID: %s (%s)  pos: %s  facing: %s",
        tostring(mapID), tostring(MapName(mapID)),
        px and string.format("%.1f, %.1f", px * 100, py * 100) or "n/a",
        facing and string.format("%.2f", facing) or "n/a"))
    local layers = 0
    if mapID and C_Map and C_Map.GetMapArtLayers then
        local ok, l = pcall(C_Map.GetMapArtLayers, mapID)
        if ok and type(l) == "table" then layers = #l end
    end
    local ww, wh = MapWorldSize(mapID)
    Print(string.format("Native art layers: %d  world size: %s  dungeon data: %s  floor: %s",
        layers, ww and string.format("%.0fx%.0f yd", ww, wh) or "n/a",
        state.cfg and state.cfg.name or "none", tostring(state.shownFloor or state.autoFloor or "-")))
end

ns.AddCommand("pos", Diagnostics)
