-- Does your character already have an item? The Items column shows it as a
-- small icon: a green check when you wear it, a bag when it is in your bags
-- or bank (the game knows the bank's content from your last visit).
local ADDON, ns = ...
-- from the files loaded before this one
local Plain                  = ns.PlainValue
local RefreshIfShown         = ns.RefreshIfShown

local WORN_ICON = "Interface\\RaidFrame\\ReadyCheck-Ready"
local BAG_ICON = "Interface\\Icons\\INV_Misc_Bag_08"
local LAST_SLOT = 19       -- inventory slots 1 (head) to 19 (tabard)

local function IsWorn(id)
    for slot = 1, LAST_SLOT do
        local ok, worn = pcall(GetInventoryItemID, "player", slot)
        if ok and Plain(worn) == id then return true end
    end
    return false
end

local function IsCarried(id)
    local get = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not get then return false end
    local ok, count = pcall(get, id, true)   -- true: the bank too
    count = ok and Plain(count)
    return type(count) == "number" and count > 0
end

-- the icon for an item you have, nil for one you do not have
local function OwnedIcon(id)
    if IsWorn(id) then return WORN_ICON end
    if IsCarried(id) then return BAG_ICON end
    return nil
end

-- your bags or gear changed: redraw the list (once per burst of changes)
local pending = false
local events = CreateFrame("Frame")
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
events:SetScript("OnEvent", function()
    if pending or not ns.InDungeonsSection() then return end
    pending = true
    C_Timer.After(0.2, function()
        pending = false
        if ns.InDungeonsSection() then RefreshIfShown() end
    end)
end)

-- shared with the other BossNav files
ns.OwnedIcon = OwnedIcon
