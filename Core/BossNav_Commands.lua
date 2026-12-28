-- Keybind actions, the /bnav slash command and its help. Map editing
-- commands are in BossNav_MapEdits.lua, /bnav pos in BossNav_Diagnostics.lua;
-- feature commands are registered by their own files (ns.AddCommand).
local ADDON, ns = ...
-- from the files loaded before this one
local ClearTravelTarget      = ns.ClearTravelTarget
local CurrentFloor           = ns.CurrentFloor
local DB                     = ns.DB
local FloorName              = ns.FloorName
local mapFrame               = ns.mapFrame
local NextTab                = ns.NextTab
local Norm                   = ns.Norm
local Print                  = ns.Print
local RefreshIfShown         = ns.RefreshIfShown
local SetTab                 = ns.SetTab
local state                  = ns.state
local TouchProgress          = ns.TouchProgress
local TRAVEL                 = ns.TRAVEL
local TravelMode             = ns.TravelMode
local UpdateHUDVisibility    = ns.UpdateHUDVisibility
local UpdateZone             = ns.UpdateZone
local ZONE_INDEX             = ns.ZONE_INDEX

--------------------------------------------------------------------------
-- Public actions (keybinds + slash)
--------------------------------------------------------------------------
function BossNav_ToggleMap()
    if mapFrame:IsShown() then
        mapFrame:Hide()
    else
        mapFrame:Show()
        BossNav_RefreshMap()
    end
end

function BossNav_SelectBoss(idx)
    -- outside: the Bosses column lists the picked dungeon's bosses
    if TravelMode() then ns.SelectPreviewBoss(idx) return end
    local cfg = state.cfg
    if not cfg or not cfg.bosses[idx] then return end
    state.bossIdx = idx
    if ns.PickItemBoss then ns.PickItemBoss(cfg, cfg.bosses[idx][1]) end
    state.floorOverride = nil
    TouchProgress()
    local b = cfg.bosses[idx]
    Print(string.format("Target: |cffffd100%s|r%s", b[1],
        state.killed[b[1]] and " |cff888888[DEAD]|r" or ""))
    RefreshIfShown()
    pcall(BossNav_UpdateLive, true)
end

-- Inside a dungeon: the next / previous boss, or the Trash row after the last
-- one (it only filters the Items column; the arrow keeps its boss).
local function StepInsideBoss(step)
    local cfg = state.cfg
    if not cfg then Print("No boss data for this zone.") return end
    local nxt = ns.StepBossColumn(cfg, state.bossIdx, step)
    if nxt == "trash" then
        ns.PickTrash(cfg)
        RefreshIfShown()
    elseif nxt then
        BossNav_SelectBoss(nxt)
    end
end

-- The next / previous keys walk the dungeon selector while you are outside,
-- or that dungeon's boss list while the Bosses column has the focus. On the Quests tab they walk
-- the quest list instead, on the Items tab the item list.
function BossNav_CycleBoss()
    if state.tab == "quest" and mapFrame:IsShown() then ns.CycleQuest(1) return end
    if state.tab == "item" and mapFrame:IsShown() then ns.CycleItem(1) return end
    if TravelMode() then
        if state.tab == "boss" and mapFrame:IsShown() and ns.CyclePreviewBoss(1) then return end
        BossNav_CycleDungeon(1)
        return
    end
    StepInsideBoss(1)
end
BossNav_NextStep = BossNav_CycleBoss

function BossNav_PrevBoss()
    if state.tab == "quest" and mapFrame:IsShown() then ns.CycleQuest(-1) return end
    if state.tab == "item" and mapFrame:IsShown() then ns.CycleItem(-1) return end
    if TravelMode() then
        if state.tab == "boss" and mapFrame:IsShown() and ns.CyclePreviewBoss(-1) then return end
        BossNav_CycleDungeon(-1)
        return
    end
    StepInsideBoss(-1)
end
BossNav_PrevStep = BossNav_PrevBoss

-- The Scroll Down / Up keys: page the item list on the Items tab, else scroll
-- the quest text while it is open.
function BossNav_ScrollQuest(step)
    if state.tab == "item" and mapFrame:IsShown() then
        ns.PageItems(step)
    else
        ns.ScrollOpenQuest(step)
    end
end

-- /bnav go [n | name | off]: pick the dungeon to walk to (outside only).
local function GoCommand(rest)
    if state.testMode then
        state.testMode = false
        UpdateZone()
    end
    if not TravelMode() then Print("You are inside a dungeon; the selector works outside.") return end
    local arg = (rest or ""):lower()
    if arg == "off" or arg == "none" or arg == "clear" then
        ClearTravelTarget()
        return
    end
    if arg == "" then BossNav_CycleDungeon(1) return end
    if arg == "up" or arg == "down" then
        -- scroll the selector a page without changing the pick
        if not mapFrame:IsShown() then mapFrame:Show() end
        ns.TravelScrollBy((arg == "up" and -1 or 1) * (ns.MAX_ROWS - 1))
        return
    end
    -- /bnav go show [n]: the selected (or n-th) dungeon's entrance on the world map
    local showArg = arg:match("^show%s*(%d*)$")
    if showArg then
        local row = tonumber(showArg)
        local idx = state.travelIdx
        if row then idx = ns.VisibleDungeons()[row] end
        if row and not idx then Print("No dungeon number " .. row .. " in the list.") return end
        if not idx then Print("Pick a dungeon first (/bnav go).") return end
        ns.ShowDungeonOnWorldMap(idx)
        return
    end
    local n = tonumber(arg)
    if n then
        -- the n-th row of the list as shown
        local idx = ns.VisibleDungeons()[n]
        if idx then BossNav_SelectDungeon(idx) else Print("No dungeon number " .. n .. " in the list.") end
        return
    end
    for i, e in ipairs(TRAVEL) do
        if e.name:lower():find(arg, 1, true) then BossNav_SelectDungeon(i) return end
    end
    Print("No dungeon matching '" .. rest .. "'.")
end


function BossNav_NextFloor()
    local cfg = state.cfg
    if not cfg or #cfg.floors < 2 then Print("This map has a single floor.") return end
    local cur = state.shownFloor or CurrentFloor(cfg)
    local pos = 1
    for i, f in ipairs(cfg.floors) do if f == cur then pos = i end end
    state.floorOverride = cfg.floors[(pos % #cfg.floors) + 1]
    Print("Map floor: " .. FloorName(cfg, state.floorOverride))
    if not mapFrame:IsShown() then mapFrame:Show() end
    BossNav_RefreshMap()
end

-- Switch Section key (Dungeons / Quests / Profs) and Switch View key
-- (focus the Dungeons / Bosses / Items column), see BossNav_Tabs.lua
function BossNav_ToggleTab()
    NextTab()
end

function BossNav_NextView()
    ns.NextView()
end

function BossNav_ToggleHUD()
    DB().hud = not DB().hud
    Print("Direction HUD " .. (DB().hud and "on" or "off") .. ".")
    UpdateHUDVisibility()
end


--------------------------------------------------------------------------
-- Core /bnav commands: map, bosses, floors, waypoints. Feature commands
-- (quests, items, plates...) are registered by their own files
-- with ns.AddCommand.
--------------------------------------------------------------------------
local AddCommand = ns.AddCommand

-- printed before the feature files' help lines
local CORE_HELP = {
    "  /bnav                 toggle the dungeon map (Esc closes it); outside a dungeon it shows the dungeon selector",
    "  /bnav go [n|name|off] outside: pick the dungeon to walk to (HUD arrow, yards, minimap pin to its entrance)",
    "  /bnav go up | down    scroll the dungeon list a page (the mouse wheel over the list scrolls it too)",
    "  /bnav go show [n]     pick the selected (or n-th) dungeon and show its entrance zoomed in on the world map",
    "  /bnav entrance [X Y]  outside: record the chosen dungeon's entrance at your feet (or X% across, Y% down the zone map)",
    "  /bnav boss [n|name]   select next boss, or boss number / name (outside: same as /bnav go)",
    "  /bnav prev            select previous boss",
    "  /bnav floor [n]       switch map floor (multi-floor dungeons)",
    "  /bnav kill            toggle [DEAD] on the selected boss",
    "  /bnav reset           clear all [DEAD] marks",
    "  /bnav mark X Y [note] add a numbered dot at X% across, Y% down the map",
    "  /bnav undo | clear    remove the last / all dots of this boss",
    "  /bnav restore         bring back the built-in trail of this boss",
    "  /bnav markboss X Y    place the selected boss pin at X% across, Y% down",
    "  /bnav addboss Name [X Y]  add a boss missing from the list (kills add them automatically)",
    "  /bnav delboss [Name]  remove an added boss",
    "  /bnav hud             toggle the top-screen boss bar",
    "  /bnav tab              next section: Dungeons / Quests / Profs (the Switch Section key)",
    "  /bnav tab view         Dungeons: focus the next column, Dungeons / Bosses / Items (the Switch Column key);",
    "                         the Select Next / Previous Boss keys walk the focused column",
    "  /bnav tab [travel|boss|item|quest|prof|n] open that column or section; a number n picks row n on the Quests or Profs tab",
    "  /bnav pos             print map diagnostics",
    "  /bnav test            preview Wailing Caverns anywhere",
}

local function ShowHelp()
    Print("Commands:")
    for _, line in ipairs(CORE_HELP) do Print(line) end
    for _, line in ipairs(ns.CommandHelp()) do Print(line) end
    Print("Keybinds: Esc > Key Bindings > BossNav")
end

AddCommand({ "go", "travel", "dungeon" }, GoCommand)

-- /bnav boss [n|name]: outside it picks a dungeon like /bnav go
AddCommand({ "boss", "next" }, function(rest)
    if TravelMode() then GoCommand(rest) return end
    local cfg = state.cfg
    if rest == "" or not cfg then BossNav_CycleBoss() return end
    local n = tonumber(rest)
    if n then BossNav_SelectBoss(n) return end
    local needle = rest:lower()
    for i, b in ipairs(cfg.bosses) do
        if b[1]:lower():find(needle, 1, true) then BossNav_SelectBoss(i) return end
    end
    Print("No boss matching '" .. rest .. "'.")
end)

AddCommand("prev", function() BossNav_PrevBoss() end)

AddCommand("floor", function(rest)
    local n = tonumber(rest)
    if n and state.cfg then
        state.floorOverride = n
        if not mapFrame:IsShown() then mapFrame:Show() end
        BossNav_RefreshMap()
    else
        BossNav_NextFloor()
    end
end)


AddCommand("hud", function() BossNav_ToggleHUD() end)

-- /bnav tab [name | n | view]
local TAB_WORDS = {
    prof = "prof", profs = "prof", quest = "quest", quests = "quest",
    travel = "travel", dungeon = "travel", dungeons = "travel",
    boss = "boss", bosses = "boss", item = "item", items = "item",
}
AddCommand("tab", function(rest)
    local n = tonumber(rest)
    local which = rest:lower()
    if n then
        if state.tab == "prof" then
            state.profIdx = n
            SetTab("prof")
        elseif state.tab == "quest" then
            ns.SelectQuest(n)
            SetTab("quest")
        else
            Print("Numbers pick a row on the Quests or Profs tab.")
        end
    elseif TAB_WORDS[which] then
        SetTab(TAB_WORDS[which])
    elseif which == "view" then
        BossNav_NextView()
    else
        BossNav_ToggleTab()
    end
end)


AddCommand("test", function()
    state.testMode = true
    state.cfg = ZONE_INDEX[Norm("Wailing Caverns")]
    state.zoneName = "Wailing Caverns (preview)"
    state.bossIdx = 1
    state.killed = {}
    state.floorOverride = nil
    state.autoFloor = nil
    UpdateHUDVisibility()
    mapFrame:Show()
    BossNav_RefreshMap()
end)

SLASH_BOSSNAV1 = "/bnav"
SlashCmdList["BOSSNAV"] = function(msg)
    local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    rest = rest or ""
    if cmd == "" then BossNav_ToggleMap() return end
    local run = ns.FindCommand(cmd)
    if run then run(rest, cmd) else ShowHelp() end
end
