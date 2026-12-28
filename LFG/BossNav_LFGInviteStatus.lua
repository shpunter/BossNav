-- What became of each group invite: still waiting, declined, not answered, or
-- the player was already in a group. The Invite buttons
-- (BossNav_LFGInviteButton.lua) show it.
-- It is read from the game's own chat lines, so invites sent from the game's
-- window or with /invite count too. An invite popup left alone closes by
-- itself after a minute, and the game reports that as a decline as well: only
-- the time that passed tells "Declined" and "No answer" apart.
local ADDON, ns = ...
-- from the files loaded before this one
local Plain                  = ns.PlainValue
local ShortName              = ns.ShortName

local WAIT_SECONDS = 90       -- no reply line at all by then: no answer
local POPUP_SECONDS = 55      -- a "decline" this late is the popup running out
local KEEP_SECONDS = 600      -- an old outcome is forgotten after this
local FULL_SECONDS = 5        -- "Your party is full." is about invites this recent

local INVITED = ns.ChatPattern("ERR_INVITE_PLAYER_S", "You have invited %s to join your group.")
local DECLINED = ns.ChatPattern("ERR_DECLINE_GROUP_S", "%s declines your group invitation.")
local GROUPED = ns.ChatPattern("ERR_ALREADY_IN_GROUP_S", "%s is already in a group.")
local FULL = ns.ChatPattern("ERR_GROUP_FULL", "Your party is full.")

local invites = {}   -- ShortName -> { time = sent, confirmed = , outcome = , outcomeAt = }

local function InParty(name)
    for i = 1, 4 do
        local ok, n = pcall(UnitName, "party" .. i)
        n = ok and Plain(n)
        if type(n) == "string" and ShortName(n) == ShortName(name) then return true end
    end
    return false
end

local function Redraw()
    if ns.RefreshLFGCopy then ns.RefreshLFGCopy() end
end

-- "party", "waiting", "declined", "noanswer", "grouped", or nil: not invited
local function Status(name)
    if InParty(name) then return "party" end
    local e = invites[ShortName(name)]
    if not e then return nil end
    local outcome, at = e.outcome, e.outcomeAt
    if not outcome then
        if GetTime() - e.time < WAIT_SECONDS then return "waiting" end
        outcome, at = "noanswer", e.time + WAIT_SECONDS
    end
    if GetTime() - at < KEEP_SECONDS then return outcome end
end

-- an invite just went out to this player
local function Sent(name)
    local e = { time = GetTime() }
    invites[ShortName(name)] = e
    C_Timer.After(WAIT_SECONDS + 0.5, Redraw)   -- "Sent" -> "No answer"
    Redraw()
    return e
end

local function SetOutcome(name, outcome)
    local e = invites[ShortName(name)]
    if not e or e.outcome then return end
    if outcome == "declined" and GetTime() - e.time >= POPUP_SECONDS then outcome = "noanswer" end
    e.outcome, e.outcomeAt = outcome, GetTime()
    Redraw()
end

local function OnSystemMessage(msg)
    msg = Plain(msg)
    if type(msg) ~= "string" then return end
    local who = msg:match(INVITED)
    if who then
        local e = invites[ShortName(who)]
        if not e or e.outcome or GetTime() - e.time >= WAIT_SECONDS then e = Sent(who) end
        e.confirmed = true
        return
    end
    who = msg:match(DECLINED)
    if who then SetOutcome(who, "declined") return end
    who = msg:match(GROUPED)
    if who then SetOutcome(who, "grouped") return end
    if msg:match(FULL) then
        -- the server refused it, so the player never got an invite
        for name, e in pairs(invites) do
            if not e.confirmed and not e.outcome and GetTime() - e.time < FULL_SECONDS then invites[name] = nil end
        end
        Redraw()
    end
end

-- whoever joined is done: leaving later must not bring the old invite back
local function ForgetJoined()
    for name in pairs(invites) do
        if InParty(name) then invites[name] = nil end
    end
end

local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "CHAT_MSG_SYSTEM")
pcall(events.RegisterEvent, events, "GROUP_ROSTER_UPDATE")
events:SetScript("OnEvent", function(_, event, msg)
    if event == "CHAT_MSG_SYSTEM" then OnSystemMessage(msg) else ForgetJoined() end
end)

-- shared with the other BossNav files
ns.LFGInviteSent = Sent
ns.LFGInviteStatus = Status
