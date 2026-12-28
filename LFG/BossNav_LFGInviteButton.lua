-- The small "Invite" button at the end of each line in BossNav's group
-- finder window (BossNav_LFGCopy.lua). Only single players get one: a
-- group's leader is already in a group and can't be invited.
-- After a click it reads "Sent" while the invite is open, so the same player
-- isn't invited twice by accident, then "In party", "Declined", "No answer" or
-- "In group" (BossNav_LFGInviteStatus.lua). Those last three can be clicked to
-- invite again.
-- Keyboard use: /bnav lfg invite N does the same for line N of /bnav lfg list.
local ADDON, ns = ...
-- from the files loaded before this one
local Print                  = ns.Print
local InviteSent             = ns.LFGInviteSent
local InviteStatus           = ns.LFGInviteStatus

-- status -> button text; "blocked" ones can't be clicked
local TEXT = {
    party    = "In party",
    waiting  = "Sent",
    declined = "|cffff9999Declined|r",
    noanswer = "|cffccccccNo answer|r",
    grouped  = "|cffccccccIn group|r",
}
local BLOCKED = { party = true, waiting = true }

-- sets the button's text and whether it can be clicked, for this player
local function Update(b)
    local name = b.playerName
    if not name then b:Hide() return end
    b:Show()
    local status = InviteStatus(name)
    b:SetText(status and TEXT[status] or "Invite")
    b:SetEnabled(not (status and BLOCKED[status]))
end

local function OnClick(b)
    local name = b.playerName
    if not name then return end
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    local ok, err = pcall(invite, name)
    if ok then
        InviteSent(name)
        Print("Invited " .. name .. ".")
    else
        Print("Invite failed for " .. name .. ": " .. tostring(err))
    end
    Update(b)
end

-- a new button on parent; place it, then call SetPlayer(b, name or nil)
local function New(parent)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(64, 18)
    b:SetNormalFontObject("GameFontNormalSmall")
    b:SetHighlightFontObject("GameFontHighlightSmall")
    b:SetDisabledFontObject("GameFontDisableSmall")
    b:SetScript("OnClick", OnClick)
    b:Hide()
    return b
end

local function SetPlayer(b, name)
    b.playerName = name
    Update(b)
end

-- shared with the other BossNav files
ns.LFGInviteButtonNew = New
ns.LFGInviteButtonSet = SetPlayer
