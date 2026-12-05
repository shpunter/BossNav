-- Second row above the Looking For Group window: one class icon per class.
-- A ticked icon is in full colour with a gold frame; an unticked one is grey.
-- Clicking an icon is the same as /bnav lfg class <name>.
local ADDON, ns = ...
-- from the files loaded before this one
local CLASSES                = ns.LFG_CLASSES
local LFGClassChecked        = ns.LFGClassChecked
local LFGToggleClass         = ns.LFGToggleClass
local LFGClassName           = ns.LFGClassName
local LFGFilterChanged       = ns.LFGFilterChanged

local ICON_FILE = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"
local SIZE = 24

local row
local buttons = {}

local function RefreshLFGClassRow()
    for class, b in pairs(buttons) do
        local on = LFGClassChecked(class)
        b.icon:SetDesaturated(not on)
        b.icon:SetAlpha(on and 1 or 0.45)
        b.frame:SetShown(on)
    end
end

local function MakeButton(class, anchor, gap)
    local b = CreateFrame("Button", nil, row)
    b:SetSize(SIZE, SIZE)
    b:SetPoint("LEFT", anchor, "RIGHT", gap, 0)

    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    b.icon:SetTexture(ICON_FILE)
    if coords then b.icon:SetTexCoord(unpack(coords)) end

    -- gold frame around a ticked icon
    b.frame = b:CreateTexture(nil, "OVERLAY")
    b.frame:SetPoint("TOPLEFT", -2, 2)
    b.frame:SetPoint("BOTTOMRIGHT", 2, -2)
    b.frame:SetColorTexture(1, 0.82, 0, 0.9)
    b.frame:SetDrawLayer("BACKGROUND")

    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnClick", function()
        LFGToggleClass(class)
        LFGFilterChanged()
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(LFGClassName(class))
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    buttons[class] = b
    return b
end

-- called by BossNav_LFGChecks.lua once its bar exists: this row goes
-- between the bar and the window, and the bar moves up on top of it
local function BuildLFGClassRow(bar, window)
    if row then return end
    row = CreateFrame("Frame", nil, window)
    row:SetSize(bar:GetWidth(), 32)
    row:SetPoint("BOTTOM", window, "TOP", 0, 2)
    row:SetFrameStrata("HIGH")
    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.75)

    bar:ClearAllPoints()
    bar:SetPoint("BOTTOM", row, "TOP", 0, 0)

    local title = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("LEFT", 8, 0)
    title:SetText("Classes:")

    local prev, gap = title, 8
    for _, class in ipairs(CLASSES) do
        prev = MakeButton(class, prev, gap)
        gap = 8
    end
    RefreshLFGClassRow()
end

-- shared with the other BossNav files
ns.BuildLFGClassRow = BuildLFGClassRow
ns.RefreshLFGClassRow = RefreshLFGClassRow
