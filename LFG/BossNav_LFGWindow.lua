-- Hides (alpha 0, not clickable) the rows that fail the role or level filter in the
-- Looking For Group window.
--
-- The window's own result list and redraw functions are never changed or
-- called from here: doing that marks the window as touched by an addon, and
-- the client then blocks the window's next search ("Search() blocked").
-- Instead, after the window draws, each visible row is only read (its
-- resultID) and given a lower alpha when it fails the filter. Changing a
-- row's alpha does not touch the window's data, so searching stays allowed.
local ADDON, ns = ...
-- from the files loaded before this one
local LFGMatches             = ns.LFGMatches
local LFGFilterActive        = ns.LFGFilterActive
local Print                  = ns.Print

-- fully invisible; the row keeps its place (moving rows breaks scrolling)
local HIDDEN = 0

-- the scrolling result list of each client style
local function ScrollBoxes()
    local list = {}
    local browse = _G.LFGBrowseFrame
    if browse and browse.ScrollBox then list[#list + 1] = browse.ScrollBox end
    local panel = _G.LFGListFrame and _G.LFGListFrame.SearchPanel
    if panel and panel.ScrollBox then list[#list + 1] = panel.ScrollBox end
    return list
end

local function FadeRow(row)
    local id = type(row) == "table" and rawget(row, "resultID")
    if type(id) ~= "number" or not row.SetAlpha then return end
    local keep = not LFGFilterActive() or LFGMatches(id)
    row:SetAlpha(keep and 1 or HIDDEN)
    -- an invisible row must not be clickable either
    if row.EnableMouse then pcall(row.EnableMouse, row, keep) end
end

local function FadeRows()
    for _, box in ipairs(ScrollBoxes()) do
        if box:IsVisible() and type(box.ForEachFrame) == "function" then
            pcall(box.ForEachFrame, box, FadeRow)
        end
    end
end

-- rows are reused while scrolling, so fade again after every redraw
local hooked = {}
local function TryHook()
    for _, box in ipairs(ScrollBoxes()) do
        if not hooked[box] and type(box.Update) == "function" then
            hooksecurefunc(box, "Update", FadeRows)
            box:HookScript("OnShow", FadeRows)
            hooked[box] = true
        end
    end
end

-- after the filter changed: fade again, without asking the window to redraw
local function RefreshLFGWindow()
    TryHook()
    FadeRows()
end

-- /bnav lfg window: where the checkboxes and the row fading took
local function LFGWindowReport()
    TryHook()
    local checksHost = ns.LFGChecksHost and ns.LFGChecksHost()
    Print("Checkboxes attached to: " .. tostring(checksHost or "no window found"))
    local n = 0
    for _ in pairs(hooked) do n = n + 1 end
    if n > 0 then
        Print("Row fading active on " .. n .. " result list(s).")
    else
        Print("Row fading not active yet (open the Looking For Group window first). " ..
            "/bnav lfg list still works.")
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", TryHook)

-- shared with the other BossNav files
ns.LFGWindowReport = LFGWindowReport
ns.RefreshLFGWindow = RefreshLFGWindow
