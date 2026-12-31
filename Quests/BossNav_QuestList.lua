-- Which quests the Quests tab lists for a dungeon (your faction and class,
-- chain steps above the quest they lead to), whether you can take one now,
-- and where each one is taken and handed in, in words and as a map spot.
-- The quest data lives in BossNav_QuestData.lua.
local ADDON, ns = ...
-- from the files loaded before this one
local DungeonQuests          = ns.DungeonQuests
local PlayerFaction          = ns.PlayerFaction
local PlayerLevel            = ns.PlayerLevel
local QuestStatus            = ns.QuestStatus
local SelectedDungeon        = ns.SelectedDungeon
local sidebar                = ns.sidebar
local state                  = ns.state
local TravelMode             = ns.TravelMode

local function Done(id) return QuestStatus({ id = id }) == "done" end

-- True when an earlier quest still stands in the way of taking this one:
-- one of "after" not handed in, or none of "afterAny" handed in. A quest
-- with only a "pre" in words counts as locked (the game can't be asked).
local function Locked(q, status)
    if status ~= nil then return false end
    if not (q.after or q.afterAny) then return q.pre ~= nil end
    for _, id in ipairs(q.after or {}) do
        if not Done(id) then return true end
    end
    if q.afterAny then
        for _, id in ipairs(q.afterAny) do
            if Done(id) then return false end
        end
        return true
    end
    return false
end

-- The quest's chain steps for your faction (Alliance when the client will
-- not say), or nil.
local function ChainFor(q)
    if q.chain then return q.chain end
    if not q.chainA then return nil end
    local f = PlayerFaction()
    return (f and f:sub(1, 1) == "H") and q.chainH or q.chainA
end

--------------------------------------------------------------------------
-- Which quests to show
--------------------------------------------------------------------------
-- The dungeon the tab is about: the one you are in (or previewing), else
-- the one picked in the travel list.
local function QuestDungeon()
    if not TravelMode() then return state.cfg end
    local e = SelectedDungeon()
    return e and e.cfg or nil
end

-- Your class as a lowercase English word ("rogue"), or nil when the client
-- will not say.
local function PlayerClass()
    local ok, _, classFile = pcall(UnitClass, "player")
    if not ok or type(classFile) ~= "string" or (ns.IsSecret and ns.IsSecret(classFile)) then return nil end
    return classFile:lower()
end

-- True when a class-only quest is not for your class.
local function OtherClass(q, myClass)
    if not (q.classes and myClass) then return false end
    for name in q.classes:gmatch("[^/]+") do
        if name:lower() == myClass then return false end
    end
    return true
end

-- The dungeon's quests your faction and class can take (all of them with
-- /bnav quest all; a filter is skipped when the client will not say your
-- faction or class). A chain quest not taken yet has its earlier steps
-- listed right above it; a step two chains share, or one that is a quest
-- of the dungeon itself, is listed once only. A chain's quests always stay
-- together in chain order, whichever of them you have taken or done.
local function VisibleQuests()
    local cfg = QuestDungeon()
    local faction = PlayerFaction()
    local myClass = PlayerClass()
    local shown = {}
    for _, q in ipairs(DungeonQuests(cfg)) do
        local factionOk = not faction or q.faction == "B" or q.faction:sub(1, 1) == faction:sub(1, 1)
        if state.questAll or (factionOk and not OtherClass(q, myClass)) then
            shown[#shown + 1] = q
        end
    end
    -- a step that is one of the dungeon's own quests is listed as that
    -- quest's row, moved up to where the chain needs it
    local own = {}
    for _, q in ipairs(shown) do own[q.id] = q end
    local list, listed = {}, {}
    local function Add(q)
        if listed[q.id] then return end
        listed[q.id] = true
        local chain = ChainFor(q)
        if chain then
            local open = QuestStatus(q) == nil
            for _, step in ipairs(chain) do
                if own[step.id] then
                    Add(own[step.id])
                elseif open and not listed[step.id] then
                    listed[step.id] = true
                    list[#list + 1] = step
                end
            end
        end
        list[#list + 1] = q
    end
    -- the shown quests each quest is an earlier step of
    local leadsTo = {}
    for _, q in ipairs(shown) do
        for _, step in ipairs(ChainFor(q) or {}) do
            if own[step.id] then
                leadsTo[step.id] = leadsTo[step.id] or {}
                table.insert(leadsTo[step.id], q)
            end
        end
    end
    -- a later quest of the chain first: it lists its earlier steps above
    -- itself, so the whole chain lands where its first listed quest stands
    for _, q in ipairs(shown) do
        for _, later in ipairs(leadsTo[q.id] or {}) do Add(later) end
        Add(q)
    end
    return list, cfg
end

-- True when you can pick the quest up right now: your faction, your class,
-- your level reached, not done and not in your log. Ignores /bnav quest all.
-- A check the client will not answer (faction, class, level) is skipped.
local function CanTakeQuest(q)
    local faction = PlayerFaction()
    if faction and q.faction ~= "B" and q.faction:sub(1, 1) ~= faction:sub(1, 1) then return false end
    if OtherClass(q, PlayerClass()) then return false end
    local myLevel = PlayerLevel()
    if myLevel and q.level and q.level > myLevel then return false end
    local status = QuestStatus(q)
    return status == nil and not Locked(q, status)
end

-- Where a quest starts, in words.
local function StartText(q)
    local who = q.giver or "unknown"
    if q.start == "item" then
        who = "item " .. who .. (q.from and (", dropped by " .. q.from) or "")
    elseif q.start == "object" then
        who = who .. " (object)"
    end
    if q.inside then
        local place = ns.QuestGiverInside(q)
        return who, "inside the dungeon" .. (place and (", " .. place) or "")
    end
    if q.zone and q.x then
        return who, string.format("%s  %.1f, %.1f%s", q.zone, q.x, q.y, q.approx and " (about)" or "")
    end
    return who, q.zone or "place unknown"
end

-- Short "where to take it" for a sidebar row: the zone, or "inside".
local function PlaceTag(q)
    if q.inside then return "inside" end
    return q.zone or "place unknown"
end

-- Who takes the quest back and where: the turn-in NPC the data names, else
-- the giver (a quest row without "turnin" goes back to whoever gave it).
-- nil when that is not known: a quest started from an item or an object
-- with no turn-in NPC in the data.
local function HandInOf(q)
    if q.turnin then
        return { who = q.turnin, zone = q.tzone, x = q.tx, y = q.ty, inside = q.tinside, at = q.tat }
    end
    if q.start == "item" or q.start == "object" then return nil end
    return { who = q.giver, zone = q.zone, x = q.x, y = q.y, inside = q.inside, at = q.at, same = true }
end

local function TurninText(q)
    local h = HandInOf(q)
    if not (h and h.who) then return "not known" end
    if h.same and not q.inside then return h.who .. "  |cff3d2b12(the giver, same place)|r" end
    if h.inside then
        local place = ns.QuestInsidePlace(h.at)
        return h.who .. "  |cff033a03inside the dungeon" .. (place and (", " .. place) or "") .. "|r"
    end
    if h.zone and h.x then return string.format("%s  |cff033a03%s  %.1f, %.1f|r", h.who, h.zone, h.x, h.y) end
    return h.who .. (h.zone and (", " .. h.zone) or "")
end

-- In your log with every objective done.
local function IsReady(q)
    return QuestStatus(q) == "active" and ns.QuestLogComplete ~= nil and ns.QuestLogComplete(q) == true
end

-- Which end of the selected quest the arrow leads to: "take" (the giver) or
-- "handin". Picked by itself (in your log: hand in; else: take) until the
-- Switch Quest Navigation key or /bnav quest handin|take overrides it; picking
-- another quest goes back to picking by itself.
local function QuestEnd(q)
    if state.questEnd then return state.questEnd end
    return QuestStatus(q) == "active" and "handin" or "take"
end

-- Where the arrow and the map button lead for a quest: the giver, or the
-- one who takes it back (see QuestEnd; which forces one end). Shaped like a
-- quest row so the same code uses it; a hand-in spot has handIn = true, and
-- no zone when the hand-in place is not known.
local function NavSpot(q, which)
    if (which or QuestEnd(q)) ~= "handin" then return q end
    local h = HandInOf(q) or {}
    return {
        id = tostring(q.id) .. ":turnin", name = q.name, level = q.level,
        giver = h.who or q.giver, zone = h.zone, x = h.x, y = h.y, inside = h.inside,
        handIn = true,
    }
end

-- shared with the other BossNav files
ns.CanTakeQuest = CanTakeQuest
ns.QuestChainFor = ChainFor
ns.QuestDungeon = QuestDungeon
ns.QuestEnd = QuestEnd
ns.QuestIsReady = IsReady
ns.QuestLocked = Locked
ns.QuestNavSpot = NavSpot
ns.QuestPlaceTag = PlaceTag
ns.QuestPlayerClass = PlayerClass
ns.QuestStartText = StartText
ns.QuestTurninText = TurninText
ns.VisibleQuests = VisibleQuests
