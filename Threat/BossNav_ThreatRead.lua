-- Reading the mobs for the threat window (BossNav_Threat.lua): every enemy
-- nameplate that is in combat, who is on its threat list, who it attacks
-- and your own threat on it, sorted for normal or tank mode. Every unit
-- read is guarded: a secret value counts as unknown instead of breaking.
local ADDON, ns = ...
-- from the files loaded before this one
local IsSecret               = ns.IsSecret

local function Known(v)
    if IsSecret(v) then return nil end
    return v
end

-- Group units whose threat is checked: you, plus party or raid members
local function GroupUnits()
    local list = {}
    local okR, raid = pcall(IsInRaid)
    if okR and raid == true then
        for i = 1, 40 do list[#list + 1] = "raid" .. i end
    else
        list[1] = "player"
        for i = 1, 4 do list[#list + 1] = "party" .. i end
    end
    return list
end

-- Who is on the mob's threat list, who it is attacking, and your own threat
local function ReadThreat(mob, members)
    local t = { onList = false, unknown = false }
    for _, m in ipairs(members) do
        local okE, exists = pcall(UnitExists, m)
        if okE and Known(exists) then
            local ok, tanking, status, scaled = pcall(UnitDetailedThreatSituation, m, mob)
            if not ok or IsSecret(tanking) or IsSecret(status) then
                t.unknown = true
            elseif status ~= nil then
                t.onList = true
                if tanking then t.holder = m end
                local okMe, isMe = pcall(UnitIsUnit, m, "player")
                if okMe and Known(isMe) then
                    t.myStatus = status
                    t.myPct = Known(scaled)
                elseif okMe and Known(isMe) == false then
                    -- the group member closest to pulling it (for tank mode)
                    local pct = Known(scaled)
                    if pct and not tanking and pct > (t.nextPct or -1) then
                        t.nextPct, t.nextUnit = pct, m
                    end
                end
            end
        end
    end
    -- the short threat call: sometimes readable when the detailed one is hidden
    if t.myStatus == nil then
        local ok, status = pcall(UnitThreatSituation, "player", mob)
        if ok and type(Known(status)) == "number" then
            t.myStatus = status
            t.onList = true
        end
    end
    -- last resort: whoever the mob has targeted (its target is who it hits)
    if not t.holder then
        for _, m in ipairs(members) do
            local okE, exists = pcall(UnitExists, m)
            if okE and Known(exists) then
                local ok, same = pcall(UnitIsUnit, mob .. "target", m)
                if ok and Known(same) == true then
                    t.holder = m
                    t.onList = true
                    local okMe, isMe = pcall(UnitIsUnit, m, "player")
                    if okMe and Known(isMe) and t.myStatus == nil then t.myStatus = 3 end
                    break
                end
            end
        end
    end
    return t
end

local function InCombatMob(unit)
    local ok, can = pcall(UnitCanAttack, "player", unit)
    if ok and Known(can) == false then return false end
    local okD, dead = pcall(UnitIsDead, unit)
    if okD and Known(dead) == true then return false end
    local okC, combat = pcall(UnitAffectingCombat, unit)
    if okC and not IsSecret(combat) then return combat == true, true end
    return nil  -- the client hides it
end

-- attacking you first, then whoever you are closest to pulling
local function NormalOrder(a, b)
    local sa, sb = a.myStatus or -1, b.myStatus or -1
    if (sa >= 2) ~= (sb >= 2) then return sa >= 2 end
    return (a.myPct or -1) > (b.myPct or -1)
end

-- Tank: 0 loose and you are low, 1 loose but you are about to take it,
-- 2 yours but someone is close, 3 yours and safe, 4 nothing known
local function TankRank(t)
    if t.myStatus then return t.myStatus end
    if t.holder or t.onList then return 0 end
    return 4
end

local function TankOrder(a, b)
    local ra, rb = TankRank(a), TankRank(b)
    if ra ~= rb then return ra < rb end
    if ra <= 1 then return (a.myPct or 0) < (b.myPct or 0) end   -- least threat first
    return (a.nextPct or -1) > (b.nextPct or -1)                -- closest pull first
end

local function CollectMobs(tank)
    local members = GroupUnits()
    local mobs = {}
    for i = 1, 40 do
        local unit = "nameplate" .. i
        local ok, exists = pcall(UnitExists, unit)
        if ok and (IsSecret(exists) or exists) then
            local combat = InCombatMob(unit)
            if combat ~= false then
                local t = ReadThreat(unit, members)
                -- unknown combat state: keep it only when someone is (or may be) on its list
                if combat == true or t.onList or t.unknown then
                    t.unit = unit
                    mobs[#mobs + 1] = t
                end
            end
        end
    end
    table.sort(mobs, tank and TankOrder or NormalOrder)
    return mobs
end

-- shared with the other BossNav files
ns.CollectThreatMobs = CollectMobs
ns.ThreatGroupUnits = GroupUnits
