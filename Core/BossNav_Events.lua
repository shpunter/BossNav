-- Event wiring.
local ADDON, ns = ...
-- from the files loaded before this one
local ApplySavedBossPins     = ns.ApplySavedBossPins
local ApplySavedExtraBosses  = ns.ApplySavedExtraBosses
local ApplyDropLog           = ns.ApplyDropLog
local ApplySavedPortraits    = ns.ApplySavedPortraits
local LearnEncounterPortraits = ns.LearnEncounterPortraits
local LearnPortrait          = ns.LearnPortrait
local CheckInstanceCopy      = ns.CheckInstanceCopy
local CheckRare              = ns.CheckRare
local NoteBossPart           = ns.NoteBossPart
local OnResetMessage         = ns.OnResetMessage
local CheckTargetDead        = ns.CheckTargetDead
local ClearLoot              = ns.ClearLoot
local ClearProfs             = ns.ClearProfs
local ColorPlate             = ns.ColorPlate
local ColorUnitFrames        = ns.ColorUnitFrames
local DB                     = ns.DB
local DropOtherFactionBosses = ns.DropOtherFactionBosses
local IsSecret               = ns.IsSecret
local OnBossKilled           = ns.OnBossKilled
local OnEncounterStart       = ns.OnEncounterStart
local OnGroupRosterChanged   = ns.OnGroupRosterChanged
local OnDropChat             = ns.OnDropChat
local OnLootMessage          = ns.OnLootMessage
local OnLootOpened           = ns.OnLootOpened
local OnLootPopup            = ns.OnLootPopup
local OnMoneyChanged         = ns.OnMoneyChanged
local OnXPChanged            = ns.OnXPChanged
local OnProfLootMessage      = ns.OnProfLootMessage
local OnTradeSkillMessage    = ns.OnTradeSkillMessage
local OnQuestTurnedIn        = ns.OnQuestTurnedIn
local OnUnitSpellcast        = ns.OnUnitSpellcast
local Print                  = ns.Print
local RefreshIfShown         = ns.RefreshIfShown
local RestoreTravelTarget    = ns.RestoreTravelTarget
local SafeCall               = ns.SafeCall
local SetupWorldMapPins      = ns.SetupWorldMapPins
local TryMarkUnit            = ns.TryMarkUnit
local UpdateZone             = ns.UpdateZone
local state                  = ns.state

--------------------------------------------------------------------------
-- Events
--------------------------------------------------------------------------
-- Left the party: wipe dungeon progress, loot rolls and profession counts.
local function CheckLeftGroup()
    if not OnGroupRosterChanged() then return end
    ClearLoot()
    ClearProfs()
    Print("Left the group: dungeon progress, loot rolls and profession counts reset.")
    RefreshIfShown()
    SafeCall(BossNav_UpdateLive, true)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:RegisterEvent("ZONE_CHANGED")
events:RegisterEvent("ZONE_CHANGED_INDOORS")
events:RegisterEvent("ENCOUNTER_END")
events:RegisterEvent("BOSS_KILL")
events:RegisterEvent("PLAYER_MONEY")
events:RegisterEvent("PLAYER_XP_UPDATE")
-- Travel list: dungeons above your level are red, so a level-up redraws it.
events:RegisterEvent("PLAYER_LEVEL_UP")
-- Quests tab: taking, handing in or dropping a quest changes what is crossed out.
-- Objective progress (the "?" turns yellow when a quest is ready to hand in).
for _, ev in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "UNIT_QUEST_LOG_CHANGED" }) do
    pcall(events.RegisterEvent, events, ev)
end
events:RegisterEvent("GROUP_ROSTER_UPDATE")
events:RegisterEvent("PLAYER_TARGET_CHANGED")
events:RegisterEvent("UNIT_HEALTH")
-- Auto skull mark: a boss becomes visible through its nameplate, your target, or the encounter.
-- Class plates: a player's nameplate gets its class colour when it appears.
events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
-- Class frames: the target of your target changed (target / group changes use the events above).
events:RegisterEvent("UNIT_TARGET")
events:RegisterEvent("ENCOUNTER_START")
events:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
-- Loot roll tracker: the game's own "X has selected Need for: [item]" chat lines.
events:RegisterEvent("CHAT_MSG_LOOT")
-- Drop log: what each corpse you loot holds (BossNav_DropWatch.lua)
events:RegisterEvent("LOOT_OPENED")
-- Profession tracker: every gather and every recipe is a spell cast of a group unit.
events:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
-- ...and for teammates, whose cast spells the client hides: "Bob creates [X]."
events:RegisterEvent("CHAT_MSG_TRADESKILLS")
-- Dungeon reset: the game's "X has been reset." line (mob GUIDs can be secret)
events:RegisterEvent("CHAT_MSG_SYSTEM")
-- (blocked calls are reported by BossNav_BlockReport.lua)

events:SetScript("OnEvent", function(_, event, arg1, arg2, arg3, arg4, arg5)
    if event == "ADDON_LOADED" then
        if arg1 == "BossNav" then
            SafeCall(DB)
            SafeCall(ApplySavedExtraBosses)
            SafeCall(DropOtherFactionBosses)
            SafeCall(ApplySavedBossPins)
            SafeCall(ApplySavedPortraits)
            SafeCall(ApplyDropLog)
            SafeCall(RestoreTravelTarget)
            Print("loaded. /bnav opens the map, /bnav help lists commands.")
        end
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        if event == "PLAYER_ENTERING_WORLD" then
            -- the group list can be empty for a moment right after login
            if C_Timer and C_Timer.After then C_Timer.After(3, function() SafeCall(CheckLeftGroup) end) else SafeCall(CheckLeftGroup) end
            SafeCall(SetupWorldMapPins)   -- the map frame may not have existed at load time
            SafeCall(ColorUnitFrames)
        end
        SafeCall(DropOtherFactionBosses)   -- the faction may be unknown at ADDON_LOADED
        SafeCall(UpdateZone)
        SafeCall(OnMoneyChanged)   -- sets the purse baseline after a load or zone change
        SafeCall(OnXPChanged)      -- and the XP bar baseline
    elseif event == "GROUP_ROSTER_UPDATE" then
        SafeCall(CheckLeftGroup)
        SafeCall(ColorUnitFrames)
    elseif event == "UNIT_TARGET" then
        if arg1 == "target" then SafeCall(ColorUnitFrames) end
    elseif event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS" then
        if state.cfg and state.cfg.floorBySubzone and not state.floorOverride and not state.autoFloor then
            RefreshIfShown()
        end
    elseif event == "PLAYER_XP_UPDATE" then
        if arg1 == "player" then SafeCall(OnXPChanged) end
    elseif event == "PLAYER_MONEY" then
        SafeCall(OnMoneyChanged)
    elseif event == "PLAYER_LEVEL_UP" then
        RefreshIfShown()
    elseif event == "QUEST_ACCEPTED" or event == "QUEST_TURNED_IN" or event == "QUEST_REMOVED" then
        if event == "QUEST_TURNED_IN" then SafeCall(OnQuestTurnedIn, arg1) end
        -- the quest log settles a moment after these events
        if C_Timer and C_Timer.After then C_Timer.After(0.5, RefreshIfShown) else RefreshIfShown() end
    elseif event == "UNIT_QUEST_LOG_CHANGED" then
        if arg1 == "player" and state.tab == "quest" then
            if C_Timer and C_Timer.After then C_Timer.After(0.5, RefreshIfShown) else RefreshIfShown() end
        end
    elseif event == "ENCOUNTER_END" then
        -- encounterID, encounterName, difficultyID, groupSize, success
        -- (a hidden success says nothing; BOSS_KILL may still follow)
        if not IsSecret(arg5) and arg5 ~= nil then
            if arg5 == 1 or arg5 == true then
                if not IsSecret(arg2) and type(arg2) == "string" then SafeCall(OnBossKilled, arg2) end
            else
                state.encounterBosses = nil   -- a wipe: nobody in that fight died
            end
        end
    elseif event == "BOSS_KILL" then
        if not IsSecret(arg2) and type(arg2) == "string" then SafeCall(OnBossKilled, arg2) end
    elseif event == "PLAYER_TARGET_CHANGED" or (event == "UNIT_HEALTH" and arg1 == "target") then
        SafeCall(CheckTargetDead)
        if event == "PLAYER_TARGET_CHANGED" then
            SafeCall(ColorUnitFrames)
            SafeCall(CheckInstanceCopy, "target")
            SafeCall(CheckRare, "target")
            SafeCall(NoteBossPart, "target")
            SafeCall(TryMarkUnit, "target")
            SafeCall(LearnPortrait, "target")
        end
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        SafeCall(CheckInstanceCopy, arg1)
        SafeCall(CheckRare, arg1)
        SafeCall(NoteBossPart, arg1)
        SafeCall(TryMarkUnit, arg1)
        SafeCall(LearnPortrait, arg1)
        SafeCall(ColorPlate, arg1)
    elseif event == "ENCOUNTER_START" then
        -- encounterID, encounterName, difficultyID, groupSize
        state.encounterBosses = nil   -- forget the bosses of an earlier fight
        SafeCall(OnEncounterStart, arg2)
        SafeCall(LearnEncounterPortraits)
    elseif event == "INSTANCE_ENCOUNTER_ENGAGE_UNIT" then
        SafeCall(OnEncounterStart)
        SafeCall(LearnEncounterPortraits)
    elseif event == "CHAT_MSG_LOOT" then
        local ok, drop = SafeCall(OnLootMessage, arg1)
        if ok and drop then SafeCall(OnLootPopup, drop) end
        SafeCall(OnProfLootMessage, arg1)
        SafeCall(OnDropChat, arg1)
    elseif event == "LOOT_OPENED" then
        SafeCall(OnLootOpened)
    elseif event == "CHAT_MSG_TRADESKILLS" then
        SafeCall(OnTradeSkillMessage, arg1)
    elseif event == "CHAT_MSG_SYSTEM" then
        SafeCall(OnResetMessage, arg1)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        SafeCall(OnUnitSpellcast, arg1, arg2, arg3, arg4, arg5)
    end
end)
