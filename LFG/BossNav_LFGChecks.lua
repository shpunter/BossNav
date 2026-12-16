-- Tank / Heal / DD checkboxes in a bar at the top of BossNav's own group
-- finder window (BossNav_LFGCopy.lua), so it shows and hides with it.
-- Ticking a box is the same as /bnav lfg tank|heal|dps.
-- Two level boxes (from - to) are the same as /bnav lfg lvl 48 55; the
-- range applies when you press Enter or leave the box.
local ADDON, ns = ...
-- from the files loaded before this one
local LFGIsChecked           = ns.LFGIsChecked
local LFGToggleRole          = ns.LFGToggleRole
local LFGAutoInviteOn        = ns.LFGAutoInviteOn
local LFGAutoInviteToggle    = ns.LFGAutoInviteToggle
local LFGLevelRange          = ns.LFGLevelRange
local LFGSetLevels           = ns.LFGSetLevels
local LFGFilterChanged       = ns.LFGFilterChanged
local LFGGroupsShown         = ns.LFGGroupsShown
local LFGToggleGroups        = ns.LFGToggleGroups

-- the window's frame name differs between client styles; the first one found wins
local HOSTS = { "LFGBrowseFrame", "LFGParentFrame", "LFGListFrame", "PVEFrame" }
local BOXES = {
    { role = "tank",   label = "Tank" },
    { role = "healer", label = "Heal" },
    { role = "dps",    label = "DD" },
    { role = "groups", label = "Groups" },        -- not a role: show / hide groups
    { role = "auto",   label = "Auto invite" },   -- not a role: the auto invite switch
}

local bar, host
local checks = {}
local lvlFrom, lvlTo

local function RefreshLFGChecks()
    for role, cb in pairs(checks) do
        if role == "auto" then
            cb:SetChecked(LFGAutoInviteOn())
        elseif role == "groups" then
            cb:SetChecked(LFGGroupsShown())
        else
            cb:SetChecked(LFGIsChecked(role))
        end
    end
    if lvlFrom then
        local lo, hi = LFGLevelRange()
        if not lvlFrom:HasFocus() then lvlFrom:SetText(lo and tostring(lo) or "") end
        if not lvlTo:HasFocus() then lvlTo:SetText(hi and tostring(hi) or "") end
    end
end

local function ApplyLevels()
    local oldLo, oldHi = LFGLevelRange()
    LFGSetLevels(lvlFrom:GetText(), lvlTo:GetText())
    local lo, hi = LFGLevelRange()
    if lo ~= oldLo or hi ~= oldHi then
        LFGFilterChanged()   -- prints the new filter and redraws the list
    else
        RefreshLFGChecks()
    end
end

local function LevelBox(anchor, gap)
    local eb = CreateFrame("EditBox", nil, bar, "InputBoxTemplate")
    eb:SetSize(26, 20)
    eb:SetPoint("LEFT", anchor, "RIGHT", gap, 0)
    eb:SetAutoFocus(false)
    eb:SetNumeric(true)
    eb:SetMaxLetters(2)
    eb:SetJustifyH("CENTER")
    eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEditFocusLost", ApplyLevels)
    eb:SetScript("OnTabPressed", function(self)
        if self == lvlFrom then lvlTo:SetFocus() else lvlFrom:SetFocus() end
    end)
    return eb
end

-- "Lvl [48] - [55]" to the right of the checkboxes
local function BuildLevelBoxes(after, afterLabel)
    local label = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("LEFT", afterLabel or after, "RIGHT", 14, 0)
    label:SetText("Lvl")
    lvlFrom = LevelBox(label, 10)
    local dash = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dash:SetPoint("LEFT", lvlFrom, "RIGHT", 4, 0)
    dash:SetText("-")
    lvlTo = LevelBox(dash, 9)
end

local function Build(parent)
    bar = CreateFrame("Frame", nil, parent)
    bar:SetSize(560, 28)
    bar:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)

    local title = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("LEFT", 8, 0)
    title:SetText("Roles:")

    local prev = title
    for _, b in ipairs(BOXES) do
        local cb = CreateFrame("CheckButton", nil, bar, "UICheckButtonTemplate")
        cb:SetSize(24, 24)
        cb:SetPoint("LEFT", prev, "RIGHT", prev == title and 6 or 36, 0)
        local text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        text:SetPoint("LEFT", cb, "RIGHT", 0, 1)
        text:SetText(b.label)
        cb:SetScript("OnClick", function()
            if b.role == "auto" then
                LFGAutoInviteToggle()
            elseif b.role == "groups" then
                LFGToggleGroups()
            else
                LFGToggleRole(b.role)
            end
        end)
        checks[b.role] = cb
        prev = cb
        prev.label = text
    end
    BuildLevelBoxes(prev, prev.label)
    RefreshLFGChecks()
    -- the class icon row (BossNav_LFGClassRow.lua) sits under this bar
    if ns.BuildLFGClassRow then ns.BuildLFGClassRow(bar) end
end

-- the filters go into BossNav's window; the game's window is only looked up
-- (by name) so that BossNav's window can open and close with it
local function TryAttach()
    if not bar and ns.LFGCopyFilters then Build(ns.LFGCopyFilters) end
    if host then return end
    for _, name in ipairs(HOSTS) do
        local f = _G[name]
        if type(f) == "table" and f.GetObjectType then
            host = name
            return
        end
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", TryAttach)

-- shared with the other BossNav files
ns.LFGChecksHost = function() TryAttach() return host end
ns.RefreshLFGChecks = RefreshLFGChecks
-- the checkboxes and the level boxes from left to right; empty until they are built
ns.LFGCheckControls = function()
    local list = {}
    for _, b in ipairs(BOXES) do list[#list + 1] = checks[b.role] end
    list[#list + 1] = lvlFrom
    list[#list + 1] = lvlTo
    return list
end
