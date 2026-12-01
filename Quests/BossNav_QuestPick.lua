-- Picking a quest on the Quests tab: select it and lead the arrow to its
-- giver or to where it is handed in, the Switch Quest Navigation key, and
-- /bnav quest with its options.
local ADDON, ns = ...
-- from the files loaded before this one
local NavSpot                = ns.QuestNavSpot
local Print                  = ns.Print
local QuestEnd               = ns.QuestEnd
local SelectedDungeon        = ns.SelectedDungeon
local StartText              = ns.QuestStartText
local state                  = ns.state
local VisibleQuests          = ns.VisibleQuests

--------------------------------------------------------------------------
-- Picking a quest: select it and lead the arrow to its giver
--------------------------------------------------------------------------
-- A quest with a giver on the world map: the arrow, HUD and minimap pin lead
-- to the giver. A quest taken inside the dungeon (or with no known spot):
-- the arrow goes back to the dungeon entrance.
local function NavigateToQuest(q)
    if not q then return end
    if q.zone and q.x and q.y and not q.inside then
        if ns.SetQuestTarget then ns.SetQuestTarget(q, true) end
    elseif q.inside and ns.SetQuestInside then
        -- the dungeon entrance wears the quest icon while this quest is picked
        ns.SetQuestInside(SelectedDungeon())
        Print(q.name .. (q.handIn and ": hand it in inside the dungeon" or ": taken inside the dungeon")
            .. (SelectedDungeon() and (", navigating to " .. SelectedDungeon().name .. ".") or "."))
    elseif (state.questTarget or state.questInside) and ns.ClearQuestTarget then
        ns.ClearQuestTarget(true)
        Print(q.name .. (q.handIn and ": hand-in place unknown" or ": giver place unknown")
            .. (SelectedDungeon() and (", navigating to " .. SelectedDungeon().name .. ".") or "."))
    end
end

-- Select the idx-th quest of the list (wrapping is the caller's job).
local function SelectQuest(idx)
    local list = VisibleQuests()
    local q = list[idx]
    if not q then return end
    -- a newly picked quest: the arrow end is picked by itself again
    if idx ~= state.questIdx then state.questEnd = nil end
    state.questIdx = idx
    NavigateToQuest(NavSpot(q))
    -- the quest is the selection now, even when its giver place is unknown
    if state.selKind ~= "quest" then
        state.selKind = "quest"
        if ns.RefreshIfShown then ns.RefreshIfShown() end
    end
end

-- Lead the arrow to the other end of the selected quest: from the giver to
-- whoever takes it back, or back again. which: "take", "handin" or nil to flip.
local function SwitchQuestEnd(which)
    local q = VisibleQuests()[state.questIdx or 1]
    if not q then Print("No quest picked: open the Quests tab and pick one.") return end
    state.questIdx = state.questIdx or 1
    if not which then which = (QuestEnd(q) == "handin") and "take" or "handin" end
    state.questEnd = which
    local spot = NavSpot(q)
    Print(q.name .. ": " .. (which == "handin" and "where to hand it in" or "where to take it")
        .. ((spot.giver and spot.zone) and (" - " .. spot.giver) or ""))
    NavigateToQuest(spot)
    state.selKind = "quest"
    if ns.RefreshIfShown then ns.RefreshIfShown() end
end

function BossNav_SwitchQuestEnd()
    SwitchQuestEnd()
end

--------------------------------------------------------------------------
-- /bnav quest [n | next | prev | all | list]
--------------------------------------------------------------------------
local function CycleQuest(step)
    local count = #VisibleQuests()
    if count == 0 then return end
    SelectQuest((((state.questIdx or 1) + step - 1) % count) + 1)
    BossNav_RefreshMap()
end

local function PrintQuests()
    local list, cfg = VisibleQuests()
    if not cfg then Print("Pick a dungeon first (/bnav go name).") return end
    if #list == 0 then Print("No known quests for " .. cfg.name .. ".") return end
    Print(cfg.name .. " quests:")
    for i, q in ipairs(list) do
        local who, where = StartText(q)
        Print(string.format("  %d. [%d] %s - %s, %s", i, q.level, q.name, who, where))
    end
end

local function QuestCommand(rest)
    local arg = (rest or ""):lower()
    local n = tonumber(arg)
    if arg == "list" then PrintQuests() return end
    -- /bnav quest down|up|top: scroll the quest text and rewards
    local scrollStep = ({ down = 1, up = -1, top = 0 })[arg]
    if scrollStep then
        if state.tab ~= "quest" then ns.SetTab("quest") end
        ns.ScrollQuestInfo(scrollStep)
        return
    end
    -- /bnav quest show [n]: the selected (or n-th) quest's giver on the world map
    local showArg = arg:match("^show%s*(%d*)$")
    if showArg then
        ns.ShowQuestOnWorldMap(tonumber(showArg) or state.questIdx or 1)
        return
    end
    -- /bnav quest handin | take | end: which end of the quest the arrow leads to
    local endArg = ({ handin = "handin", turnin = "handin", take = "take", giver = "take", ["end"] = false })[arg]
    if endArg ~= nil then
        SwitchQuestEnd(endArg or nil)
        ns.SetTab("quest")
        return
    end
    if arg == "map" then
        local db = ns.DB()
        db.questmap = not db.questmap
        Print("Quest givers on the world map " .. (db.questmap and "on" or "off") .. ".")
        if ns.RefreshWorldMapPins then pcall(ns.RefreshWorldMapPins) end
        return
    end
    if arg == "all" then
        state.questAll = not state.questAll
        Print(state.questAll and "Quests show for every faction and class." or "Quests show for your faction and class only.")
    elseif n then
        SelectQuest(n)
    elseif arg == "next" then
        SelectQuest(math.min(#VisibleQuests(), (state.questIdx or 1) + 1))
    elseif arg == "prev" then
        SelectQuest(math.max(1, (state.questIdx or 1) - 1))
    end
    ns.SetTab("quest")
end

-- /bnav quest ...
ns.AddCommand({ "quest", "quests", "q" }, function(rest)
    if not ns.mapFrame:IsShown() then ns.mapFrame:Show() end
    QuestCommand(rest)
end, {
    "  /bnav quest [n]       Quests tab: the quests of this dungeon (outside: the one picked with /bnav go), who gives them and where",
    "  /bnav quest next|prev pick the next / previous quest (the Select Next / Previous Boss keys do it too on that tab)",
    "  /bnav quest all       show every faction's and class's quests, or only yours again",
    "  /bnav quest list      print the quest list and giver places to your chat",
    "  /bnav quest down|up|top  scroll the quest text and rewards (also keybinds)",
    "  /bnav quest show [n]  navigate to the selected (or n-th) quest's giver (in your log: where to hand it in) and show it zoomed in on the world map",
    "  /bnav quest handin    lead the arrow to where the selected quest is handed in; /bnav quest take back to its giver; /bnav quest end flips (also a keybind)",
    "  /bnav quest map       toggle the quest givers of the selected dungeon on the game's world map",
})

-- shared with the other BossNav files
ns.CycleQuest = CycleQuest
ns.SelectQuest = SelectQuest
ns.SwitchQuestEnd = SwitchQuestEnd
