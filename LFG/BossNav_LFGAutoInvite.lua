-- Auto invite: after each group finder search, invite every single player
-- (not a group) who listed one of the roles ticked in the Roles bar and,
-- when a level range / classes are set, whose level and class are readable
-- and match.
-- Players whose roles can't be read are skipped until their info arrives
-- (it often comes a moment after the search, so result updates rerun it).
-- A player who declines (or doesn't answer within PENDING_SECONDS) isn't
-- invited again for DECLINE_COOLDOWN seconds; it stops when the party is
-- full or you aren't the leader.
-- At most 1 tank, 1 healer and 3 DPS: a role counts as taken while its
-- invite is pending (PENDING_SECONDS, or until they decline) or while that
-- player is in your party, so a decline / leave frees the role again.
-- Keyboard use: /bnav lfg auto (on/off). Off by default.
local ADDON, ns = ...
-- from the files loaded before this one
local DB                     = ns.DB
local IsSecret               = ns.IsSecret
local Print                  = ns.Print
local LFGIsChecked           = ns.LFGIsChecked
local LFGRoleWanted          = ns.LFGRoleWanted
local LFGLeaderInfo          = ns.LFGLeaderInfo
local LFGMemberCount         = ns.LFGMemberCount
local LFGSearchResults       = ns.LFGSearchResults
local LFGLevelOK             = ns.LFGLevelOK
local LFGMatches             = ns.LFGMatches
local LFGClassOK             = ns.LFGClassOK

local PARTY_SIZE = 5
local PENDING_SECONDS = 90
local DECLINE_COOLDOWN = 180   -- 3 min without a new invite after a decline
local CAP = { tank = 1, healer = 1, dps = 3 }
local invited = {}   -- name -> { role = , time = sent, declinedAt = }

local function IsOn()
    return DB().lfgAutoInvite == true
end

local function Plain(v)
    if IsSecret(v) then return nil end
    return v
end

-- "Name" without the realm, for comparing listing names with party names
local function Short(name)
    return (name:match("^([^%-]+)")) or name
end

-- short names of everyone in your party right now
local function PartyNames()
    local names = {}
    for i = 1, PARTY_SIZE - 1 do
        local ok, name = pcall(UnitName, "party" .. i)
        name = ok and Plain(name)
        if type(name) == "string" then names[Short(name)] = true end
    end
    return names
end

local function MemberCountNow()
    local ok, n = pcall(GetNumGroupMembers)
    n = (ok and type(n) == "number" and not IsSecret(n)) and n or 0
    return math.max(n, 1)
end

-- invites still waiting for an answer, and the ones holding each role
local function Taken()
    local party, now = PartyNames(), GetTime()
    local pending, roles = 0, { tank = 0, healer = 0, dps = 0 }
    for name, e in pairs(invited) do
        local inParty = party[Short(name)]
        local waiting = not inParty and not e.declinedAt and now - e.time < PENDING_SECONDS
        if waiting then pending = pending + 1 end
        if inParty or waiting then roles[e.role] = roles[e.role] + 1 end
    end
    return pending, roles, party
end

-- true while this name must not get a new invite: in the party, still
-- pending, or declined / unanswered less than DECLINE_COOLDOWN ago
local function Blocked(name, party)
    local e = invited[name]
    if not e then return false end
    if party[Short(name)] then return true end
    local declinedAt = e.declinedAt or (e.time + PENDING_SECONDS)
    return GetTime() < declinedAt + DECLINE_COOLDOWN
end

local function MayInvite()
    local ok, inGroup = pcall(IsInGroup)
    if not (ok and inGroup) then return true end
    local okL, leader = pcall(UnitIsGroupLeader, "player")
    return okL and leader == true
end

-- the ticked, still-open role this player listed (unknown roles = none)
local function RoleFor(info, taken)
    local roles = info and info.lfgRoles
    if type(roles) ~= "table" then return nil end
    for _, role in ipairs({ "tank", "healer", "dps" }) do
        if Plain(roles[role]) == true and LFGIsChecked(role) and taken[role] < CAP[role] then
            return role
        end
    end
end

local function Invite(name)
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    local ok, err = pcall(invite, name)
    if ok then
        Print("Auto invited " .. name .. ".")
    else
        Print("Auto invite failed for " .. name .. ": " .. tostring(err))
    end
    return ok
end

local function RunAutoInvite()
    if not (IsOn() and LFGRoleWanted() and MayInvite()) then return end
    local pending, taken, party = Taken()
    local slots = PARTY_SIZE - MemberCountNow() - pending
    for _, id in ipairs(LFGSearchResults()) do
        if slots <= 0 then return end
        if LFGMemberCount(id) == 1 then
            local info = LFGLeaderInfo(id)
            local name = info and Plain(info.name)
            local role = RoleFor(info, taken)
            if role and type(name) == "string" and not Blocked(name, party)
                and LFGLevelOK(info.level, true) and LFGClassOK(info, true)
                and LFGMatches(id) then
                if Invite(name) then
                    invited[name] = { role = role, time = GetTime() }
                    slots = slots - 1
                    taken[role] = taken[role] + 1
                else
                    invited[name] = { role = role, time = GetTime(), declinedAt = GetTime() }
                end
            end
        end
    end
end

-- many updates come in a burst after a search: run once when they settle
local queued = false
local function QueueRun()
    if queued then return end
    queued = true
    C_Timer.After(0.5, function()
        queued = false
        RunAutoInvite()
    end)
end

-- "Name declines your group invitation." / "Name is already in a group."
local function Pattern(fmt)
    if type(fmt) ~= "string" then return nil end
    return "^" .. fmt:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%s", "(.+)") .. "$"
end
local FREE_MESSAGES = { Pattern(ERR_DECLINE_GROUP_S), Pattern(ERR_ALREADY_IN_GROUP_S) }

local function OnSystemMessage(msg)
    msg = Plain(msg)
    if type(msg) ~= "string" then return end
    for _, pat in ipairs(FREE_MESSAGES) do
        local who = msg:match(pat)
        if who then
            for name, e in pairs(invited) do
                if Short(name) == Short(who) and not e.declinedAt then e.declinedAt = GetTime() end
            end
            QueueRun()
            return
        end
    end
end

local function Toggle()
    DB().lfgAutoInvite = not IsOn() or nil
    Print("Group finder auto invite: " .. (IsOn() and "ON (ticked roles only)" or "off") .. ".")
    if IsOn() then
        if not LFGRoleWanted() then Print("Tick Tank / Heal / DD first, nobody is invited with no role ticked.") end
        RunAutoInvite()
    end
    if ns.RefreshLFGChecks then ns.RefreshLFGChecks() end
end

local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "LFG_LIST_SEARCH_RESULTS_RECEIVED")
pcall(events.RegisterEvent, events, "LFG_LIST_SEARCH_RESULT_UPDATED")
pcall(events.RegisterEvent, events, "GROUP_ROSTER_UPDATE")
pcall(events.RegisterEvent, events, "CHAT_MSG_SYSTEM")
events:SetScript("OnEvent", function(_, event, msg)
    if not IsOn() then return end
    if event == "CHAT_MSG_SYSTEM" then
        OnSystemMessage(msg)
    elseif event == "LFG_LIST_SEARCH_RESULTS_RECEIVED" then
        RunAutoInvite()
        QueueRun()   -- again once late leader info has arrived
    else
        QueueRun()
    end
end)

-- shared with the other BossNav files
ns.LFGAutoInviteOn = IsOn
ns.LFGAutoInviteToggle = Toggle
