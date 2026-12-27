-- The base every list row of the map window is built on: the clickable row at
-- its place in the list, its rounded mouse-over and selected boxes, the number
-- column and the "Show on the map" button. What else a row shows is up to the
-- file that owns the list.
local ADDON, ns = ...

-- The selected row of a list, styled like the active item of a web page menu:
-- a soft gold box with rounded corners and a thin gold outline. The rounding
-- comes from the game's tooltip border art. Works on any list row (the box is
-- made on first use) and clears the old ">" marker.
local ACTIVE_BACKDROP = {
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12,
}
-- A gold box with rounded corners behind a row; fillA / edgeA: how strong
-- the fill and the outline are.
local function NewRoundBox(r, fillA, edgeA)
    local box = CreateFrame("Frame", nil, r, BackdropTemplateMixin and "BackdropTemplate" or nil)
    box:SetAllPoints()
    -- under the row's icon and text (a child frame is drawn above them otherwise)
    box:SetFrameLevel(math.max(0, r:GetFrameLevel() - 1))
    -- The gold fill, kept inside the rounded corners. It is drawn by the row
    -- itself (bottom layer, under the icon and text), not by the box: the box
    -- sits one level down, level with the column's dark background, and the
    -- game may draw that background over anything of the box but its outline.
    local fill = r:CreateTexture(nil, "BACKGROUND")
    fill:SetPoint("TOPLEFT", r, "TOPLEFT", 3, -3)
    fill:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -3, 3)
    fill:SetColorTexture(1, 0.82, 0, fillA)
    fill:Hide()
    box.fill = fill
    if box.SetBackdrop then
        box:SetBackdrop(ACTIVE_BACKDROP)
        box:SetBackdropBorderColor(1, 0.82, 0, edgeA)
    end
    box:Hide()
    return box
end

-- outline and fill together
local function ShowRoundBox(box, on)
    if on then box:Show() box.fill:Show() else box:Hide() box.fill:Hide() end
end

-- Mouse-over look of a list row: the same rounded box, fainter than the
-- selected one. Replaces the square highlight a row used to have.
local function AddRoundHover(r)
    r.hoverBg = NewRoundBox(r, 0.10, 0.35)
    r:HookScript("OnEnter", function(self) ShowRoundBox(self.hoverBg, true) end)
    r:HookScript("OnLeave", function(self) ShowRoundBox(self.hoverBg, false) end)
    r:HookScript("OnHide", function(self) ShowRoundBox(self.hoverBg, false) end)
end

local function SetRowActive(r, on)
    if on and not r.activeBg then r.activeBg = NewRoundBox(r, 0.32, 0.95) end
    if r.activeBg then ShowRoundBox(r.activeBg, on and true or false) end
    if r.mark and r.mark.SetText then r.mark:SetText("") end
end

-- Row i of a list: a button in column col (colW wide), hanging from the list's
-- anchor under the rows before it.
local function NewListRow(col, anchor, colW, rowH, i)
    local b = CreateFrame("Button", nil, col)
    b:SetSize(colW - 8, rowH)
    b:SetPoint("TOPLEFT", anchor, "TOPLEFT", 4, -(i - 1) * rowH)
    AddRoundHover(b)   -- rounded mouse-over box
    return b
end

-- b.num: the row's number at its left end ("3."), right-aligned
local function AddRowNumber(b)
    b.num = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.num:SetPoint("LEFT", b, "LEFT", 4, 0)
    b.num:SetWidth(22)
    b.num:SetJustifyH("RIGHT")
end

-- b.mapBtn: the "Show on the map" button at the right end of a row.
-- onClick(b) runs on a click; tipText(b) gives the tooltip line, asked each
-- time since a row is reused for other entries.
local function AddMapButton(b, onClick, tipText)
    local m = CreateFrame("Button", nil, b)
    m:SetSize(18, 18)
    m:SetPoint("RIGHT", b, "RIGHT", -2, 0)
    m:SetFrameLevel(b:GetFrameLevel() + 2)
    m:SetNormalTexture("Interface\\Icons\\INV_Misc_Map_01")
    m:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    m:SetScript("OnClick", function() onClick(b) end)
    m:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(tipText(b), 1, 0.82, 0)
        GameTooltip:Show()
    end)
    m:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    b.mapBtn = m
end

-- shared with the other BossNav files
ns.AddMapButton = AddMapButton
ns.AddRowNumber = AddRowNumber
ns.NewListRow = NewListRow
ns.SetRowActive = SetRowActive
