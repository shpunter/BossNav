-- Third filter row in BossNav's group finder window: your own group.
-- One slot per member (you first): role icon, class icon, name in the class
-- colour. The role is the one set in the group (UnitGroupRolesAssigned);
-- for you, when none is set, the roles you ticked in the game's group finder.
-- A "?" means the role is unknown. Alone, only you are shown.
-- It redraws when the group or its roles change and when the window opens.
local ADDON, ns = ...
-- from the files loaded before this one
local ColorName              = ns.ColorName
local IsSecret               = ns.IsSecret
local UnitNameClass          = ns.UnitNameClass
local RoleIcon               = ns.LFGRoleIcon
local filters                = ns.LFGCopyFilters

local UNITS = { "player", "party1", "party2", "party3", "party4" }
local ROLE_OF = { TANK = "tank", HEALER = "healer", DAMAGER = "dps" }
local SLOT_W = 104
local ROW_Y = -66             -- under the role bar and the class row

local function Plain(v)
    if IsSecret(v) then return nil end
    return v
end

-- role icons of a unit: the assigned role, or for you your group finder roles
local function Roles(unit)
    local ok, r = pcall(UnitGroupRolesAssigned, unit)
    local role = ok and ROLE_OF[Plain(r)]
    if role then return RoleIcon(role) end
    if unit == "player" and GetLFGRoles then
        local okL, _, tank, healer, dps = pcall(GetLFGRoles)
        if okL then
            local t = {}
            if Plain(tank) == true then t[#t + 1] = RoleIcon("tank") end
            if Plain(healer) == true then t[#t + 1] = RoleIcon("healer") end
            if Plain(dps) == true then t[#t + 1] = RoleIcon("dps") end
            if #t > 0 then return table.concat(t, "") end
        end
    end
    return "|cffaaaaaa?|r"
end

local row = CreateFrame("Frame", nil, filters)
row:SetSize(filters:GetWidth(), 24)
row:SetPoint("TOPLEFT", filters, "TOPLEFT", 0, ROW_Y)

local title = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
title:SetPoint("LEFT", 8, 0)
title:SetText("Group:")

local slots = {}
for i = 1, #UNITS do
    local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("LEFT", title, "RIGHT", 10 + (i - 1) * SLOT_W, 0)
    fs:SetWidth(SLOT_W - 4)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    slots[i] = fs
end

local function Refresh()
    if not row:IsVisible() then return end
    local i = 0
    for _, unit in ipairs(UNITS) do
        local okE, exists = pcall(UnitExists, unit)
        if okE and Plain(exists) then
            local name, class = UnitNameClass(unit)
            i = i + 1
            slots[i]:SetText(Roles(unit) .. " " .. ColorName(name or "?", class, 14))
        end
    end
    for j = i + 1, #slots do slots[j]:SetText("") end
end

row:SetScript("OnShow", Refresh)
local events = CreateFrame("Frame")
for _, e in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "UNIT_NAME_UPDATE",
                     "LFG_ROLE_UPDATE", "PLAYER_ENTERING_WORLD" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", Refresh)
