-- Where inside a dungeon a quest is taken or handed in, in words. A quest
-- row says it with "at" (the giver) or "tat" (the turn-in): a boss name
-- from the boss map data, or plain words. A boss name becomes "by <boss>,
-- <part of the dungeon>" from the map it is pinned on; an item quest with
-- no "at" uses the boss that drops the item ("from").
local ADDON, ns = ...
-- from the files loaded before this one
local DUNGEONS               = ns.DUNGEONS
local FloorName              = ns.FloorName

-- boss name -> { cfg, floor }, built once on first use
local bossSpot

local function BossSpot(name)
    if not bossSpot then
        bossSpot = {}
        for _, cfg in ipairs(DUNGEONS or {}) do
            for _, b in ipairs(cfg.bosses or {}) do
                if not bossSpot[b[1]] then bossSpot[b[1]] = { cfg = cfg, floor = b[4] } end
            end
        end
    end
    return bossSpot[name]
end

-- The part of the dungeon a boss is in ("Earth Song Falls"), or nil when
-- the dungeon has one map only or the boss is not pinned.
local function BossPart(name)
    local spot = name and BossSpot(name)
    if not (spot and spot.cfg.floorNames) then return nil end
    return FloorName(spot.cfg, spot.floor)
end

-- "by Celebras the Cursed, Earth Song Falls" for a pinned boss, the words
-- themselves for anything else, nil for nothing.
local function InsidePlace(at)
    if not at then return nil end
    if not BossSpot(at) then return at end
    local part = BossPart(at)
    return "by " .. at .. (part and (", " .. part) or "")
end

-- Where the giver of a quest that starts inside stands, or nil.
local function GiverInside(q)
    if q.at then return InsidePlace(q.at) end
    return BossPart(q.from)   -- the drop's boss is already named in "who"
end

-- shared with the other BossNav files
ns.QuestGiverInside = GiverInside
ns.QuestInsidePlace = InsidePlace
