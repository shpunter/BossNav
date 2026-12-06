-- Drop chances from your own looting only. Every chance in the loot lists
-- is worked out from the drop log:
--     times the item dropped / corpses of that source you looted.
-- The chances written in BossNav_ItemData.lua are not used: an item you
-- have not looted yet shows no chance. The result is written into the loot
-- list row, with row.logged[i] = { drops, looted } for the windows.
local ADDON, ns = ...
-- from the files loaded before this one
local DB                     = ns.DB
local ForgetFilteredItems    = ns.ForgetFilteredItems
local ForgetItemSources      = ns.ForgetItemSources
local ITEM_SOURCES           = ns.ITEM_SOURCES

-- The logged count for one item of one row: drops, looted (or nil)
local function Counted(log, row, id)
    local s = log and log[row.boss]
    if not s or not s.items or (s.opened or 0) <= 0 then return nil end
    local n = s.items[id]
    if not n or n <= 0 then return nil end
    return n, s.opened
end

local function FillRow(log, row)
    row.chance = row.chance or {}
    row.logged = row.logged or {}
    for i, id in ipairs(row.items) do
        local n, looted = Counted(log, row, id)
        if n then
            row.logged[i] = { n, looted }
            row.chance[i] = math.min(100, n * 100 / looted)
        else
            row.logged[i] = nil
            row.chance[i] = 0
        end
    end
end

-- Works every chance out again (after a load or a new loot)
local function RefreshDropChances()
    local drops = DB().drops or {}
    for dungeon, rows in pairs(ITEM_SOURCES) do
        local log = drops[dungeon]
        for _, row in ipairs(rows) do FillRow(log, row) end
    end
    ForgetItemSources()
    ForgetFilteredItems()
end

-- shared with the other BossNav files
ns.RefreshDropChances = RefreshDropChances
