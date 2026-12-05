-- Where an item drops: the boss (or rare / trash) and dungeon, with the drop
-- chance, looked up from the dungeon loot lists in BossNav_ItemData.lua.
-- The lookup table is built once, the first time it is asked for.
local ADDON, ns = ...
-- from the files loaded before this one
local ITEM_SOURCES           = ns.ITEM_SOURCES

local byItem = nil   -- [itemID] = list of { dungeon, boss, chance, extra }

local function Build()
    byItem = {}
    for dungeon, bosses in pairs(ITEM_SOURCES) do
        for _, src in ipairs(bosses) do
            for i, id in ipairs(src.items) do
                local list = byItem[id]
                if not list then list = {} byItem[id] = list end
                list[#list + 1] = {
                    dungeon = dungeon,
                    boss = src.boss,
                    chance = src.chance and src.chance[i] or 0,
                    extra = src.extra,
                    logged = src.logged and src.logged[i],   -- { drops, looted } when it is your own count
                }
            end
        end
    end
    -- best chance first, so the likeliest place is named first
    for _, list in pairs(byItem) do
        table.sort(list, function(a, b) return a.chance > b.chance end)
    end
end

-- List of places the item drops, or nil when it is not a dungeon drop
local function ItemDropSources(id)
    if not byItem then Build() end
    return byItem[id]
end

-- The loot lists changed (a newly logged drop): rebuild on the next ask.
local function ForgetItemSources()
    byItem = nil
end

-- One place as text, without colours:
-- "Overseer Wrex, Alcaz Prison", "trash in Wailing Caverns"; chance "38%" or nil
local function ItemPlaceText(p)
    local where = (p.boss == "Trash") and ("trash in " .. p.dungeon) or (p.boss .. ", " .. p.dungeon)
    local chance = nil
    if p.chance and p.chance > 0 then
        chance = ((p.chance % 1 == 0) and tostring(p.chance) or string.format("%.1f", p.chance)) .. "%"
        if p.logged then chance = chance .. " (" .. p.logged[1] .. "/" .. p.logged[2] .. ")" end
    end
    return where, chance
end

-- shared with the other BossNav files
ns.ItemDropSources = ItemDropSources
ns.ForgetItemSources = ForgetItemSources
ns.ItemPlaceText = ItemPlaceText
