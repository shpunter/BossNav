-- BossNav's own Looking For Group window: the filters on top (roles, groups,
-- auto invite, level range, classes, your own group; built by
-- BossNav_LFGChecks.lua, BossNav_LFGClassRow.lua and BossNav_LFGMyGroup.lua) and under them only the listings that pass,
-- one under the other with no empty gaps. Each line has the role icons:
-- the roles a single player listed, or the roles already in a group.
-- Single players also get an Invite button (BossNav_LFGInviteButton.lua).
-- It opens next to the game's window when that window opens, and closes
-- with it.
--
-- The game's window is only read here, never changed: its results come from
-- C_LFGList (the same calls /bnav lfg list uses) and its OnShow / OnHide are
-- only hooked. This window then redraws by itself after every search.
-- Keyboard use: /bnav lfg copy shows or hides it; /bnav lfg down / up
-- scrolls the list a page (the mouse wheel scrolls it too).
local ADDON, ns = ...
-- from the files loaded before this one
local ColorName              = ns.ColorName
local Plain                  = ns.PlainValue
local LFGClassName           = ns.LFGClassName
local LFGClassOf             = ns.LFGClassOf
local LFGFilterActive        = ns.LFGFilterActive
local LFGLeaderInfo          = ns.LFGLeaderInfo
local LFGMatches             = ns.LFGMatches
local LFGMemberCount         = ns.LFGMemberCount
local LFGSearchResults       = ns.LFGSearchResults
local InviteButtonNew        = ns.LFGInviteButtonNew
local InviteButtonSet        = ns.LFGInviteButtonSet
local LFGPlaystyleText       = ns.LFGPlaystyleText

local WIDTH = 690
local ROW_H = 20
local BTN_W = 64              -- the Invite button at the end of each line
local MAX_ROWS = 20
local BAR_GAP = 10            -- room for the scrollbar right of the Invite buttons
local PAD = 18                -- inside the border
local FILTER_TOP = 30         -- below the title header
local FILTER_H = 94           -- the role bar, the class row and your group
local TOP = FILTER_TOP + FILTER_H + 8
local GROUP_SIZE = 5

-- the game's small role circles, in one texture
local ROLE_FILE = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES"
local ROLE_COORDS = {
    tank   = { 0, 19, 22, 41 },
    healer = { 20, 39, 1, 20 },
    dps    = { 20, 39, 22, 41 },
}
local ROLES = { "tank", "healer", "dps" }
local COUNT_KEY = { tank = "TANK", healer = "HEALER", dps = "DAMAGER" }

local function RoleIcon(role)
    local c = ROLE_COORDS[role]
    return string.format("|T%s:16:16:0:0:64:64:%d:%d:%d:%d|t", ROLE_FILE, c[1], c[2], c[3], c[4])
end

-- a single player: one icon per listed role
local function PlayerRoles(roles)
    local t = {}
    for _, r in ipairs(ROLES) do
        if type(roles) == "table" and Plain(roles[r]) == true then t[#t + 1] = RoleIcon(r) end
    end
    return #t > 0 and table.concat(t, " ") or "?"
end

-- a group: one icon per member, by role, then how full it is
local function GroupRoles(resultID, members)
    local t = {}
    if C_LFGList and C_LFGList.GetSearchResultMemberCounts then
        local ok, counts = pcall(C_LFGList.GetSearchResultMemberCounts, resultID)
        if ok and type(counts) == "table" then
            for _, r in ipairs(ROLES) do
                local n = Plain(counts[COUNT_KEY[r]])
                for _ = 1, (type(n) == "number" and n or 0) do t[#t + 1] = RoleIcon(r) end
            end
        end
    end
    return table.concat(t, " ") .. string.format("  |cffaaaaaa%d/%d|r", members, GROUP_SIZE)
end

--------------------------------------------------------------------------
-- Frame, in the game's dialog style
--------------------------------------------------------------------------
local win = CreateFrame("Frame", "BossNavLFGCopy", UIParent,
    BackdropTemplateMixin and "BackdropTemplate" or nil)
win:SetSize(WIDTH, TOP + PAD)
win:SetFrameStrata("HIGH")
win:SetClampedToScreen(true)
-- whole window on top when opened or clicked, never mixed with the map window
win:SetToplevel(true)
win:HookScript("OnShow", function(self) self:Raise() end)
win:EnableMouse(true)
win:Hide()
if win.SetBackdrop then
    win:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 },
    })
else
    local bg = win:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.85)
end

-- the gold title plate on the top edge
local header = win:CreateTexture(nil, "ARTWORK")
header:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Header")
header:SetSize(300, 64)
header:SetPoint("TOP", win, "TOP", 0, 12)

local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOP", header, "TOP", 0, -14)
title:SetText("Group finder (BossNav)")

local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", win, "TOPRIGHT", -4, -4)

local count = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
count:SetPoint("TOPRIGHT", win, "TOPRIGHT", -PAD, -TOP + 14)

-- BossNav_LFGChecks.lua builds the filters in here
local filters = CreateFrame("Frame", nil, win)
filters:SetPoint("TOPLEFT", win, "TOPLEFT", PAD - 6, -FILTER_TOP)
filters:SetSize(WIDTH - 2 * PAD, FILTER_H)

local line = win:CreateTexture(nil, "ARTWORK")
line:SetColorTexture(1, 0.82, 0, 0.35)
line:SetHeight(1)
line:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -TOP + 4)
line:SetPoint("TOPRIGHT", win, "TOPRIGHT", -PAD, -TOP + 4)

local empty = win:CreateFontString(nil, "OVERLAY", "GameFontDisable")
empty:SetJustifyH("LEFT")

-- Scrolling: first is the list position of the top line
local first = 1
local listings = {}             -- what the last redraw listed, also the lines out of view
local listAnchor = CreateFrame("Frame", nil, win)
listAnchor:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -TOP - 4)
listAnchor:SetPoint("TOPRIGHT", win, "TOPRIGHT", -PAD + 2, -TOP - 4)
listAnchor:SetHeight(1)
local scrollbar = ns.NewScrollbar(win, listAnchor, MAX_ROWS, ROW_H)

-- one line per listing: number + name, level, class, playstyle, role icons, Invite
local rows = {}
local function GetRow(i)
    if rows[i] then return rows[i] end
    local y = -TOP - 4 - (i - 1) * ROW_H
    local r = {}
    local function Cell(x, w, justify)
        local fs = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        fs:SetPoint("TOPLEFT", win, "TOPLEFT", PAD + x, y)
        fs:SetWidth(w)
        fs:SetJustifyH(justify)
        fs:SetWordWrap(false)
        return fs
    end
    r.name  = Cell(0, 230, "LEFT")
    r.level = Cell(235, 30, "RIGHT")
    r.class = Cell(280, 90, "LEFT")
    r.style = Cell(375, 90, "LEFT")
    r.roles = Cell(465, WIDTH - 2 * PAD - 465 - BTN_W - BAR_GAP - 4, "LEFT")
    r.invite = InviteButtonNew(win)
    r.invite:SetPoint("TOPRIGHT", win, "TOPRIGHT", -PAD - BAR_GAP, y + 3)
    -- the whole line; invisible, only there to put a selection frame around
    r.line = CreateFrame("Frame", nil, win)
    r.line:SetPoint("TOPLEFT", win, "TOPLEFT", PAD - 4, y + 4)
    r.line:SetPoint("BOTTOMRIGHT", win, "TOPRIGHT", -PAD - BAR_GAP + 2, y + 4 - ROW_H)
    rows[i] = r
    return r
end

local function ShowRow(r, shown)
    r.name:SetShown(shown) r.level:SetShown(shown) r.class:SetShown(shown) r.style:SetShown(shown) r.roles:SetShown(shown)
    r.line:SetShown(shown)
    if not shown then InviteButtonSet(r.invite, nil) end
end

-- the listings that pass the filter, grouped by class, each class by level
local function Collect()
    local list, total = {}, 0
    for _, id in ipairs(LFGSearchResults()) do
        total = total + 1
        if not LFGFilterActive() or LFGMatches(id) then
            local info = LFGLeaderInfo(id)
            local name = info and Plain(info.name)
            if name then
                list[#list + 1] = {
                    id = id, name = name, level = Plain(info.level), roles = info.lfgRoles,
                    members = LFGMemberCount(id), class = LFGClassOf(info),
                }
            end
        end
    end
    -- same class together (A to Z), inside each class highest level first;
    -- otherwise the game's order; unknown class or level last
    for i, e in ipairs(list) do
        e.order = i
        e.className = e.class and LFGClassName(e.class) or "~"
    end
    table.sort(list, function(a, b)
        if a.className ~= b.className then return a.className < b.className end
        local la = type(a.level) == "number" and a.level or -1
        local lb = type(b.level) == "number" and b.level or -1
        if la ~= lb then return la > lb end
        return a.order < b.order
    end)
    return list, total
end

local function Refresh()
    if not win:IsShown() then return end
    local list, total = Collect()
    listings = list
    count:SetText(total > 0 and string.format("%d of %d", #list, total) or "")
    first = math.max(1, math.min(first, #list - MAX_ROWS + 1))
    local n = math.min(#list, MAX_ROWS)
    for i = 1, n do
        local idx = first + i - 1
        local e, r = list[idx], GetRow(i)
        r.name:SetText(idx .. ". " .. ColorName(e.name, e.class, 14))
        r.level:SetText(e.level or "?")
        r.class:SetText(e.class and LFGClassName(e.class) or "?")
        r.style:SetText(LFGPlaystyleText(e.id))
        local isGroup = (e.members or 1) > 1
        r.roles:SetText(isGroup and GroupRoles(e.id, e.members) or PlayerRoles(e.roles))
        ShowRow(r, true)
        InviteButtonSet(r.invite, not isGroup and e.name or nil)
    end
    for i = n + 1, #rows do ShowRow(rows[i], false) end
    scrollbar:Draw(first, #list)

    empty:ClearAllPoints()
    empty:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -TOP - 4 - n * ROW_H)
    if total == 0 then
        empty:SetText("No results yet. Search a dungeon first.")
    elseif #list == 0 then
        empty:SetText("Nobody matches the filter.")
    else
        empty:SetText("")
    end
    local lines = n + ((empty:GetText() or "") ~= "" and 1 or 0)
    win:SetHeight(TOP + 4 + math.max(lines, 1) * ROW_H + PAD)
end
win:SetScript("OnShow", function() first = 1 Refresh() end)

-- step lines down (positive) or up (negative); Refresh keeps it in range
local function ScrollBy(step)
    first = first + step
    Refresh()
end
win:EnableMouseWheel(true)
win:SetScript("OnMouseWheel", function(_, delta) ScrollBy(-delta * 3) end)

--------------------------------------------------------------------------
-- Opening and closing together with the game's window
--------------------------------------------------------------------------
local hostFrame

local function Place()
    win:ClearAllPoints()
    if hostFrame then
        -- right of the game's window, past its side tabs
        win:SetPoint("TOPLEFT", hostFrame, "TOPRIGHT", 100, 0)
    else
        win:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
    end
end

local function TryHookHost()
    if hostFrame then return end
    local name = ns.LFGChecksHost and ns.LFGChecksHost()
    local f = name and _G[name]
    if type(f) ~= "table" or not f.HookScript then return end
    hostFrame = f
    f:HookScript("OnShow", function() Place() win:Show() end)
    f:HookScript("OnHide", function() win:Hide() end)
    -- IsVisible, not IsShown: an inner panel stays "shown" while the game's
    -- window around it is closed, which opened this window on every reload
    if f:IsVisible() then Place() win:Show() end
end

local function Toggle()
    TryHookHost()
    if win:IsShown() then win:Hide() else Place() win:Show() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
pcall(events.RegisterEvent, events, "LFG_LIST_SEARCH_RESULTS_RECEIVED")
pcall(events.RegisterEvent, events, "LFG_LIST_SEARCH_RESULT_UPDATED")
pcall(events.RegisterEvent, events, "GROUP_ROSTER_UPDATE")   -- Invite -> In party
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" or event == "ADDON_LOADED" then
        TryHookHost()
    else
        Refresh()
    end
end)

-- shared with the other BossNav files
ns.LFGCopyFilters = filters
ns.RefreshLFGCopy = Refresh
ns.LFGCopyToggle = Toggle
ns.LFGCopyScroll = function(dir) ScrollBy(dir * (MAX_ROWS - 1)) end
ns.LFGRoleIcon = RoleIcon
ns.LFGCopyWindow = win
ns.LFGCopyListings = function() return listings end
-- the line and the Invite button of a listing, or nil while it is scrolled out of view
ns.LFGCopyLine = function(index)
    local r = rows[index - first + 1]
    if r and r.line:IsShown() then return r.line, r.invite end
end
-- scrolls just far enough to show a listing
ns.LFGCopyScrollTo = function(index)
    if index < first then
        ScrollBy(index - first)
    elseif index > first + MAX_ROWS - 1 then
        ScrollBy(index - first - MAX_ROWS + 1)
    end
end
