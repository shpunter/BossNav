-- Shows a cup on a group member who is drinking: in place of the round picture
-- on a party portrait frame, with an orange glow around it, or next to the name
-- on a raid-style party / raid block (it has no picture).
--
-- A member counts as drinking while one of their buffs is named
-- "Drink", "Refreshment", "Food & Drink"... Inside instances the client may
-- hide buff names; a hidden name is skipped, so the icon may not show there.
-- /bnav drinkicon turns it off and on.
local ADDON, ns = ...
-- from the files loaded before this one
local EachBlock              = ns.EachBlock
local EachPartyFrame         = ns.EachPartyFrame
local Forbidden              = ns.ClassForbidden
local NameOf                 = ns.GroupFrameName
local PortraitOf             = ns.GroupFramePortrait
local Plain                  = ns.PlainValue
local SafeCall               = ns.SafeCall
local SetPortraitGlow        = ns.SetPortraitGlow

local ICON     = "Interface\\Icons\\INV_Drink_07"
local MASK     = "Interface\\CharacterFrame\\TempPortraitAlphaMask"   -- a filled circle
local SIZE     = 14     -- icon size in pixels, next to a name
local GAP      = 18     -- pixels between the name and the cup (clears the role icon)
local INTERVAL = 0.3    -- seconds between checks

-- buff names that mean "drinking" (any buff whose name holds one of these)
local DRINK_WORDS = { "Drink", "Refreshment" }

local Enabled, Flip = ns.OnByDefault("drinkIcon")

local function IsDrinkName(name)
    name = Plain(name)
    if type(name) ~= "string" then return false end
    for _, w in ipairs(DRINK_WORDS) do
        if name:find(w, 1, true) then return true end
    end
    return false
end

-- name of the i-th helpful buff on unit, or nil when there is none
local function BuffName(unit, i)
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
        if not ok or type(Plain(aura)) ~= "table" then return nil end
        return aura.name or false   -- false: a buff whose name we cannot read
    end
    if UnitBuff then
        local ok, name = pcall(UnitBuff, unit, i)
        if not ok or name == nil then return nil end
        return name
    end
    return nil
end

local function IsDrinking(unit)
    if type(unit) ~= "string" then return false end
    local okE, exists = pcall(UnitExists, unit)
    if not okE or Plain(exists) ~= true then return false end
    for i = 1, 40 do
        local name = BuffName(unit, i)
        if name == nil then return false end
        if IsDrinkName(name) then return true end
    end
    return false
end

local icons = {}   -- frame -> its cup texture

local function IconFor(frame)
    local icon = icons[frame]
    if icon then return icon end
    local ok, t = pcall(frame.CreateTexture, frame, nil, "OVERLAY")
    if not ok or not t then return nil end
    t:SetSize(SIZE, SIZE)
    t:SetTexture(ICON)
    t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    t:Hide()
    icons[frame] = t
    return t
end

-- Cover the portrait with a round cup: just above the picture, so the ring
-- around it stays on top. Only needed once, the cup then follows the portrait.
local function CoverPortrait(icon, frame, portrait)
    if icon.covers == portrait then return end
    icon.covers = portrait
    local layer, level = portrait:GetDrawLayer()
    icon:SetDrawLayer(layer, math.min((level or 0) + 1, 7))
    icon:ClearAllPoints()
    icon:SetAllPoints(portrait)
    if icon.round or not frame.CreateMaskTexture then return end
    local mask = frame:CreateMaskTexture()
    mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    icon.round = mask
end

-- put the cup right after the end of the name, or at the right edge of the
-- name box when the text width cannot be read
local function PlaceByName(icon, nameText)
    icon:ClearAllPoints()
    local okW, w = pcall(nameText.GetUnboundedStringWidth or nameText.GetStringWidth, nameText)
    w = okW and Plain(w)
    local okB, box = pcall(nameText.GetWidth, nameText)
    box = okB and Plain(box)
    if type(w) == "number" and type(box) == "number" and w + SIZE + GAP <= box then
        local okJ, justify = pcall(nameText.GetJustifyH, nameText)
        if okJ and Plain(justify) == "LEFT" then
            icon:SetPoint("LEFT", nameText, "LEFT", w + GAP, 0)
            return
        end
    end
    icon:SetPoint("LEFT", nameText, "RIGHT", GAP, 0)
end

local function Mark(frame, unit, i)
    if type(frame) ~= "table" or Forbidden(frame) or not frame.CreateTexture then return end
    local show = Enabled() and IsDrinking(unit)
    local icon = icons[frame]
    if not show then
        if icon then
            icon:Hide()
            SetPortraitGlow(frame, nil, false)
        end
        return
    end
    local portrait = PortraitOf(frame, i)
    local nameText = not portrait and NameOf(frame, i)
    if not portrait and not nameText then return end
    icon = IconFor(frame)
    if not icon then return end
    if portrait then
        CoverPortrait(icon, frame, portrait)
        SetPortraitGlow(frame, portrait, true)
    else
        PlaceByName(icon, nameText)
    end
    icon:Show()
end

local function MarkAll()
    EachPartyFrame(Mark)
    EachBlock(Mark)
end

ns.RepeatInGroup(INTERVAL, icons, MarkAll)

-- /bnav drinkicon
local function ToggleDrinkIcon()
    local on = Flip()
    SafeCall(MarkAll)
    return on
end

-- /bnav drinkicon
ns.AddCommand({ "drinkicon", "drink" }, function()
    ns.Print("Drinking icon on party/raid frames " .. (ToggleDrinkIcon() and "on" or "off") .. ".")
end, {
    "  /bnav drinkicon       cup over the portrait of a group member who is drinking (on/off)",
})

-- shared with the other BossNav files
