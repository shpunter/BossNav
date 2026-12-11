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
local ITEM_NAMES             = ns.ITEM_NAMES
local ITEM_SOURCES           = ns.ITEM_SOURCES
local RefreshDropChances     = ns.RefreshDropChances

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

local function IndexIn(row, id)
    for i, have in ipairs(row.items) do
        if have == id then return i end
    end
end

-- Takes the item out of the "Unknown mob" row: it was seen in chat first,
-- now you have looted it yourself and know who drops it.
local function DropFromUnknown(dungeon, id)
    for _, src in ipairs(ITEM_SOURCES[dungeon] or {}) do
        if src.boss == UNKNOWN then
            local i = IndexIn(src, id)
            if i then
                table.remove(src.items, i)
                if src.chance then table.remove(src.chance, i) end
                if src.logged then table.remove(src.logged, i) end
            end
            return
        end
    end
end

-- Puts one logged item into the loot lists. True when it was new.
-- counted = you looted it yourself from this source: it goes into this
-- source's row even when another row lists it already, so its drop chance
-- (worked out per source) can be shown. Items seen only in chat are added
-- only when no row has them yet.
local function AddToLists(dungeon, source, id, name, counted)
    if name and not ITEM_NAMES[id] then ITEM_NAMES[id] = name end
    local wasListed = Listed(dungeon, id)
    if not counted and wasListed then return false end
    if counted and source ~= UNKNOWN then DropFromUnknown(dungeon, id) end
    local row = Row(dungeon, source)
    if IndexIn(row, id) then return false end
    row.items[#row.items + 1] = id
    row.chance[#row.chance + 1] = 0
    return not wasListed
end

-- One looted corpse (or boss chest): counted once per corpse by the caller.
local function NoteOpened(dungeon, source)
    local s = SourceLog(dungeon, source)
    s.opened = s.opened + 1
    RefreshDropChances()
end

-- One item seen on a source. count = false logs it without counting it
-- towards the drop chance (seen only in chat, the corpse was not opened).
-- Returns true when the item was new to the loot lists.
local function NoteItem(dungeon, source, id, name, count)
    local s = SourceLog(dungeon, source)
    if count ~= false then s.items[id] = (s.items[id] or 0) + 1
    elseif not s.items[id] then s.items[id] = 0 end
    if name then s.names[id] = name end
    local added = AddToLists(dungeon, source, id, name, (s.items[id] or 0) > 0)
    RefreshDropChances()   -- the count changed, and with it the chance
    return added
end

-- At load: put everything logged in earlier sessions into the loot lists.
-- Your own looted items first, so an item also seen in chat lands under
-- the source you looted it from, not under "Unknown mob".
local function ApplyDropLog()
    for _, pass in ipairs({ true, false }) do
        for dungeon, sources in pairs(Log()) do
            for source, s in pairs(sources) do
                for id, n in pairs(s.items or {}) do
                    if (n > 0) == pass then
                        AddToLists(dungeon, source, id, s.names and s.names[id], pass)
                    end
                end
            end
        end
    end
    RefreshDropChances()   -- also forgets the cached item lists
end

-- shared with the other BossNav files
ns.ApplyDropLog = ApplyDropLog
ns.DropLog = Log
ns.DROP_UNKNOWN = UNKNOWN
ns.NoteDropOpened = NoteOpened
ns.NoteDropItem = NoteItem
