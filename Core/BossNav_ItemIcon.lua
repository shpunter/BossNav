-- The icon of an item, from its ID or its link.
local ADDON, ns = ...
-- from the files loaded before this one
local Readable               = ns.Readable

-- nil when the client does not know the item
local function ItemIcon(item)
    if not item then return nil end
    local ok, icon
    if C_Item and C_Item.GetItemIconByID then
        ok, icon = pcall(C_Item.GetItemIconByID, item)
        if ok and Readable(icon) then return icon end
    end
    if GetItemIcon then
        ok, icon = pcall(GetItemIcon, item)
        if ok and Readable(icon) then return icon end
    end
    if GetItemInfoInstant then
        local ok2, _, _, _, _, icon2 = pcall(GetItemInfoInstant, item)
        if ok2 and Readable(icon2) then return icon2 end
    end
    return nil
end

-- shared with the other BossNav files
ns.ItemIcon = ItemIcon
