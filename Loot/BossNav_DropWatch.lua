-- Watches dungeon loot and hands each drop to the drop log (BossNav_DropLog.lua).
-- Loot window: who dropped it comes from the corpse GUID (boss, rare, trash),
-- each corpse counts once, so drop chances can be worked out later.
-- Chat ("Bob won: [item]"): only items the loot lists do not have yet are
-- added, as "Unknown mob", and they do not count towards drop chances.
local ADDON, ns = ...
-- from the files loaded before this one
local BOSS_NPC               = ns.BOSS_NPC
local DROP_UNKNOWN           = ns.DROP_UNKNOWN
local ITEM_SOURCES           = ns.ITEM_SOURCES
local IsSecret               = ns.IsSecret
local ItemDropSources        = ns.ItemDropSources
local NamesMatch             = ns.NamesMatch
local NoteDropItem           = ns.NoteDropItem
local NoteDropOpened         = ns.NoteDropOpened
local Print                  = ns.Print
local state                  = ns.state

local MIN_QUALITY = 2         -- green and up; grey and white junk is not logged
local TRASH = "Trash"
local CHEST = "Chest"

local looted = {}             -- [corpse GUID] = true: already counted this session
local inWindow = {}           -- [itemID] = time: seen in your own loot window

-- Dungeon of the loot table, or nil outside dungeons
local function Dungeon()
    if not state.inInstance or not state.cfg then return nil end
    return state.cfg.dataName
end

local bossOfNpc = nil         -- [npcID] = boss name
local function BossOfNpc(npc)
    if not bossOfNpc then
        bossOfNpc = {}
        for name, ids in pairs(BOSS_NPC) do
            if type(ids) == "table" then
                for _, id in ipairs(ids) do bossOfNpc[id] = name end
            else
                bossOfNpc[ids] = name
            end
        end
    end
    return bossOfNpc[npc]
end

-- A row of the dungeon's loot list named like this mob (rares, mini-bosses)
local function RowNamed(dungeon, name)
    for _, src in ipairs(ITEM_SOURCES[dungeon] or {}) do
        if NamesMatch(src.boss, name) then return src.boss end
    end
end

-- Your target's name when it is a dead mob (and its GUID when readable)
local function DeadTarget()
    local ok, dead, name, guid = pcall(function()
        return UnitIsDead("target"), UnitName("target"), UnitGUID("target")
    end)
    if not ok or IsSecret(dead) or not dead or IsSecret(name) or type(name) ~= "string" then return nil end
    if IsSecret(guid) then guid = nil end
    return name, guid
end

-- Who dropped the loot: boss name, rare's name, "Trash", "Chest" or "Unknown mob"
local function SourceOf(dungeon, guid)
    if type(guid) == "string" then
        local kind, npc = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
        if kind == "GameObject" then return CHEST end
        if kind == "Creature" or kind == "Vehicle" then
            local boss = BossOfNpc(tonumber(npc))
            if boss then return boss end
            local name, tguid = DeadTarget()
            if name and tguid == guid then return RowNamed(dungeon, name) or TRASH end
            return TRASH
        end
    end
    -- GUID hidden: the dead mob you have targeted is the best guess
    local name = DeadTarget()
    if name then
        return (BOSS_NPC[name] and name) or RowNamed(dungeon, name) or TRASH
    end
    return DROP_UNKNOWN
end

local function ItemID(link)
    if type(link) ~= "string" or IsSecret(link) then return nil end
    return tonumber(link:match("|Hitem:(%d+)"))
end

local function LinkName(link)
    return link:match("|h%[(.-)%]|h")
end

-- Worth logging: green and up, or already in this dungeon's loot list
local function Wanted(dungeon, id, quality)
    if type(quality) == "number" and not IsSecret(quality) and quality >= MIN_QUALITY then return true end
    for _, p in ipairs(ItemDropSources(id) or {}) do
        if p.dungeon == dungeon then return true end
    end
    return false
end

local function SayNew(link, source, dungeon)
    Print("new drop added to the loot list: " .. link .. " - " .. source .. ", " .. dungeon)
end

-- The GUIDs a loot slot came from (several when loot of many corpses is merged)
local function SlotSources(slot)
    local ok, r = pcall(function() return { GetLootSourceInfo(slot) } end)
    local guids = {}
    if ok and r then
        for i = 1, #r, 2 do
            if not IsSecret(r[i]) and type(r[i]) == "string" then guids[#guids + 1] = r[i] end
        end
    end
    if #guids == 0 then guids[1] = false end   -- unknown corpse
    return guids
end

local function OnLootOpened()
    local dungeon = Dungeon()
    if not dungeon then return end
    local ok, n = pcall(GetNumLootItems)
    if not ok or type(n) ~= "number" or IsSecret(n) then return end
    local counted = {}   -- [guid] = true: counted during this window
    local window = "window" .. tostring(GetTime())
    for slot = 1, n do
        local link = GetLootSlotLink(slot)
        local id = ItemID(link)
        if id then
            inWindow[id] = GetTime()
            local q = select(5, GetLootSlotInfo(slot))
            if Wanted(dungeon, id, q) then
                for _, guid in ipairs(SlotSources(slot)) do
                    local key = guid or window
                    if not looted[key] or counted[key] then
                        local source = SourceOf(dungeon, guid or nil)
                        if not counted[key] then
                            counted[key] = true
                            NoteDropOpened(dungeon, source)
                        end
                        if NoteDropItem(dungeon, source, id, LinkName(link)) then SayNew(link, source, dungeon) end
                    end
                end
            end
        end
    end
    -- corpses with nothing worth logging still count as looted
    for slot = 1, n do
        for _, guid in ipairs(SlotSources(slot)) do
            if guid and not looted[guid] and not counted[guid] then
                counted[guid] = true
                NoteDropOpened(dungeon, SourceOf(dungeon, guid))
            end
        end
    end
    for key in pairs(counted) do looted[key] = true end
end

-- Quality from the link colour (old "|cff0070dd" or modern "|cnIQ3:")
local LINK_QUALITY = { ["9d9d9d"] = 0, ["ffffff"] = 1, ["1eff00"] = 2, ["0070dd"] = 3, ["a335ee"] = 4, ["ff8000"] = 5 }
local function LinkQuality(link)
    local named = link:match("|cnIQ(%d+):")
    if named then return tonumber(named) end
    local hex = link:match("|c%x%x(%x%x%x%x%x%x)|Hitem")
    return hex and LINK_QUALITY[hex:lower()]
end

-- Any loot chat line inside a dungeon: adds items the loot lists lack
local function OnDropChat(msg)
    local dungeon = Dungeon()
    if not dungeon or type(msg) ~= "string" or IsSecret(msg) then return end
    local link = msg:match("|c[^|]*|Hitem:.-|h%[.-%]|h|r") or msg:match("|Hitem:.-|h%[.-%]|h")
    local id = ItemID(link)
    if not id then return end
    if inWindow[id] and GetTime() - inWindow[id] < 300 then return end   -- logged from your loot window
    local q = LinkQuality(link)
    if q == nil or q < MIN_QUALITY then return end
    for _, p in ipairs(ItemDropSources(id) or {}) do
        if p.dungeon == dungeon then return end   -- already listed for this dungeon
    end
    if NoteDropItem(dungeon, DROP_UNKNOWN, id, LinkName(link), false) then SayNew(link, DROP_UNKNOWN, dungeon) end
end

-- shared with the other BossNav files
ns.OnLootOpened = OnLootOpened
ns.OnDropChat = OnDropChat
