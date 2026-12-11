-- The Stats filter of the Items column, next to the armour, slot and weapon
-- filters (BossNav_ItemSlots.lua): one box per stat, all ticked at first.
-- Unticked boxes are saved in BossNavDB.itemFilterOff.stat.
--
-- Like the other groups, an item needs one ticked box: it stays when it has
-- at least one ticked stat. To see only intellect gear, untick everything
-- (click the open Stats tab) and tick Intellect.
--   Only armour and weapons are tested; recipes, trade goods... always pass.
--   Gear with none of these stats counts as "None".
--   An item the client has not loaded yet is shown, never hidden.
-- The stats come from the game's own reader (GetItemStats), so they are what
-- the tooltip lists in green and white.
local ADDON, ns = ...
-- from the files loaded before this one
local IsSecret               = ns.IsSecret
local ItemKind               = ns.ItemKind
local NewFilterGroup         = ns.NewFilterGroup

-- label: the client's name when it has one, else the English fallback
local function Name(global, fallback)
    local s = _G[global]
    if type(s) == "string" and s ~= "" and not (IsSecret and IsSecret(s)) then
        s = s:gsub("%%s", ""):gsub("^%s+", ""):gsub("%s+$", "")
        if s ~= "" then return s end
    end
    return fallback
end

local STATS = {
    { key = "STR",     label = Name("ITEM_MOD_STRENGTH_SHORT", "Strength") },
    { key = "AGI",     label = Name("ITEM_MOD_AGILITY_SHORT", "Agility") },
    { key = "STA",     label = Name("ITEM_MOD_STAMINA_SHORT", "Stamina") },
    { key = "INT",     label = Name("ITEM_MOD_INTELLECT_SHORT", "Intellect") },
    { key = "SPI",     label = Name("ITEM_MOD_SPIRIT_SHORT", "Spirit") },
    { key = "ARMOR",   label = Name("RESISTANCE0_NAME", "Armor") },
    { key = "AP",      label = "Attack Power" },
    { key = "SP",      label = "Spell Power" },
    { key = "CRIT",    label = "Crit" },
    { key = "HIT",     label = "Hit" },
    { key = "DEFENSE", label = "Defense" },
    { key = "RESIST",  label = "Resistance" },
    { key = "REGEN",   label = "Regen" },
    { key = "NONE",    label = "None" },
}

-- GetItemStats key -> box
local EXACT = {
    ITEM_MOD_STRENGTH_SHORT = "STR", ITEM_MOD_AGILITY_SHORT = "AGI",
    ITEM_MOD_STAMINA_SHORT = "STA", ITEM_MOD_INTELLECT_SHORT = "INT",
    ITEM_MOD_SPIRIT_SHORT = "SPI", RESISTANCE0_NAME = "ARMOR",
}
-- the rest by a word in the key, first match wins
local BY_WORD = {
    { "ATTACK_POWER", "AP" },
    { "SPELL_POWER", "SP" }, { "SPELL_DAMAGE", "SP" }, { "HEALING", "SP" },
    { "CRIT", "CRIT" },
    { "HIT", "HIT" },
    { "DEFENSE", "DEFENSE" }, { "DODGE", "DEFENSE" }, { "PARRY", "DEFENSE" }, { "BLOCK", "DEFENSE" },
    { "^RESISTANCE[1-6]", "RESIST" },
    { "REGEN", "REGEN" },
}
local function BoxOf(statKey)
    if EXACT[statKey] then return EXACT[statKey] end
    for _, w in ipairs(BY_WORD) do
        if statKey:find(w[1]) then return w[2] end
    end
    return nil
end

local statGroup = NewFilterGroup("stat", "Stats", STATS)

local function Loaded(id)
    if C_Item and C_Item.IsItemDataCachedByID then
        local ok, yes = pcall(C_Item.IsItemDataCachedByID, id)
        if ok and yes ~= nil and not (IsSecret and IsSecret(yes)) then return yes end
    end
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, name = pcall(get, id)
    return ok and name ~= nil
end

-- the boxes this item's stats fall in: { INT = true, ... }, or nil when the
-- client cannot tell yet
local function ItemBoxes(id)
    if not Loaded(id) then return nil end
    local get = (C_Item and C_Item.GetItemStats) or GetItemStats
    if not get then return nil end
    local ok, t = pcall(get, "item:" .. id)
    if not ok then return nil end
    local boxes, any = {}, false
    if type(t) == "table" then
        for k, v in pairs(t) do
            if type(k) == "string" and not (IsSecret and (IsSecret(k) or IsSecret(v))) then
                local box = BoxOf(k)
                if box then boxes[box], any = true, true end
            end
        end
    end
    if not any then boxes.NONE = true end
    return boxes
end

-- true when the item has a ticked stat (or is not gear, or is not loaded)
local function ItemForTickedStats(id)
    if statGroup.AllTicked() then return true end
    local classID = ItemKind(id)
    if classID ~= 2 and classID ~= 4 then return true end
    local boxes = ItemBoxes(id)
    if not boxes then return true end
    for box in pairs(boxes) do
        if statGroup.Ticked(box) then return true end
    end
    return false
end

-- part of the item list's cache key: changes whenever a tick does
local function StatFilterKey()
    local t = {}
    for _, e in ipairs(STATS) do
        if not statGroup.Ticked(e.key) then t[#t + 1] = e.key end
    end
    return table.concat(t, ",")
end

-- shared with the other BossNav files
ns.ItemForTickedStats = ItemForTickedStats
ns.StatFilter = statGroup
ns.StatFilterKey = StatFilterKey
