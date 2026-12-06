-- The small "Invite" button at the end of each line in BossNav's group
-- finder window (BossNav_LFGCopy.lua). Only single players get one: a
-- group's leader is already in a group and can't be invited.
-- After a click it reads "Sent" for SENT_SECONDS so the same player isn't
-- invited twice by accident; it reads "In party" once they've joined.
-- Keyboard use: /bnav lfg invite N does the same for line N of /bnav lfg list.
local ADDON, ns = ...
-- from the files loaded before this one
local IsSecret               = ns.IsSecret
local Print                  = ns.Print

local SENT_SECONDS = 90
local sent = {}   -- name -> time the invite went out

local function Short(name)
    return (name:match("^([^%-]+)")) or name
end

local function InParty(name)
    for i = 1, 4 do
        local ok, n = pcall(UnitName, "party" .. i)
        if ok and type(n) == "string" and not IsSecret(n) and Short(n) == Short(name) then return true end
    end
    return false
end

-- sets the button's text and whether it can be clicked, for this player
local function Update(b)
    local name = b.playerName
    if not name then b:Hide() return end
    b:Show()
    if InParty(name) then
        b:SetText("In party") b:Disable()
    elseif sent[name] and GetTime() - sent[name] < SENT_SECONDS then
        b:SetText("Sent") b:Disable()
    else
        b:SetText("Invite") b:Enable()
    end
end

local function OnClick(b)
    local name = b.playerName
    if not name then return end
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    local ok, err = pcall(invite, name)
    if ok then
        sent[name] = GetTime()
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
