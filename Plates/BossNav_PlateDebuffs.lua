-- Makes the debuff icons above enemy nameplates bigger.
--
-- The icons are the game's own; this file only scales the row that holds
-- them, each time a nameplate comes into view.
-- /bnav debuffsize [n] sets the size (1 = game default, 1.5 = half again).
local ADDON, ns = ...
-- from the files loaded before this one
local DB                     = ns.DB
local Forbidden              = ns.ClassForbidden
local IsSecret               = ns.IsSecret

local DEFAULT = 1.5   -- size used until /bnav debuffsize changes it

local function Size()
    local s = tonumber(DB().plateDebuffScale)
    if s and s >= 0.5 and s <= 3 then return s end
    return DEFAULT
end

-- the row of aura icons on a nameplate, under every name the game has used
local function DebuffRowsOf(uf)
    local rows = {}
    if type(uf) ~= "table" then return rows end
    if uf.BuffFrame then rows[#rows + 1] = uf.BuffFrame end
    local af = uf.AurasFrame
    if af then
        if af.DebuffListFrame then rows[#rows + 1] = af.DebuffListFrame
        else rows[#rows + 1] = af end
    end
    return rows
end

local function ScalePlate(plate)
    if type(plate) ~= "table" or Forbidden(plate) then return end
    local uf = plate.UnitFrame
    if type(uf) ~= "table" or Forbidden(uf) then return end
    for _, row in ipairs(DebuffRowsOf(uf)) do
        if not Forbidden(row) and row.SetScale then pcall(row.SetScale, row, Size()) end
    end
end

local function ScaleUnit(unit)
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if not ok or IsSecret(plate) then return end
    ScalePlate(plate)
end

local function ScaleAll()
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
    local ok, list = pcall(C_NamePlate.GetNamePlates)
    if not ok or IsSecret(list) or type(list) ~= "table" then return end
    for _, plate in ipairs(list) do ScalePlate(plate) end
end

local events = CreateFrame("Frame")
events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
events:SetScript("OnEvent", function(_, _, unit)
    pcall(ScaleUnit, unit)
end)

-- /bnav debuffsize [n]
ns.AddCommand({ "debuffsize", "debuffs" }, function(rest)
    local n = tonumber(rest)
    if n then
        if n < 0.5 or n > 3 then
            ns.Print("Debuff size must be between 0.5 and 3.")
            return
        end
        DB().plateDebuffScale = n
        pcall(ScaleAll)
    end
    ns.Print("Nameplate debuff size: " .. Size() .. " (1 = game default).")
end, {
    "  /bnav debuffsize [n]  size of the debuff icons above nameplates (1 = game default, now 1.5)",
})
