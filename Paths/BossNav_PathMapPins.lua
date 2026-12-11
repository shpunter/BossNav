-- The shown path (BossNav_PathStore.lua ShownPath) drawn on the game's world
-- map: a numbered dot per outside mark and a line from each to the next.
-- The step you are walking to is yellow, steps behind you are grey.
-- Inside-dungeon marks (rooms) have no position and are not drawn.
local ADDON, ns = ...
-- from the files loaded before this one
local MapPosFromWorld        = ns.MapPosFromWorld
local ShownPath              = ns.ShownPath
local WorldPos               = ns.WorldPos
local state                  = ns.state

local DOT_TEX = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local DOT_SIZE = 16
local pins, lines = {}, {}

local function GetDot(i, c)
    if not pins[i] then
        local p = CreateFrame("Frame", nil, c)
        p:SetSize(DOT_SIZE, DOT_SIZE)
        p.layer = 30   -- above entrances (10) and quest givers
        p.dot = p:CreateTexture(nil, "ARTWORK")
        p.dot:SetAllPoints()
        p.dot:SetTexture(DOT_TEX)
        p.num = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        p.num:SetPoint("CENTER", 0, 0)
        pins[i] = p
    end
    return pins[i]
end

-- Lines live on the canvas itself (they zoom with it); CreateLine is a
-- modern client call, so without it the dots are drawn alone.
local function GetLine(i, c)
    if lines[i] == nil then
        local ok, l = pcall(c.CreateLine, c, nil, "OVERLAY")
        lines[i] = ok and l or false
        if l then l:SetColorTexture(1, 0.82, 0, 0.8) end
    end
    return lines[i] or nil
end

local function HidePathMapPins()
    for _, p in ipairs(pins) do p:Hide() end
    for _, l in ipairs(lines) do if l then l:Hide() end end
end

-- A spot mark as 0..1 fractions of the shown map, or nil when it is off it.
local function OnShownMap(m, mapID)
    if m.kind ~= "spot" or not m.mapID then return nil end
    if m.mapID == mapID then return m.x, m.y end
    local cont, wx, wy = WorldPos(m.mapID, m.x, m.y)
    if cont then return MapPosFromWorld(cont, wx, wy, mapID) end
    return nil
end

local function RefreshPathMapPins()
    local c = ns.WorldMapCanvas and ns.WorldMapCanvas()
    local mapID = ns.WorldMapShownID and ns.WorldMapShownID()
    local name, path = ShownPath()
    if not (c and mapID and path and WorldMapFrame:IsShown()) then HidePathMapPins() return end
    local w, h = c:GetWidth(), c:GetHeight()
    if not (w and h and w > 0) then HidePathMapPins() return end
    local cs = c:GetScale()
    if not cs or cs <= 0 then cs = 1 end
    local walkStep = state.pathWalk and state.pathWalk.name == name and state.pathWalk.step or nil

    local dots, nLines, prevX, prevY = 0, 0, nil, nil
    for i, m in ipairs(path.marks) do
        local fx, fy = OnShownMap(m, mapID)
        if fx then
            dots = dots + 1
            local p = GetDot(dots, c)
            ns.WorldMapPlacePin(p, c, fx, fy)
            p.num:SetText(i)
            if walkStep and i == walkStep then
                p.dot:SetVertexColor(1, 0.82, 0, 1)
                p:SetSize(DOT_SIZE + 4, DOT_SIZE + 4)
            elseif walkStep and i < walkStep then
                p.dot:SetVertexColor(0.45, 0.45, 0.45, 0.9)
                p:SetSize(DOT_SIZE, DOT_SIZE)
            else
                p.dot:SetVertexColor(0.15, 0.55, 1, 1)
                p:SetSize(DOT_SIZE, DOT_SIZE)
            end
            p:Show()
            if prevX then
                local l = GetLine(nLines + 1, c)
                if l then
                    nLines = nLines + 1
                    l:SetThickness(3 / cs)
                    l:SetStartPoint("TOPLEFT", c, prevX * w, -prevY * h)
                    l:SetEndPoint("TOPLEFT", c, fx * w, -fy * h)
                    l:Show()
                end
            end
            prevX, prevY = fx, fy
        else
            prevX, prevY = nil, nil   -- a room mark or another map breaks the line
        end
    end
    for j = dots + 1, #pins do pins[j]:Hide() end
    for j = nLines + 1, #lines do if lines[j] then lines[j]:Hide() end end
end

-- Redraw with the map (open, zoom, map change) and when a path changes.
local hooked = false
local function SetupPathMapPins()
    if hooked or not WorldMapFrame then return end
    hooked = true
    local function refresh() pcall(RefreshPathMapPins) end
    if WorldMapFrame.OnMapChanged then hooksecurefunc(WorldMapFrame, "OnMapChanged", refresh) end
    if WorldMapFrame.OnCanvasScaleChanged then hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", refresh) end
    WorldMapFrame:HookScript("OnShow", refresh)
    WorldMapFrame:HookScript("OnHide", HidePathMapPins)
end

SetupPathMapPins()
ns.OnPathsChanged(function() SetupPathMapPins() RefreshPathMapPins() end)

-- shared with the other BossNav files
ns.RefreshPathMapPins = RefreshPathMapPins
ns.SetupPathMapPins = SetupPathMapPins
