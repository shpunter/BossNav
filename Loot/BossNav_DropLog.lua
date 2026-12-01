-- Drop log: every dungeon drop you see is saved, so the loot lists learn
-- items they are missing and drop chances can be worked out later.
-- Saved in BossNavDB.drops[dungeon][source] = {
--     opened = corpses looted,           (how often the source was looted)
--     items  = { [itemID] = times seen },
--     names  = { [itemID] = item name },
-- }
-- source is a boss name, a rare's name, "Trash" or "Unknown mob".
-- An item that is not in BossNav_ItemData.lua for that dungeon is added to
-- the source's row (a new row when there is none), with chance 0 = unknown.
local ADDON, ns = ...
-- from the files loaded before this one
local DB                     = ns.DB
local ForgetFilteredItems    = ns.ForgetFilteredItems
local ForgetItemSources      = ns.ForgetItemSources
local ITEM_NAMES             = ns.ITEM_NAMES
local ITEM_SOURCES           = ns.ITEM_SOURCES

local UNKNOWN = "Unknown mob"

local function Log()
    local db = DB()
    db.drops = db.drops or {}
    return db.drops
end

local function SourceLog(dungeon, source)
    local log = Log()
    log[dungeon] = log[dungeon] or {}
    local s = log[dungeon][source]
    if not s then
        s = { opened = 0, items = {}, names = {} }
        log[dungeon][source] = s
    end
    return s
end

-- Is the item in the dungeon's loot list already (any boss or trash row)?
local function Listed(dungeon, id)
    for _, src in ipairs(ITEM_SOURCES[dungeon] or {}) do
        for _, have in ipairs(src.items) do
            if have == id then return true end
        end
    end
    return false
end

-- The row for this source, made when missing. Rows that are not one of the
-- dungeon's own bosses are "extra" (shown under Trash in the Items tab).
local function Row(dungeon, source)
    ITEM_SOURCES[dungeon] = ITEM_SOURCES[dungeon] or {}
    for _, src in ipairs(ITEM_SOURCES[dungeon]) do
        if src.boss == source then return src end
    end
    local row = { boss = source, extra = true, items = {}, chance = {} }
    table.insert(ITEM_SOURCES[dungeon], row)
    return row
end

-- Puts one logged item into the loot lists. True when it was new.
local function AddToLists(dungeon, source, id, name)
    if name and not ITEM_NAMES[id] then ITEM_NAMES[id] = name end
    if Listed(dungeon, id) then return false end
    local row = Row(dungeon, source)
    row.items[#row.items + 1] = id
    row.chance[#row.chance + 1] = 0
    return true
end

-- One looted corpse (or boss chest): counted once per corpse by the caller.
local function NoteOpened(dungeon, source)
    local s = SourceLog(dungeon, source)
    s.opened = s.opened + 1
end

-- One item seen on a source. count = false logs it without counting it
-- towards the drop chance (seen only in chat, the corpse was not opened).
-- Returns true when the item was new to the loot lists.
local function NoteItem(dungeon, source, id, name, count)
    local s = SourceLog(dungeon, source)
    if count ~= false then s.items[id] = (s.items[id] or 0) + 1
    elseif not s.items[id] then s.items[id] = 0 end
    if name then s.names[id] = name end
    local added = AddToLists(dungeon, source, id, name)
    if added then
        ForgetItemSources()
        ForgetFilteredItems()
    end
    return added
end

-- At load: put everything logged in earlier sessions into the loot lists.
local function ApplyDropLog()
    for dungeon, sources in pairs(Log()) do
        for source, s in pairs(sources) do
            for id in pairs(s.items or {}) do
                AddToLists(dungeon, source, id, s.names and s.names[id])
            end
        end
    end
    ForgetItemSources()
    ForgetFilteredItems()
end

-- shared with the other BossNav files
ns.ApplyDropLog = ApplyDropLog
ns.DropLog = Log
ns.DROP_UNKNOWN = UNKNOWN
ns.NoteDropOpened = NoteOpened
ns.NoteDropItem = NoteItem
