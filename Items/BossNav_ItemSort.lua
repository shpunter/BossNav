-- Order of the Items list: best quality first (legendary, epic, rare,
-- uncommon, ...). Items of the same quality keep their old order: bosses in
-- kill order, then rares and trash. An item the client has not loaded yet
-- counts as unknown and goes last until its data arrives.
local ADDON, ns = ...
-- from the files loaded before this one
local IsSecret               = ns.IsSecret

-- The item's quality (0 poor .. 7 heirloom), or nil when not known yet
local function Quality(id)
    local q
    if C_Item and C_Item.GetItemQualityByID then
        local ok, v = pcall(C_Item.GetItemQualityByID, id)
        if ok then q = v end
    end
    if q == nil then
        local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        if get then
            local ok, _, _, v = pcall(get, id)
            if ok then q = v end
        end
    end
    if type(q) ~= "number" or (IsSecret and IsSecret(q)) then return nil end
    return q
end

-- Sorts the list in place. Returns true when every quality was known, so
-- the caller can keep the order; false means sort again later.
local function SortItemsByQuality(list)
    local allKnown = true
    for i, e in ipairs(list) do
        e.order = i
        e.quality = Quality(e.id)
        if not e.quality then allKnown = false end
    end
    table.sort(list, function(a, b)
        local qa, qb = a.quality or -1, b.quality or -1
        if qa ~= qb then return qa > qb end
        return a.order < b.order
    end)
    return allKnown
end

-- shared with the other BossNav files
ns.SortItemsByQuality = SortItemsByQuality
