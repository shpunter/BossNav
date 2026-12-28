-- Keeps the game's Looking For Group window 500 pixels away from the left
-- edge of the screen. BossNav's own group finder window hangs on its right
-- side (BossNav_LFGCopy.lua), so it moves along.
--
-- The game places the window again each time it opens or another window opens
-- next to it. This only follows up on that placement; the game's own window
-- settings (UIPanelWindows) stay untouched, because changing them from an
-- addon can make the game block windows in combat.
local ADDON, ns = ...

local LEFT_GAP = 500          -- real screen pixels

-- the gap in the window's own units: the screen is always 768 units high at scale 1
local function GapFor(frame)
    local _, screenHeight = GetPhysicalScreenSize()
    return LEFT_GAP * 768 / screenHeight / frame:GetEffectiveScale()
end

local moving = false
local function KeepGap(frame)
    if moving or (InCombatLockdown() and frame:IsProtected()) then return end
    local point, relativeTo, relativePoint, x, y = frame:GetPoint(1)
    if point ~= "TOPLEFT" or relativePoint ~= "TOPLEFT" then return end
    local gap = GapFor(frame)
    -- already further right: another game window is open on its left
    if x >= gap then return end
    moving = true
    frame:SetPoint(point, relativeTo, relativePoint, gap, y)
    moving = false
end

-- the game loads this window late, so look for it after every addon load
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self)
    local frame = _G.LFGParentFrame
    if not frame then return end
    self:UnregisterAllEvents()
    hooksecurefunc(frame, "SetPoint", KeepGap)
    if frame:IsShown() then KeepGap(frame) end
end)
