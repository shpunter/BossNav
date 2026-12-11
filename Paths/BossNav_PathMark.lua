-- Building one path mark from where you stand. Outside it saves your real
-- position; inside a dungeon (position hidden) it saves a landmark instead:
-- the room name and the mob or NPC you have targeted.
local ADDON, ns = ...
-- from the files loaded before this one
local IsSecret               = ns.IsSecret
local PlayerMapID            = ns.PlayerMapID
local PlayerPos              = ns.PlayerPos

-- A readable string from a unit call, or nil (missing, secret or an error).
local function SafeString(fn, unit)
    local ok, v = pcall(fn, unit)
    if not ok or v == nil or IsSecret(v) or type(v) ~= "string" or v == "" then return nil end
    return v
end

-- Name and NPC ID of your target, when the game lets us read them.
-- GUID: Creature-0-<server>-<mapID>-<zoneUID>-<npcID>-<spawnUID>
local function TargetLandmark()
    local ok, exists = pcall(UnitExists, "target")
    if not ok or IsSecret(exists) or not exists then return nil end
    local name = SafeString(UnitName, "target")
    local guid = SafeString(UnitGUID, "target")
    local npc = guid and tonumber(guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
    return name, npc
end

local function TextOrNil(fn)
    local ok, v = pcall(fn)
    if ok and type(v) == "string" and v ~= "" and not IsSecret(v) then return v end
    return nil
end

-- secs: seconds since the mark before it (nil for the first mark).
local function CaptureMark(note, secs)
    note = (note and note ~= "") and note or nil
    local zone = TextOrNil(GetRealZoneText) or TextOrNil(GetZoneText)
    local sub = TextOrNil(GetSubZoneText)
    local landmark, npc = TargetLandmark()
    local mapID = PlayerMapID()
    local x, y
    if mapID then x, y = PlayerPos(mapID) end
    if x then
        return { kind = "spot", mapID = mapID, x = x, y = y, zone = zone, sub = sub,
                 landmark = landmark, npc = npc, note = note, secs = secs }
    end
    return { kind = "room", zone = zone, sub = sub, landmark = landmark, npc = npc,
             note = note, secs = secs }
end

-- One line describing a mark, for chat and the HUD.
local function MarkText(m)
    local parts = {}
    if m.kind == "spot" then
        parts[#parts + 1] = string.format("%s %.1f, %.1f", m.zone or "?", m.x * 100, m.y * 100)
        if m.sub then parts[#parts + 1] = m.sub end
    else
        parts[#parts + 1] = m.sub and ("room: " .. m.sub) or ("in " .. (m.zone or "?"))
    end
    if m.landmark then parts[#parts + 1] = "near " .. m.landmark end
    if m.secs then parts[#parts + 1] = string.format("~%d s walk", m.secs) end
    if m.note then parts[#parts + 1] = "\"" .. m.note .. "\"" end
    return table.concat(parts, ", ")
end

-- shared with the other BossNav files
ns.CaptureMark = CaptureMark
ns.MarkText = MarkText
ns.TargetLandmark = TargetLandmark
