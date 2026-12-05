-- Auto invite: after each group finder search, invite every single player
-- (not a group) who listed one of the roles ticked in the Roles bar and,
-- when a level range / classes are set, whose level and class are readable
-- and match.
-- Players whose roles can't be read are skipped. Each name is invited once
-- per session; it stops when the party is full or you aren't the leader.
-- At most 1 tank, 1 healer and 3 DPS are invited; turning auto invite off
-- and on again starts that count over (e.g. after someone declined).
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
local invited = {}   -- name -> true, this session
local CAP = { tank = 1, healer = 1, dps = 3 }
local sent = { tank = 0, healer = 0, dps = 0 }   -- invites sent per role

local function IsOn()
    return DB().lfgAutoInvite == true
end

local function FreeSlots()
    local ok, n = pcall(GetNumGroupMembers)
    n = (ok and type(n) == "number" and not IsSecret(n)) and n or 0
    return PARTY_SIZE - math.max(n, 1)
end

local function MayInvite()
    local ok, inGroup = pcall(IsInGroup)
    if not (ok and inGroup) then return true end
    local okL, leader = pcall(UnitIsGroupLeader, "player")
    return okL and leader == true
end

-- the ticked, still-open role this player listed (unknown roles = none)
local function RoleFor(info)
    local roles = info and info.lfgRoles
    if type(roles) ~= "table" then return nil end
    for _, role in ipairs({ "tank", "healer", "dps" }) do
        local v = roles[role]
        if not IsSecret(v) and v == true and LFGIsChecked(role) and sent[role] < CAP[role] then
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
    local slots = FreeSlots()
    for _, id in ipairs(LFGSearchResults()) do
        if slots <= 0 then return end
        if LFGMemberCount(id) == 1 then
            local info = LFGLeaderInfo(id)
            local name = info and info.name
            local role = RoleFor(info)
            if role and name and not IsSecret(name) and not invited[name]
                and LFGLevelOK(info.level, true) and LFGClassOK(info, true)
                and LFGMatches(id) then
                invited[name] = true
                if Invite(name) then
                    slots = slots - 1
                    sent[role] = sent[role] + 1
                end
            end
        end
    end
end

local function Toggle()
    DB().lfgAutoInvite = not IsOn() or nil
    for role in pairs(sent) do sent[role] = 0 end
    Print("Group finder auto invite: " .. (IsOn() and "ON (ticked roles only)" or "off") .. ".")
    if IsOn() then
        if not LFGRoleWanted() then Print("Tick Tank / Heal / DD first, nobody is invited with no role ticked.") end
        RunAutoInvite()
    end
    if ns.RefreshLFGChecks then ns.RefreshLFGChecks() end
end

local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "LFG_LIST_SEARCH_RESULTS_RECEIVED")
events:SetScript("OnEvent", RunAutoInvite)

-- shared with the other BossNav files
ns.LFGAutoInviteOn = IsOn
ns.LFGAutoInviteToggle = Toggle
