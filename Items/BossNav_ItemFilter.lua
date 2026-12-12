-- Which items the Items view lists. Filters today:
--   dungeon  the dungeon you are in, else the one picked in the Dungeons column
--            (no pick: every dungeon)
--   boss     the boss you last picked in the Bosses column (a click, the
--            Select Next / Previous Boss keys or /bnav boss). Picking another
--            dungeon drops it; /bnav items all drops it by hand. The Trash
--            row under the bosses (or /bnav items trash) picks every
--            non-boss source instead: trash, rares, mini-bosses.
--   classes  the class boxes under the map: an item stays when at least one
--            ticked class can use it (BossNav_ItemClasses.lua).
--   slot, weapon type, hand: the other boxes under the map
--            (BossNav_ItemSlots.lua).
--   stats    the Stats boxes: gear with at least one ticked stat
--            (BossNav_ItemStats.lua).
-- More filters go here later: each is one more test in Passes().
local ADDON, ns = ...
-- from the files loaded before this one
local DUNGEONS               = ns.DUNGEONS
local ClassFilterKey         = ns.ClassFilterKey
local ITEM_SOURCES           = ns.ITEM_SOURCES
local ItemForTickedClasses   = ns.ItemForTickedClasses
local ItemForTickedSlots     = ns.ItemForTickedSlots
local ItemForTickedStats     = ns.ItemForTickedStats
local SlotFilterKey          = ns.SlotFilterKey
local StatFilterKey          = ns.StatFilterKey
local SortItemsByQuality     = ns.SortItemsByQuality
local MergeSameItems         = ns.MergeSameItems
local SelectedDungeon        = ns.SelectedDungeon
local TravelMode             = ns.TravelMode
local state                  = ns.state

-- state.itemBoss = { dungeon = "Wailing Caverns", boss = "Kresh" } or nil

-- The dungeon the Items view is about, or nil for every dungeon.
local function ItemDungeon()
    if not TravelMode() then return state.cfg end
    local e = SelectedDungeon and SelectedDungeon()
    return e and e.cfg or nil
end

-- The boss filter, or nil when it belongs to another dungeon than the one shown.
local function ItemBoss()
    local f = state.itemBoss
    local cfg = ItemDungeon()
    if not (f and cfg and f.dungeon == cfg.name) then return nil end
    return f.boss
end

-- Called when you pick a boss on the Bosses view.
local function PickItemBoss(cfg, bossName)
    if not (cfg and bossName) then return end
    state.itemBoss = { dungeon = cfg.name, boss = bossName }
    state.itemIdx = 1
end

local function ClearItemBoss()
    state.itemBoss = nil
    state.itemIdx = 1
end

-- The "Trash" row at the bottom of the Bosses column: every source that is not
-- a regular boss (trash, rares, mini-bosses and the like).
local TRASH = "Trash"

local function HasTrash(cfg)
    for _, src in ipairs(cfg and ITEM_SOURCES[cfg.dataName] or {}) do
        if src.extra then return true end
    end
    return false
end

local function TrashPicked(cfg)
    local f = state.itemBoss
    return (f and cfg and f.dungeon == cfg.name and f.boss == TRASH) and true or false
end

local function PickTrash(cfg)
    PickItemBoss(cfg, TRASH)
end

-- Where a Next / Previous key press lands in the Bosses column: a boss index,
-- or "trash" for the Trash row after the last boss. idx is the current boss;
-- nil when none is picked, so Next lands on the first row, Previous on the last.
local function StepBossColumn(cfg, idx, step)
    local n = #cfg.bosses
    local slots = n + (HasTrash(cfg) and 1 or 0)
    if slots == 0 then return nil end
    local pos = TrashPicked(cfg) and (n + 1) or idx or ((step > 0) and 0 or (slots + 1))
    local nxt = ((pos - 1 + step) % slots) + 1
    if nxt > n then return "trash" end
    return nxt
end

local function Passes(src, boss)
    if boss == TRASH then return src.extra and true or false end
    if boss and src.boss ~= boss then return false end
    return true
end

-- One list entry per item and source: { id, boss, dungeon, chance, extra }.
-- Order here: dungeons as in the dungeon list, bosses in kill order, then
-- rares, trash and other sources. FilteredItems then puts the best quality
-- first, keeping this order inside each quality.
local function AddDungeon(list, cfg, boss)
    -- a part of a split dungeon (BossNav_Parts.lua): only its bosses' loot,
    -- plus the trash of the whole dungeon
    local mine
    if cfg.part then
        mine = {}
        for _, b in ipairs(cfg.bosses) do mine[b[1]] = true end
    end
    for _, src in ipairs(ITEM_SOURCES[cfg.dataName] or {}) do
        if Passes(src, boss) and (not mine or src.extra or mine[src.boss]) then
            for i, id in ipairs(src.items) do
                local chance = src.chance[i]
                if ItemForTickedClasses(id) and ItemForTickedSlots(id) and ItemForTickedStats(id) then
                    list[#list + 1] = {
                        id = id, boss = src.boss, dungeon = cfg.name, extra = src.extra,
                        chance = (chance and chance > 0) and chance or nil,
                        logged = src.logged and src.logged[i],   -- { drops, looted } when it is your own count
                    }
                end
            end
        end
    end
end

-- Returns list, dungeon, boss, key. The key names what is listed (dungeon,
-- boss, filters): the list table itself may be a new one on every call while
-- some item is not loaded, so compare keys to see if the list changed.
local cache = { key = nil, list = nil }
local function FilteredItems()
    local cfg = ItemDungeon()
    local boss = ItemBoss()
    local key = (cfg and cfg.name or "*") .. "|" .. (boss or "*") .. "|" .. ClassFilterKey() .. "|" .. SlotFilterKey() .. "|" .. StatFilterKey()
    if cache.key == key then return cache.list, cfg, boss, key end
    local list = {}
    if cfg then
        AddDungeon(list, cfg, boss)
    else
        for _, d in ipairs(DUNGEONS) do AddDungeon(list, d, nil) end
    end
    -- no boss picked: each item once, its sources joined (BossNav_ItemMerge.lua)
    if not boss then list = MergeSameItems(list) end
    -- best quality on top (BossNav_ItemSort.lua); while some item is not
    -- loaded yet the list is not kept, so it sorts again when it arrives
    local allKnown = SortItemsByQuality(list)
    cache.key, cache.list = allKnown and key or nil, list
    return list, cfg, boss, key
end

-- The loot lists changed (a newly logged drop): rebuild on the next ask.
local function ForgetFilteredItems()
    cache.key, cache.list = nil, nil
end

-- shared with the other BossNav files
ns.ClearItemBoss = ClearItemBoss
ns.FilteredItems = FilteredItems
ns.ForgetFilteredItems = ForgetFilteredItems
ns.HasTrash = HasTrash
ns.ItemBoss = ItemBoss
ns.ItemDungeon = ItemDungeon
ns.PickItemBoss = PickItemBoss
ns.PickTrash = PickTrash
ns.StepBossColumn = StepBossColumn
ns.TRASH = TRASH
ns.TrashPicked = TrashPicked
