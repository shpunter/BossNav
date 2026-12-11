-- A small panel on the right of the game's world map for building paths:
-- start a path, mark where you stand, or turn on "Click map" and left-click
-- the map to drop points there (right-click ends click mode). Lists the
-- path's marks; the map shows them as numbered dots (BossNav_PathMapPins.lua).
local ADDON, ns = ...
-- from the files loaded before this one
local MarkText               = ns.MarkText
local PathNames              = ns.PathNames
local Print                  = ns.Print
local ShownPath              = ns.ShownPath
local state                  = ns.state

local PANEL_W, BTN_W, BTN_H, LIST_ROWS = 210, 96, 22, 12
local panel, clickLayer
local clickMode = false
local ui = {}

--------------------------------------------------------------------------
-- Click mode: an invisible layer over the map catches the click and turns
-- the cursor into a point of the shown map.
--------------------------------------------------------------------------
local function CursorOnMap()
    local c = ns.WorldMapCanvas and ns.WorldMapCanvas()
    if not c then return nil end
    local cx, cy = GetCursorPosition()
    local s = c:GetEffectiveScale()
    local left, top, w, h = c:GetLeft(), c:GetTop(), c:GetWidth(), c:GetHeight()
    if not (left and top and w and w > 0 and h > 0) then return nil end
    local x, y = (cx / s - left) / w, (top - cy / s) / h
    if x <= 0 or x >= 1 or y <= 0 or y >= 1 then return nil end
    return x, y
end

local Refresh   -- defined below

local function SetClickMode(on)
    clickMode = on and true or false
    if clickLayer then clickLayer:SetShown(clickMode) end
    if clickMode then Print("Click mode: left-click the map to add a point, right-click to stop.") end
    Refresh()
end

local function MakeClickLayer()
    local sc = WorldMapFrame.ScrollContainer or WorldMapFrame
    local l = CreateFrame("Button", nil, sc)
    l:SetAllPoints(sc)
    l:SetFrameLevel(math.min(sc:GetFrameLevel() + 9500, 9990))   -- above every map pin
    l:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local tint = l:CreateTexture(nil, "OVERLAY")
    tint:SetAllPoints()
    tint:SetColorTexture(0.2, 0.6, 1, 0.08)   -- faint blue: click mode is on
    l:SetScript("OnClick", function(_, button)
        if button == "RightButton" then SetClickMode(false) return end
        local mapID = ns.WorldMapShownID and ns.WorldMapShownID()
        local x, y = CursorOnMap()
        if mapID and x then ns.AddMapMark(mapID, x, y) end
    end)
    l:Hide()
    return l
end

--------------------------------------------------------------------------
-- Panel
--------------------------------------------------------------------------
local function Button(text, col, row, onClick)
    local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    b:SetSize(BTN_W, BTN_H)
    b:SetPoint("TOPLEFT", panel, "TOPLEFT", 8 + (col - 1) * (BTN_W + 2), -62 - (row - 1) * (BTN_H + 3))
    b:SetText(text)
    b:SetScript("OnClick", function() pcall(onClick) end)
    return b
end

-- Picking another saved path (only while none is recorded or walked).
local function CyclePath(step)
    if state.pathRec or state.pathWalk then Print("Stop recording / walking first.") return end
    local names = PathNames()
    if #names == 0 then Print("No saved paths yet: press New path.") return end
    if #names == 1 then
        Print("Only one saved path (" .. names[1] .. "). New path starts another; the arrows switch between them.")
        return
    end
    local cur = ShownPath()
    local idx = 1
    for i, n in ipairs(names) do if n == cur then idx = i end end
    idx = ((idx - 1 + step) % #names) + 1
    state.pathSel = names[idx]
    Print(string.format("Path %d of %d: |cffffd100%s|r", idx, #names, names[idx]))
    ns.PathsChanged()
end

local function MakePanel()
    panel = CreateFrame("Frame", "BossNavPathPanel", WorldMapFrame)
    panel:SetSize(PANEL_W, 92 + 3 * (BTN_H + 3) + LIST_ROWS * 14)
    -- placed by PlacePanel each time the map opens
    panel:SetClampedToScreen(true)
    panel:SetFrameStrata("FULLSCREEN_DIALOG")
    panel:SetToplevel(true)
    local border = panel:CreateTexture(nil, "BACKGROUND")
    border:SetPoint("TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", 1, -1)
    border:SetColorTexture(0.45, 0.40, 0.25, 0.9)
    local bg = panel:CreateTexture(nil, "BORDER")
    bg:SetAllPoints()
    bg:SetColorTexture(0.03, 0.03, 0.04, 0.92)

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 8, -8)
    title:SetText("BossNav Path")

    local prev = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    prev:SetSize(22, 18)
    prev:SetPoint("TOPLEFT", 8, -26)
    prev:SetText("<")
    prev:SetScript("OnClick", function() CyclePath(-1) end)
    local nxt = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    nxt:SetSize(22, 18)
    nxt:SetPoint("TOPRIGHT", -8, -26)
    nxt:SetText(">")
    nxt:SetScript("OnClick", function() CyclePath(1) end)
    ui.name = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    ui.name:SetPoint("LEFT", prev, "RIGHT", 4, 0)
    ui.name:SetPoint("RIGHT", nxt, "LEFT", -4, 0)
    ui.name:SetWordWrap(false)

    ui.status = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    ui.status:SetPoint("TOPLEFT", 8, -47)
    ui.status:SetWidth(PANEL_W - 16)
    ui.status:SetJustifyH("LEFT")

    Button("New path", 1, 1, function()
        ns.StartPathRecording(ns.FreePathName(GetRealZoneText and GetRealZoneText() or "Path"))
    end)
    Button("Mark here", 2, 1, function() ns.AddPathMark() end)
    ui.click = Button("Click map", 1, 2, function() SetClickMode(not clickMode) end)
    Button("Undo", 2, 2, function() ns.UndoPathMark() end)
    ui.save = Button("Save", 1, 3, function()
        SetClickMode(false)
        ns.StopPathRecording()
    end)
    ui.walk = Button("Walk", 2, 3, function()
        if state.pathWalk then ns.StopWalk() return end
        local name = ShownPath()
        if not name then Print("No path yet: press New path, then add points.") return end
        if state.pathRec then SetClickMode(false) ns.StopPathRecording() end
        ns.StartWalk(name)
    end)

    ui.rows = {}
    for i = 1, LIST_ROWS do
        local r = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r:SetPoint("TOPLEFT", 8, -62 - 3 * (BTN_H + 3) - 6 - (i - 1) * 14)
        r:SetWidth(PANEL_W - 16)
        r:SetJustifyH("LEFT")
        r:SetWordWrap(false)
        ui.rows[i] = r
    end
end

Refresh = function()
    if not panel then return end
    if ui.click then ui.click:SetText(clickMode and "|cff40ff40Click map: ON|r" or "Click map") end
    local name, path = ShownPath()
    ui.name:SetText(name and string.format("%s |cff888888(%d)|r", name, #path.marks) or "|cff888888no paths yet|r")
    if state.pathRec then
        ui.status:SetText("|cffff4040Recording|r: add points, then Save.")
    elseif state.pathWalk then
        ui.status:SetText(string.format("|cff40ff40Walking|r: step %d of %d.", state.pathWalk.step, path and #path.marks or 0))
    else
        ui.status:SetText(name and "Saved. Walk leads you along it." or "New path, then add points.")
    end
    ui.walk:SetText(state.pathWalk and "Stop walk" or "Walk")
    if state.pathRec then ui.save:Enable() else ui.save:Disable() end

    -- the last LIST_ROWS marks (the newest is what you just added)
    local marks = path and path.marks or {}
    local first = math.max(1, #marks - LIST_ROWS + 1)
    local walkStep = state.pathWalk and state.pathWalk.step
    for i = 1, LIST_ROWS do
        local idx = first + i - 1
        local m = marks[idx]
        if m then
            local color = (walkStep == idx and "|cffffd100") or ((walkStep and idx < walkStep) and "|cff888888") or "|cffffffff"
            ui.rows[i]:SetText(string.format("%s%d. %s|r", color, idx, MarkText(m)))
        else
            ui.rows[i]:SetText("")
        end
    end
end

-- Right of the map and of the quest list beside it, never over either.
-- Pinned to the map picture, not WorldMapFrame: in windowed mode
-- WorldMapFrame can be as wide as the screen. No room on the right (map at
-- the screen edge): left of the map picture instead.
local function PlacePanel()
    if not panel then return end
    local map = WorldMapFrame.ScrollContainer or WorldMapFrame
    local anchor = map
    local quests = QuestMapFrame
    if quests and quests.IsVisible and quests:IsVisible() and quests:GetRight()
        and map:GetRight() and quests:GetRight() > map:GetRight() then
        anchor = quests
    end
    panel:ClearAllPoints()
    local right, screen = anchor:GetRight(), UIParent:GetRight()
    if right and screen and right + 6 + PANEL_W > screen then
        panel:SetPoint("TOPRIGHT", map, "TOPLEFT", -6, 0)
    else
        panel:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 6, 0)
    end
end

local function SetupPathPanel()
    if panel or not WorldMapFrame then return end
    MakePanel()
    clickLayer = MakeClickLayer()
    -- closing the map ends click mode, so the next map open behaves normally
    WorldMapFrame:HookScript("OnHide", function() if clickMode then SetClickMode(false) end end)
    WorldMapFrame:HookScript("OnShow", function() ns.SafeCall(PlacePanel) ns.SafeCall(Refresh) end)
    -- the quest list opening or closing beside the map moves the panel too
    if QuestMapFrame and QuestMapFrame.HookScript then
        QuestMapFrame:HookScript("OnShow", function() ns.SafeCall(PlacePanel) end)
        QuestMapFrame:HookScript("OnHide", function() ns.SafeCall(PlacePanel) end)
    end
    PlacePanel()
    Refresh()
end

-- errors are printed in chat (ns.SafeCall), not hidden
ns.SafeCall(SetupPathPanel)
ns.OnPathsChanged(function() SetupPathPanel() Refresh() end)

-- The world map may be created after this file loads: try again then.
local setupEvents = CreateFrame("Frame")
setupEvents:RegisterEvent("PLAYER_ENTERING_WORLD")
setupEvents:RegisterEvent("ADDON_LOADED")
setupEvents:SetScript("OnEvent", function()
    if not WorldMapFrame then return end
    ns.SafeCall(SetupPathPanel)
    ns.SafeCall(ns.SetupPathMapPins)
    if panel then setupEvents:UnregisterAllEvents() end
end)

-- /bnav path panel: show or hide the panel on the world map
-- /bnav pathpanel test: say why the panel is missing
ns.AddCommand("pathpanel", function(rest)
    if rest == "test" then
        Print("WorldMapFrame: " .. tostring(WorldMapFrame ~= nil) .. ", ScrollContainer: "
            .. tostring(WorldMapFrame and WorldMapFrame.ScrollContainer ~= nil) .. ", panel made: " .. tostring(panel ~= nil))
        if panel then
            local l, t = panel:GetLeft(), panel:GetTop()
            Print(string.format("panel shown: %s, visible: %s, at %s, %s, size %dx%d",
                tostring(panel:IsShown()), tostring(panel:IsVisible()), tostring(l and math.floor(l)), tostring(t and math.floor(t)),
                math.floor(panel:GetWidth()), math.floor(panel:GetHeight())))
        end
        return
    end
    if not panel then ns.SafeCall(SetupPathPanel) end
    if not panel then Print("The panel could not be made: /bnav pathpanel test says why.") return end
    panel:SetShown(not panel:IsShown())
    Print("Path panel on the world map " .. (panel:IsShown() and "on" or "off") .. ".")
end, {
    "  /bnav pathpanel       show / hide the path panel next to the world map (New path, Mark here, Click map...)",
    "  /bnav pathpanel test  print why the panel is not showing",
})
