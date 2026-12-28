-- Group finder role filter: keep only the players who listed one of the
-- checked roles (tank, healer, dps). A player who listed several roles stays
-- when any of them is checked; nothing checked shows everyone. A single
-- player's roles come from C_LFGList.GetSearchResultLeaderInfo (.lfgRoles);
-- a group stays only when a member already plays a checked role
-- (C_LFGList.GetSearchResultMemberCounts).
-- The level range (BossNav_LFGLevel.lua) is checked first, on the
-- player's or group leader's level.
-- Keyboard use: /bnav lfg [tank|heal|dps|off], /bnav lfg lvl 48 55,
-- /bnav lfg list, invite, whisper.
local ADDON, ns = ...
-- from the files loaded before this one
local AddCommand             = ns.AddCommand
local DB                     = ns.DB
local Plain                  = ns.PlainValue
local Print                  = ns.Print
local LFGLevelActive         = ns.LFGLevelActive
local LFGLevelOK             = ns.LFGLevelOK
local LFGSetLevels           = ns.LFGSetLevels
local LFGLevelText           = ns.LFGLevelText
local LFGGroupsShown         = ns.LFGGroupsShown
local LFGToggleGroups        = ns.LFGToggleGroups
local LFGClassActive         = ns.LFGClassActive
local LFGClassOK             = ns.LFGClassOK
local LFGClassText           = ns.LFGClassText
local LFGClassFile           = ns.LFGClassFile
local LFGToggleClass         = ns.LFGToggleClass
local LFGClearClasses        = ns.LFGClearClasses

local ROLES  = { "tank", "healer", "dps" }
local LABEL  = { tank = "Tank", healer = "Healer", dps = "DPS" }
local PLURAL = { tank = "tanks", healer = "healers", dps = "DPS" }
local WORDS  = {
    tank = "tank", tanks = "tank",
    heal = "healer", heals = "healer", healer = "healer", healers = "healer",
    dps = "dps", damage = "dps", dd = "dps",
}

BINDING_NAME_BOSSNAV_LFG_ROLE = "Group Finder Role Filter: Off / Tank / Healer / DPS"

-- the checked roles, saved: { tank = true, healer = true, ... }
local function Checked()
    local db = DB()
    if type(db.lfgRoles) ~= "table" then
        db.lfgRoles = {}
        if db.lfgRole then db.lfgRoles[db.lfgRole] = true end   -- earlier single-role setting
        db.lfgRole = nil
    end
    return db.lfgRoles
end

-- true while at least one role is checked
local function Wanted()
    return next(Checked()) ~= nil
end

-- true while any filter (roles, level range, hidden groups) is set
local function FilterActive()
    return Wanted() or LFGLevelActive() or LFGClassActive() or not LFGGroupsShown()
end

local function IsChecked(role)
    return Checked()[role] == true
end

local function LeaderInfo(resultID)
    if not (C_LFGList and C_LFGList.GetSearchResultLeaderInfo) then return nil end
    local ok, info = pcall(C_LFGList.GetSearchResultLeaderInfo, resultID)
    if ok and type(info) == "table" then return info end
end

local function MemberCount(resultID)
    if not (C_LFGList and C_LFGList.GetSearchResultInfo) then return 1 end
    local ok, info = pcall(C_LFGList.GetSearchResultInfo, resultID)
    return ok and type(info) == "table" and Plain(info.numMembers) or 1
end

-- the game's member-count key for each role
local COUNT_KEY = { tank = "TANK", healer = "HEALER", dps = "DAMAGER" }

-- for a group: true / false when a member does / does not play that role,
-- nil when the game does not say
local function GroupHas(resultID, role)
    if not (C_LFGList and C_LFGList.GetSearchResultMemberCounts) then return nil end
    local ok, counts = pcall(C_LFGList.GetSearchResultMemberCounts, resultID)
    if not (ok and type(counts) == "table") then return nil end
    local have = Plain(counts[COUNT_KEY[role]])
    if type(have) == "number" then return have > 0 end
    return nil
end

-- true when the listing should stay visible under the current filter.
-- A group stays when one of its members plays a checked role (Heal ticked ->
-- groups that already have a healer); a single player stays when they listed
-- one of the checked roles. Anything that cannot be read stays visible.
local function Matches(resultID)
    if not LFGGroupsShown() and MemberCount(resultID) > 1 then return false end
    if LFGLevelActive() or LFGClassActive() then
        local leader = LeaderInfo(resultID)
        if not LFGLevelOK(leader and leader.level) then return false end
        -- classes: single players only, a group's classes aren't listed
        if MemberCount(resultID) == 1 and not LFGClassOK(leader) then return false end
    end
    if not Wanted() then return true end
    if MemberCount(resultID) > 1 then
        local unknown = false
        for role in pairs(Checked()) do
            local has = GroupHas(resultID, role)
            if has == true then return true end
            if has == nil then unknown = true end
        end
        if not unknown then return false end
    end
    local info = LeaderInfo(resultID)
    local roles = info and info.lfgRoles
    if type(roles) ~= "table" then return true end
    for role in pairs(Checked()) do
        if Plain(roles[role]) == true then return true end
    end
    return false
end

local function RoleText(roles)
    local t = {}
    for _, r in ipairs(ROLES) do
        if type(roles) == "table" and Plain(roles[r]) == true then t[#t + 1] = LABEL[r] end
    end
    return #t > 0 and table.concat(t, "/") or "?"
end

local function FilterText()
    local t = {}
    for _, r in ipairs(ROLES) do
        if IsChecked(r) then t[#t + 1] = PLURAL[r] end
    end
    local text = #t > 0 and table.concat(t, " + ") or "everyone"
    local lvl = LFGLevelText()
    if lvl then text = text .. ", " .. lvl end
    local classes = LFGClassText()
    if classes then text = text .. ", " .. classes end
    if not LFGGroupsShown() then text = text .. ", no groups" end
    return text
end

local function SearchResults()
    if not (C_LFGList and C_LFGList.GetSearchResults) then return {} end
    local ok, _, results = pcall(C_LFGList.GetSearchResults)
    return ok and type(results) == "table" and results or {}
end

-- the last printed list, so "/bnav lfg invite 3" means line 3 of it
local shown = {}

local function CollectMatches()
    wipe(shown)
    local total = 0
    for _, id in ipairs(SearchResults()) do
        total = total + 1
        if Matches(id) then
            local info = LeaderInfo(id)
            local name = info and Plain(info.name)
            if name then
                shown[#shown + 1] = {
                    name = name, level = info and Plain(info.level),
                    roles = info and info.lfgRoles, members = MemberCount(id),
                    class = ns.LFGClassOf(info),
                    style = ns.LFGPlaystyleText(id),
                }
            end
        end
    end
    return total
end

local function ListMatches()
    local total = CollectMatches()
    if total == 0 then
        Print("No group finder results yet. Open Looking For Group and search a dungeon first.")
        return
    end
    Print(string.format("Group finder (%s): %d of %d listings.", FilterText(), #shown, total))
    for i, e in ipairs(shown) do
        Print(string.format("  %d. |cffffd100%s|r%s %s  %s%s%s", i, e.name,
            e.level and (" lvl " .. e.level) or "",
            e.class and ns.LFGClassName(e.class) or "(class ?)", RoleText(e.roles),
            e.style ~= "" and ("  " .. e.style) or "",
            (e.members or 1) > 1 and string.format("  (group of %d)", e.members) or ""))
    end
    Print("  /bnav lfg invite N  or  /bnav lfg w N message")
end

-- after any change: redraw BossNav's window and its filters, say what is shown
local function Changed()
    Print("Group finder shows: " .. FilterText() .. ".")
    if ns.RefreshLFGChecks then ns.RefreshLFGChecks() end
    if ns.RefreshLFGClassRow then ns.RefreshLFGClassRow() end
    if ns.RefreshLFGCopy then ns.RefreshLFGCopy() end
end

local function ToggleRole(role)
    local checked = Checked()
    checked[role] = (not checked[role]) or nil
    Changed()
end

-- "48 55" -> 48-55, "50" -> 50 and up, "off" -> no range
local function SetLevelCommand(arg)
    local lo, hi = arg:match("^(%d+)%D+(%d+)")
    if not lo then lo = arg:match("^(%d+)") end
    if not lo and arg ~= "off" and arg ~= "" then
        Print("Usage: /bnav lfg lvl 48 55  |  /bnav lfg lvl 50  |  /bnav lfg lvl off")
        return
    end
    LFGSetLevels(lo, hi)
    Changed()
end

-- "mage" -> tick / untick Mage; "off" -> any class
local function ClassCommand(arg)
    if arg == "off" or arg == "" then
        LFGClearClasses()
    else
        local class = LFGClassFile(arg)
        if not class then Print("Unknown class: " .. arg) return end
        LFGToggleClass(class)
    end
    Changed()
end

local function ClearRoles()
    wipe(Checked())
    Changed()
end

-- keybind: off -> only tanks -> only healers -> only DPS -> off
function BossNav_CycleLFGRole()
    local checked = Checked()
    local cur
    for _, r in ipairs(ROLES) do
        if checked[r] then cur = r break end
    end
    local nxt = not cur and ROLES[1] or nil
    for i, r in ipairs(ROLES) do
        if r == cur then nxt = ROLES[i + 1] end
    end
    wipe(checked)
    if nxt then checked[nxt] = true end
    Changed()
end

-- "3" -> name on line 3 of the last list; anything else is taken as a name
local function PickName(arg)
    local n = tonumber(arg)
    if n then
        if #shown == 0 then CollectMatches() end
        return shown[n] and shown[n].name
    end
    return arg ~= "" and arg or nil
end

local function Invite(arg)
    local name = PickName(arg)
    if not name then Print("Usage: /bnav lfg invite N (line N of /bnav lfg list) or a name.") return end
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    local ok, err = pcall(invite, name)
    if ok then ns.LFGInviteSent(name) end
    Print(ok and ("Invited " .. name .. ".") or ("Invite failed: " .. tostring(err)))
end

local function Whisper(arg)
    local who, msg = arg:match("^(%S+)%s+(.+)$")
    local name = who and PickName(who)
    if not (name and msg) then Print("Usage: /bnav lfg w N your message") return end
    SendChatMessage(msg, "WHISPER", nil, name)
end

local function LFGCommand(rest)
    local word, arg = rest:match("^(%S*)%s*(.-)$")
    word = (word or ""):lower()
    if word == "" then
        BossNav_CycleLFGRole()
    elseif WORDS[word] then
        ToggleRole(WORDS[word])
    elseif word == "off" or word == "all" or word == "none" then
        ClearRoles()
    elseif word == "list" or word == "ls" then
        ListMatches()
    elseif word == "invite" or word == "inv" then
        Invite(arg)
    elseif word == "w" or word == "whisper" then
        Whisper(arg)
    elseif word == "class" or word == "classes" then
        ClassCommand(arg:lower())
    elseif word == "groups" or word == "group" then
        LFGToggleGroups()
    elseif word == "lvl" or word == "level" then
        SetLevelCommand(arg:lower())
    elseif word == "auto" or word == "autoinvite" then
        if ns.LFGAutoInviteToggle then ns.LFGAutoInviteToggle() end
    elseif word == "copy" then
        if ns.LFGCopyToggle then ns.LFGCopyToggle() end
    elseif word == "down" or word == "up" then
        if ns.LFGCopyScroll then ns.LFGCopyScroll(word == "up" and -1 or 1) end
    else
        Print("Group finder shows: " .. FilterText() .. ". Try /bnav lfg heal, /bnav lfg list.")
    end
end

AddCommand({ "lfg", "lfr", "role" }, LFGCommand, {
    "  /bnav lfg             group finder role filter: off -> tanks -> healers -> DPS -> off (also a keybind)",
    "  /bnav lfg tank|heal|dps  tick / untick that role (same as the checkboxes); /bnav lfg off shows everyone",
    "  /bnav lfg lvl 48 55   only levels 48-55 (lvl 50 = 50 and up, lvl off = any level)",
    "  /bnav lfg groups      show / hide listings of groups (single players stay)",
    "  /bnav lfg class mage  tick / untick a class (class off = any class)",
    "  /bnav lfg list        print the matching players, numbered",
    "  /bnav lfg invite N    invite line N of that list; /bnav lfg w N text whispers them",
    "  /bnav lfg copy        show / hide BossNav's own list of the matching listings",
    "  /bnav lfg down|up     scroll that list a page (or use the mouse wheel)",
    "  /bnav lfg auto        auto invite single players with a ticked role after each search (on/off)",
})

-- after each search, say how many match, so no clicking is needed to know
local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "LFG_LIST_SEARCH_RESULTS_RECEIVED")
events:SetScript("OnEvent", function()
    if not FilterActive() then return end
    local total = CollectMatches()
    if total > 0 then
        Print(string.format("LFG: %d of %d match (/bnav lfg list).", #shown, total))
    end
end)

-- shared with the other BossNav files
ns.LFGIsChecked = IsChecked
ns.LFGMatches = Matches
ns.LFGRoleWanted = Wanted
ns.LFGFilterActive = FilterActive
ns.LFGFilterChanged = Changed
ns.LFGToggleRole = ToggleRole
ns.LFGLeaderInfo = LeaderInfo
ns.LFGMemberCount = MemberCount
ns.LFGSearchResults = SearchResults
