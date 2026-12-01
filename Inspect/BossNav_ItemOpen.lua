-- Alt+click an item anywhere (inspect window, bags, chat links) to open
-- BossNav's Items column on it: the dungeon it drops in is picked in the
-- Dungeons column, the boss in the Bosses column, and the item is selected.
-- Inside a dungeon only that dungeon's loot can be shown, so an item from
-- elsewhere just prints where it drops.
-- Drop places come from BossNav_ItemSources.lua.
local ADDON, ns = ...
-- from the files loaded before this one
local FilteredItems          = ns.FilteredItems
local IsSecret               = ns.IsSecret
local ItemDropSources        = ns.ItemDropSources
local ItemPlaceText          = ns.ItemPlaceText
local PickItemBoss           = ns.PickItemBoss
local PickTrash              = ns.PickTrash
local Print                  = ns.Print
local TRAVEL                 = ns.TRAVEL
local TravelMode             = ns.TravelMode
local state                  = ns.state

local function BossIndex(cfg, boss)
    for i, b in ipairs(cfg.bosses) do
        if b[1] == boss then return i end
    end
    return nil
end

-- Row of the dungeon list for a loot dungeon name; for a split dungeon the
-- part that holds the boss (trash: the first part).
local function TravelIndex(p)
    local firstMatch
    for i, e in ipairs(TRAVEL) do
        if e.cfg and e.cfg.dataName == p.dungeon then
            firstMatch = firstMatch or i
            if p.extra or not e.cfg.part or BossIndex(e.cfg, p.boss) then return i end
        end
    end
    return firstMatch
end

-- The dungeon and boss picked: show the Items column and select the item.
local function ShowItem(id)
    ns.SetTab("item")
    for i, e in ipairs(FilteredItems()) do
        if e.id == id then ns.SelectItem(i) return end
    end
end

local function PickBoss(cfg, p)
    if p.extra then PickTrash(cfg) return end
    local idx = BossIndex(cfg, p.boss)
    if not (TravelMode() and idx and ns.SelectPreviewBoss(idx)) then
        PickItemBoss(cfg, p.boss)
    end
end

local function OpenItemSource(id)
    local places = ItemDropSources(id)
    if not places then return false end
    local p = places[1]
    local where, chance = ItemPlaceText(p)

    if not TravelMode() then
        local cfg = state.cfg
        if not (cfg and cfg.dataName == p.dungeon) then
            Print("Drops: " .. where .. (chance and (" " .. chance) or "")
                .. ". Leave this dungeon to open it in BossNav.")
            return true
        end
        PickBoss(cfg, p)
        ShowItem(id)
        return true
    end

    local idx = TravelIndex(p)
    if not idx then
        Print("Drops: " .. where .. " (that dungeon is not in BossNav's list).")
        return true
    end
    if state.travelIdx ~= idx then BossNav_SelectDungeon(idx) end
    PickBoss(TRAVEL[idx].cfg, p)
    ShowItem(id)
    return true
end

-- Every modified click on an item ends up in HandleModifiedItemClick(link)
hooksecurefunc("HandleModifiedItemClick", function(link)
    if not IsAltKeyDown() or IsShiftKeyDown() or IsControlKeyDown() then return end
    if type(link) ~= "string" or (IsSecret and IsSecret(link)) then return end
    local id = tonumber(link:match("item:(%d+)"))
    if id then pcall(OpenItemSource, id) end
end)

-- shared with the other BossNav files
ns.OpenItemSource = OpenItemSource
