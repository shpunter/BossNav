-- A "Reload" button at the right end of the filter bar in BossNav's group
-- finder window (BossNav_LFGCopy.lua): it runs the search again, the same
-- as the refresh button in the game's own group finder window.
-- It doesn't search by itself: it presses the game's refresh button through
-- a secure click (SecureActionButtonTemplate, type "click"), so the game
-- never blocks it as an addon action. The game's button is looked up each
-- time the window opens, because the game's window loads late.
-- The button is hidden when no refresh button is found.
local ADDON, ns = ...
-- from the files loaded before this one
local filters = ns.LFGCopyFilters

-- where the game keeps its refresh button, per client style; first one found wins
local function FindRefresh()
    local candidates = {
        function() return _G.LFGBrowseFrameRefreshButton end,
        function() return LFGBrowseFrame and LFGBrowseFrame.RefreshButton end,
        function() return LFGListFrame and LFGListFrame.SearchPanel and LFGListFrame.SearchPanel.RefreshButton end,
        function() return _G.LFGListFrameSearchPanelRefreshButton end,
    }
    for _, get in ipairs(candidates) do
        local ok, b = pcall(get)
        if ok and type(b) == "table" and b.Click then return b end
    end
end

local btn = CreateFrame("Button", "BossNavLFGReload", filters, "SecureActionButtonTemplate,UIPanelButtonTemplate")
btn:SetSize(64, 20)
btn:SetPoint("TOPRIGHT", filters, "TOPRIGHT", -2, -4)
btn:SetText("Reload")
btn:SetNormalFontObject("GameFontNormalSmall")
btn:SetHighlightFontObject("GameFontHighlightSmall")
btn:RegisterForClicks("AnyUp", "AnyDown")   -- modern clients act on down or up, per setting
btn:SetAttribute("type", "click")
btn:Hide()

-- point the button at the game's refresh button (not allowed in combat)
local function Attach()
    if InCombatLockdown() then return end
    local target = FindRefresh()
    btn:SetAttribute("clickbutton", target)
    btn:SetShown(target ~= nil)
end

filters:HookScript("OnShow", Attach)
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")   -- retry once combat ends
events:SetScript("OnEvent", Attach)
