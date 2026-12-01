-- Editing the map data in game: dungeon entrances, boss pins, your own
-- waypoint dots, added bosses and kill marks (/bnav entrance, markboss,
-- mark, undo, clear, restore, addboss, delboss, kill, reset). Pins and
-- dots are saved per dungeon and put back on load (ApplySavedBossPins).
local ADDON, ns = ...
-- from the files loaded before this one
local AddBoss                = ns.AddBoss
local ClearProgress          = ns.ClearProgress
local DB                     = ns.DB
local DUNGEONS               = ns.DUNGEONS
local EditableWaypoints      = ns.EditableWaypoints
local MapName                = ns.MapName
local PlayerMapID            = ns.PlayerMapID
local PlayerPos              = ns.PlayerPos
local Print                  = ns.Print
local RefreshIfShown         = ns.RefreshIfShown
local RemoveBoss             = ns.RemoveBoss
local SaveEntrance           = ns.SaveEntrance
local SelectedBoss           = ns.SelectedBoss
local SelectedDungeon        = ns.SelectedDungeon
local state                  = ns.state
local TouchProgress          = ns.TouchProgress

-- /bnav entrance [X Y]: record the chosen dungeon's entrance at your feet, or
-- at X% across, Y% down the zone map you are on.
local function MarkEntranceHere(args)
    local entry = SelectedDungeon()
    if not entry then Print("Pick a dungeon first (/bnav go).") return end
    local mapID = PlayerMapID()
    if not mapID then Print("The client reports no map for your position here.") return end
    local px, py
    local tx, ty = (args or ""):match("^(%d+%.?%d*)%s+(%d+%.?%d*)")
    if tx and ty then
        px, py = tonumber(tx) / 100, tonumber(ty) / 100
        if px < 0 or px > 1 or py < 0 or py > 1 then Print("Coordinates are percent values 0-100.") return end
    else
        px, py = PlayerPos(mapID)
        if not px then Print("Your position is hidden here. Use |cffffd100/bnav entrance 42 71|r (percent across, percent down).") return end
    end
    local zoneName = MapName(mapID) or GetRealZoneText()
    SaveEntrance(entry, mapID, px * 100, py * 100, zoneName)
    Print(string.format("Entrance of %s recorded: %s %.1f, %.1f.", entry.name, tostring(zoneName), px * 100, py * 100))
    RefreshIfShown()
    if ns.RefreshWorldMapPins then pcall(ns.RefreshWorldMapPins) end
    pcall(BossNav_UpdateLive, true)
end

function BossNav_MarkWaypoint(note)
    local cfg, boss = state.cfg, SelectedBoss()
    if not cfg or not boss then Print("Select a boss first (/bnav boss).") return end
    local mapID = PlayerMapID()
    local px, py = PlayerPos(mapID)
    -- Typed coordinates: "/bnav mark 45 60 note" places a dot at 45% across, 60% down.
    if type(note) == "string" then
        local tx, ty, restNote = note:match("^(%d+%.?%d*)%s+(%d+%.?%d*)%s*(.-)$")
        if tx and ty then
            px, py = tonumber(tx) / 100, tonumber(ty) / 100
            note = restNote
            if px < 0 or px > 1 or py < 0 or py > 1 then Print("Coordinates are percent values 0-100.") return end
        end
    end
    if not px then
        Print("This client hides your position in dungeons. Place a dot by map percent instead, e.g. |cffffd100/bnav mark 45 60 bridge|r (45% across, 60% down).")
        return
    end
    local list = EditableWaypoints(cfg, boss)
    local hasNote = type(note) == "string" and note ~= ""
    list[#list + 1] = { x = px * 100, y = py * 100, mapID = mapID,
        floor = state.autoFloor or state.shownFloor or cfg.floors[1], note = hasNote and note or nil }
    Print(string.format("Waypoint %d saved for %s%s.", #list, boss[1], hasNote and (": " .. note) or ""))
    RefreshIfShown()
end

local function MarkBossHere(args)
    local cfg, boss = state.cfg, SelectedBoss()
    if not cfg or not boss then Print("Select a boss first (/bnav boss).") return end
    local tx, ty = (args or ""):match("^(%d+%.?%d*)%s+(%d+%.?%d*)")
    if tx and ty then
        boss[2], boss[3] = tonumber(tx), tonumber(ty)
        boss[4] = state.shownFloor or cfg.floors[1]
        local db = DB()
        db.bossPins = db.bossPins or {}
        db.bossPins[cfg.key] = db.bossPins[cfg.key] or {}
        db.bossPins[cfg.key][boss[1]] = { x = boss[2], y = boss[3], floor = boss[4] }
        Print(string.format("Pin for %s placed at %.0f%% across, %.0f%% down.", boss[1], boss[2], boss[3]))
        RefreshIfShown()
        return
    end
    local px, py = PlayerPos(PlayerMapID())
    if not px then
        Print("This client hides your position in dungeons. Use |cffffd100/bnav markboss 45 60|r (percent across, percent down) to place the pin by hand.")
        return
    end
    boss[2], boss[3] = px * 100, py * 100
    boss[4] = state.autoFloor or state.shownFloor or cfg.floors[1]
    local db = DB()
    db.bossPins = db.bossPins or {}
    db.bossPins[cfg.key] = db.bossPins[cfg.key] or {}
    db.bossPins[cfg.key][boss[1]] = { x = boss[2], y = boss[3], floor = boss[4] }
    Print(string.format("Pin for %s set to your position (%.1f, %.1f).", boss[1], boss[2], boss[3]))
    RefreshIfShown()
end

-- Apply boss pins the player recorded with /bnav markboss (saved variables)
local function ApplySavedBossPins()
    local saved = DB().bossPins
    if not saved then return end
    for _, cfg in ipairs(DUNGEONS) do
        local pins = saved[cfg.key]
        if pins then
            for _, b in ipairs(cfg.bosses) do
                local p = pins[b[1]]
                if p then b[2], b[3], b[4] = p.x, p.y, p.floor or b[4] end
            end
        end
    end
end

--------------------------------------------------------------------------
-- /bnav words for the above (their help lines are in BossNav_Commands.lua)
--------------------------------------------------------------------------
local AddCommand = ns.AddCommand

AddCommand("entrance", MarkEntranceHere)

AddCommand("kill", function()
    local boss = SelectedBoss()
    if not boss then return end
    state.killed[boss[1]] = (not state.killed[boss[1]]) or nil
    Print(boss[1] .. (state.killed[boss[1]] and " marked [DEAD]." or " marked alive."))
    TouchProgress()
    RefreshIfShown()
    pcall(BossNav_UpdateLive, true)
end)

AddCommand("reset", function()
    ClearProgress(state.cfg)
    Print("Kill marks cleared.")
    RefreshIfShown()
end)

AddCommand("mark", function(rest) BossNav_MarkWaypoint(rest) end)
AddCommand("markboss", MarkBossHere)

AddCommand("addboss", function(rest)
    local cfg = state.cfg
    if not cfg then Print("Enter a known dungeon first.") return end
    local name, tx, ty = rest:match("^(.-)%s+(%d+%.?%d*)%s+(%d+%.?%d*)%s*$")
    name = name or rest
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then Print("Usage: /bnav addboss Boss Name [X Y]") return end
    local x, y = tonumber(tx), tonumber(ty)
    local floor = (x and y) and (state.shownFloor or cfg.floors[1]) or nil
    if not AddBoss(cfg, name, x, y, floor) then Print(name .. " is already in the list.") end
end)

AddCommand("delboss", function(rest)
    local cfg = state.cfg
    if not cfg then Print("Enter a known dungeon first.") return end
    local name = (rest ~= "" and rest) or (SelectedBoss() and SelectedBoss()[1])
    if not name then Print("Usage: /bnav delboss [Boss Name]") return end
    if RemoveBoss(cfg, name) then
        Print(name .. " removed.")
    else
        Print(name .. " is a built-in boss or not in the list; only added bosses can be removed.")
    end
end)

-- /bnav undo | clear | restore: the selected boss's waypoints
AddCommand({ "undo", "clear", "restore" }, function(_, cmd)
    local cfg, boss = state.cfg, SelectedBoss()
    if not (cfg and boss) then
        Print("Select a boss first (/bnav boss).")
        return
    end
    if cmd == "restore" then
        if DB().routes[cfg.key] then DB().routes[cfg.key][boss[1]] = nil end
        Print("Built-in trail restored for " .. boss[1] .. ".")
        RefreshIfShown()
        return
    end
    local wps = EditableWaypoints(cfg, boss)
    if #wps == 0 then
        Print("No waypoints for this boss.")
    elseif cmd == "undo" then
        table.remove(wps)
        Print("Last waypoint removed for " .. boss[1] .. ".")
        RefreshIfShown()
    else
        for i = #wps, 1, -1 do wps[i] = nil end
        Print("Waypoints cleared for " .. boss[1] .. ". /bnav restore brings the built-in trail back.")
        RefreshIfShown()
    end
end)

-- shared with the other BossNav files
ns.ApplySavedBossPins = ApplySavedBossPins
