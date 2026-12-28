-- Routing between zones: which exit of your zone leads toward the dungeon,
-- or, when flying is chosen, which flight master to use when a flight path
-- is known at both ends.
local ADDON, ns = ...
-- from the files loaded before this one
local DB                     = ns.DB
local EntranceOf             = ns.EntranceOf
local MapName                = ns.MapName
local MapWorldSize           = ns.MapWorldSize
local Norm                   = ns.Norm
local ResolveMapIDByName     = ns.ResolveMapIDByName

--------------------------------------------------------------------------
-- How you travel, chosen with the boxes under the map or /bnav route and
-- saved: "foot" walks zone to zone (roads, boats, zeppelins); "fly" takes a
-- flight master whenever a flight path is known at both ends, and walks
-- toward the next zone until one is.
--------------------------------------------------------------------------
local ROUTE_MODES = {
    { key = "foot", label = "By foot", words = "zone exits, boats and zeppelins" },
    { key = "fly",  label = "Flying",  words = "flight masters where a path is known at both ends" },
}
local ROUTE_BY_KEY = {}
for _, m in ipairs(ROUTE_MODES) do ROUTE_BY_KEY[m.key] = m end

local function RouteMode()
    local m = DB().travelBy
    return ROUTE_BY_KEY[m] and m or "fly"
end

-- Returns the mode's entry when the key is valid, nil otherwise.
local function SetRouteMode(key)
    local m = ROUTE_BY_KEY[key]
    if not m then return nil end
    DB().travelBy = key
    return m
end

--------------------------------------------------------------------------
-- Zone links: { "Zone A", ax, ay, "Zone B", bx, by, how = "...", faction = "..." }.
-- ax, ay is the crossing point as percent of zone A's map, bx, by the same
-- spot seen from zone B. The walking spots were worked out on 2026-12-12 from
-- WoW Forever's terrain (which zone each patch of ground belongs to) and the
-- walking paths of github.com/mod-playerbots; portals, the tram and elevators
-- come from the same paths. Still estimates: Timbermaw Hold, Undercity, the
-- Riverglades roads, and the boats and zeppelins. Several rows for one pair
-- of zones are different ways over; the router takes the shortest. The route
-- is re-planned in the next zone.
-- faction = "Alliance" or "Horde" marks a link only that side can use:
-- capital city gates, the tram, zeppelins and the Alliance boats.
--------------------------------------------------------------------------
local A, H = "Alliance", "Horde"
local LINKS = {
    -- Eastern Kingdoms
    { "Elwynn Forest", 31.9, 48.7, "Stormwind City", 74.5, 92.5, faction = A },
    { "Elwynn Forest", 20.2, 80.4, "Westfall", 62.4, 17.2 },
    { "Elwynn Forest", 94.2, 72.2, "Redridge Mountains", 2.4, 71.5 },
    { "Elwynn Forest", 35, 93.3, "Duskwood", 19, 21.2 },
    { "Elwynn Forest", 50.7, 89, "Duskwood", 39.1, 15.8 },
    { "Elwynn Forest", 81.7, 89.2, "Duskwood", 79.1, 15.9 },
    { "Westfall", 68.1, 50.6, "Duskwood", 7.4, 48.1 },
    { "Duskwood", 91.4, 41.1, "Deadwind Pass", 32, 35.4 },
    { "Deadwind Pass", 59.9, 40.6, "Swamp of Sorrows", 4.7, 60.3 },
    { "Swamp of Sorrows", 33.5, 68.4, "Blasted Lands", 52.2, 4.5 },
    { "Duskwood", 44.7, 87.9, "Stranglethorn Vale", 40.6, 3 },
    { "Redridge Mountains", 41.7, 6.3, "Burning Steppes", 79.2, 83.7 },
    { "Burning Steppes", 28.3, 18.8, "Searing Gorge", 34.6, 87.3, how = "through Blackrock Mountain" },
    { "Searing Gorge", 91.6, 2.2, "Loch Modan", 13.5, 89.5, how = "Stonewrought Pass gate" },
    { "Searing Gorge", 78.2, 56.6, "Badlands", 1, 63.4, how = "Kargath tunnel" },
    { "Badlands", 49.8, 6.6, "Loch Modan", 48, 82.2 },
    { "Dun Morogh", 87.3, 53, "Loch Modan", 18.3, 61.4, how = "South Gate Pass" },
    { "Dun Morogh", 85.3, 30.4, "Loch Modan", 14.7, 21.1, how = "North Gate Pass" },
    { "Dun Morogh", 53.5, 34.8, "Ironforge", 15.2, 85.6, faction = A },
    { "Ironforge", 78, 51.4, "Stormwind City", 69.6, 30.3, how = "Deeprun Tram", faction = A },
    { "Loch Modan", 25.3, 4.3, "Wetlands", 55.7, 87.8, how = "Dun Algaz" },
    { "Wetlands", 51, 7.9, "Arathi Highlands", 45.3, 93, how = "Thandol Span" },
    { "Arathi Highlands", 20.4, 29.2, "Hillsbrad Foothills", 83.3, 57.8, how = "Thoradin's Wall" },
    { "Hillsbrad Foothills", 45.9, 25.1, "Alterac Mountains", 42.4, 87.6 },
    { "Hillsbrad Foothills", 65, 3.1, "Alterac Mountains", 64.2, 62.4 },
    { "Hillsbrad Foothills", 14.3, 45.3, "Silverpine Forest", 67.7, 79.8 },
    { "Hillsbrad Foothills", 90.1, 25, "The Hinterlands", 6.3, 62.3 },
    { "Silverpine Forest", 67.6, 4.7, "Tirisfal Glades", 53.6, 76.4 },
    { "Tirisfal Glades", 63, 66, "Undercity", 63, 40, how = "Ruins of Lordaeron", faction = H },
    { "Tirisfal Glades", 84.8, 70.4, "Western Plaguelands", 28.3, 57.6, how = "the Bulwark" },
    { "Western Plaguelands", 70.2, 50.1, "Eastern Plaguelands", 8, 61.4, how = "Thondroril River bridge" },
    { "Western Plaguelands", 43.4, 87.2, "Alterac Mountains", 79.8, 33.9, how = "Chillwind Camp road" },
    -- Riverglades (WoW Forever). Guides give no coordinates for the land
    -- roads, so these spots are estimates: walking a border once saves the
    -- exact spot (BossNav_Crossings.lua), which then replaces them.
    { "Redridge Mountains", 45, 8, "Riverglades", 6, 55, how = "right fork at the signpost before the Burning Steppes gate" },
    { "Badlands", 45, 95,       "Riverglades", 40, 5, how = "road south from the Badlands" },
    -- Kalimdor
    { "Durotar", 45.6, 11.6, "Orgrimmar", 49.5, 93.3, faction = H },
    { "Durotar", 34.1, 42.2, "The Barrens", 63, 19.1 },
    { "The Barrens", 41, 58.6, "Mulgore", 65.2, 63.8 },
    { "Mulgore", 37.2, 38.1, "Thunder Bluff", 31.5, 64.3, how = "the elevators", faction = H },
    { "Mulgore", 40.9, 31.7, "Thunder Bluff", 53.2, 26.3, how = "the elevators", faction = H },
    { "The Barrens", 47.8, 4.1, "Ashenvale", 68.1, 86.8, how = "Mor'shan Rampart" },
    { "The Barrens", 34.1, 27.3, "Stonetalon Mountains", 83.6, 96.7 },
    { "The Barrens", 50.2, 78.1, "Dustwallow Marsh", 28.4, 46.5 },
    { "The Barrens", 44.1, 91.5, "Thousand Needles", 32.2, 20.4, how = "the Great Lift" },
    { "Thousand Needles", 75.4, 97.7, "Tanaris", 51.2, 20.8 },
    { "Thousand Needles", 8.3, 18.5, "Feralas", 89.8, 46.2 },
    { "Feralas", 45, 2.2, "Desolace", 42.7, 97.4 },
    { "Desolace", 54.1, 2.8, "Stonetalon Mountains", 29.6, 78.3 },
    { "Stonetalon Mountains", 80.3, 35.3, "Ashenvale", 41.2, 75.6, how = "Talondeep Path" },
    { "Ashenvale", 28.1, 14.1, "Darkshore", 43.7, 96.2 },
    { "Ashenvale", 20.6, 15.7, "Darkshore", 37.1, 97.6 },
    { "Darkshore", 33.2, 39.8,  "Teldrassil", 54.9, 96.9, how = "boat from Auberdine", faction = A },
    { "Teldrassil", 55.9, 89.7, "Darnassus", 29.1, 41.2, how = "the portal at Rut'theran", faction = A },
    { "Ashenvale", 56.1, 28.8, "Felwood", 55.3, 93 },
    { "Felwood", 65, 8,         "Winterspring", 28, 48, how = "Timbermaw Hold" },
    { "Felwood", 65, 8,         "Moonglade", 28, 55, how = "Timbermaw Hold" },
    { "Ashenvale", 95.4, 48.6, "Azshara", 10.3, 75 },
    { "Tanaris", 26.9, 51.2, "Un'Goro Crater", 70.5, 91.8 },
    { "Un'Goro Crater", 27.1, 10.9, "Silithus", 86.3, 11.9 },
    -- Boats and zeppelins (between continents)
    { "Stranglethorn Vale", 27, 77, "The Barrens", 63, 38, how = "boat Booty Bay - Ratchet" },
    { "Tanaris", 68.6, 23.0,    "Riverglades", 80.6, 54.6, how = "boat Steamwheedle Port - Powderfuse Port" },
    { "Wetlands", 5, 57,        "Dustwallow Marsh", 71, 56, how = "boat Menethil - Theramore", faction = A },
    { "Wetlands", 5, 57,        "Darkshore", 32.4, 44.1, how = "boat Menethil - Auberdine", faction = A },
    { "Durotar", 51, 12,        "Tirisfal Glades", 62, 59, how = "zeppelin Orgrimmar - Undercity", faction = H },
    { "Durotar", 51, 12,        "Stranglethorn Vale", 32, 29, how = "zeppelin Orgrimmar - Grom'gol", faction = H },
    { "Tirisfal Glades", 62, 59, "Stranglethorn Vale", 32, 29, how = "zeppelin Undercity - Grom'gol", faction = H },
}

-- Adjacency: GRAPH[zoneKey] = { { to = zoneKey, zone = "Name", x, y, tx, ty, how, faction }, ... }
-- x, y is the crossing in this zone, tx, ty where it lands you in the next.
local GRAPH = {}
local ZONE_NAME = {}
local function AddEdge(from, to, x, y, tx, ty, how, faction)
    local fk, tk = Norm(from), Norm(to)
    ZONE_NAME[fk] = from
    ZONE_NAME[tk] = to
    GRAPH[fk] = GRAPH[fk] or {}
    table.insert(GRAPH[fk], { to = tk, zone = to, x = x, y = y, tx = tx, ty = ty, how = how, faction = faction })
end
for _, l in ipairs(LINKS) do
    AddEdge(l[1], l[4], l[2], l[3], l[5], l[6], l.how, l.faction)
    AddEdge(l[4], l[1], l[5], l[6], l[2], l[3], l.how, l.faction)
end

-- A link you ride (boat, zeppelin, tram, portal) rather than walk over.
local function IsRide(edge)
    local how = edge.how or ""
    return how:find("^boat") or how:find("^zeppelin") or how:find("Tram") or how:find("portal")
end

-- The crossings out of a zone. Spots you walked over yourself
-- (BossNav_Crossings.lua saves them in DB().crossings) replace the built-in
-- guesses for that pair of zones and add borders the list above lacks.
local function EdgesFrom(key)
    local learned = DB().crossings and DB().crossings[key]
    if not learned then return GRAPH[key] or {} end
    local list = {}
    for _, e in ipairs(GRAPH[key] or {}) do
        if not learned[e.to] or IsRide(e) then list[#list + 1] = e end
    end
    for toKey, spots in pairs(learned) do
        for _, c in ipairs(spots) do
            list[#list + 1] = { to = toKey, zone = ZONE_NAME[toKey] or c.zone,
                x = c.x, y = c.y, tx = c.tx, ty = c.ty }
        end
    end
    return list
end

-- True for a zone the router knows (so a crossing into it is worth saving).
local function IsRouteZone(key)
    return key ~= nil and GRAPH[key] ~= nil
end

-- "Alliance" or "Horde", or nil when the client will not say.
local function PlayerFaction()
    local ok, f = pcall(UnitFactionGroup, "player")
    if ok and (f == "Alliance" or f == "Horde") then return f end
    return nil
end

-- Size of a zone in yards (cached). A zone the client will not measure
-- counts as an average classic zone, so it still gets a fair cost.
local DEFAULT_W, DEFAULT_H = 3500, 2330
local SIZE = {}
local function ZoneSize(key)
    local s = SIZE[key]
    if not s then
        local w, h = MapWorldSize(ResolveMapIDByName(ZONE_NAME[key] or ""))
        s = { w or DEFAULT_W, h or DEFAULT_H }
        SIZE[key] = s
    end
    return s[1], s[2]
end

-- Yards between two spots (percent of the zone's map) inside one zone.
local function Yards(key, x1, y1, x2, y2)
    local w, h = ZoneSize(key)
    local dx, dy = (x2 - x1) / 100 * w, (y2 - y1) / 100 * h
    return math.sqrt(dx * dx + dy * dy)
end

-- Yards a second on foot: turns a crossing's cost into seconds.
local FOOT_SPEED = 7

-- Extra cost of a crossing, in yards of running: waiting for and riding a
-- boat or zeppelin takes minutes, the tram about one.
local function CrossingCost(edge)
    local how = edge.how or ""
    if how:find("^boat") or how:find("^zeppelin") then return 1500 end
    if how:find("Tram") then return 500 end
    return 0
end

-- Shortest path by distance, using only links your faction can take: from
-- your spot (sx, sy percent of your zone) through the crossings to the goal
-- spot (gx, gy percent of the goal zone). Returns the list of edges to walk,
-- or nil when no road leads there, and the path's whole cost.
local function FindPath(fromKey, sx, sy, toKey, gx, gy, faction)
    if not (GRAPH[fromKey] and GRAPH[toKey]) then return nil end
    if fromKey == toKey then return {} end
    -- a node is where you stand in a zone: the start, or a crossing's far side
    local nodes = { { zone = fromKey, x = sx, y = sy, cost = 0 } }
    local best, done = nil, {}
    while true do
        local cur, ci = nil, nil
        for i, n in ipairs(nodes) do
            if not done[i] and (not cur or n.cost < cur.cost) then cur, ci = n, i end
        end
        if not cur or (best and cur.cost >= best.cost) then break end
        done[ci] = true
        if cur.zone == toKey then
            local total = cur.cost + Yards(toKey, cur.x, cur.y, gx, gy)
            if not best or total < best.cost then best = { cost = total, node = cur } end
        end
        for _, edge in ipairs(EdgesFrom(cur.zone)) do
            local allowed = not edge.faction or not faction or edge.faction == faction
            if allowed then
                local cost = cur.cost + Yards(cur.zone, cur.x, cur.y, edge.x, edge.y) + CrossingCost(edge)
                -- the same landing spot reached again: keep the cheaper way
                local found = nil
                for i, n in ipairs(nodes) do
                    if n.zone == edge.to and n.x == edge.tx and n.y == edge.ty then found = i break end
                end
                if not found then
                    nodes[#nodes + 1] = { zone = edge.to, x = edge.tx, y = edge.ty, cost = cost, prev = cur, edge = edge }
                elseif not done[found] and cost < nodes[found].cost then
                    local n = nodes[found]
                    n.cost, n.prev, n.edge = cost, cur, edge
                end
            end
        end
    end
    if not best then return nil end
    local path, n = {}, best.node
    while n.edge do
        table.insert(path, 1, n.edge)
        n = n.prev
    end
    return path, best.cost
end

--------------------------------------------------------------------------
-- Flight masters you have learned, per uiMap (modern taxi API; nil when the
-- client has none). Each: { name, x, y } with x, y as 0..1 of that map.
--------------------------------------------------------------------------
-- True when a flight master belongs to the other faction (the game lists
-- both sides; its own world map hides the enemy ones, so we do too).
local function IsEnemyNode(n, playerFaction)
    if not playerFaction then return false end
    local fac = Enum and Enum.FlightPathFaction or {}
    local horde = fac.Horde or 1
    local alliance = fac.Alliance or 2
    if n.faction == horde then return playerFaction ~= "Horde" end
    if n.faction == alliance then return playerFaction ~= "Alliance" end
    return false
end

-- Every flight master on a uiMap your faction can use: { name, x, y, known,
-- current }. known is false for one you have not discovered yet; current is
-- the one you stand at.
local function FlightNodes(mapID)
    if not (mapID and C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap) then return nil end
    local ok, nodes = pcall(C_TaxiMap.GetTaxiNodesForMap, mapID)
    if not ok or type(nodes) ~= "table" then return nil end
    local states = Enum and Enum.FlightPathState or {}
    local unreachable = states.Unreachable or 2
    local current = states.Current or 0
    local playerFaction = PlayerFaction()
    local list = {}
    for _, n in ipairs(nodes) do
        pcall(function()
            if n.position and type(n.name) == "string" and not IsEnemyNode(n, playerFaction) then
                local x, y = n.position.x, n.position.y
                if type(x) == "number" and type(y) == "number" then
                    list[#list + 1] = { name = n.name, x = x, y = y,
                        known = n.state ~= unreachable, current = n.state == current }
                end
            end
        end)
    end
    return list
end

-- Only the flight masters you have learned (used for routing).
local function KnownFlightNodes(mapID)
    local all = FlightNodes(mapID)
    if not all then return nil end
    local list = {}
    for _, n in ipairs(all) do
        if n.known then list[#list + 1] = n end
    end
    return list
end

local function NearestNode(list, fx, fy)
    local best, bestD = nil, nil
    for _, n in ipairs(list or {}) do
        local d = (n.x - (fx or 0.5)) ^ 2 + (n.y - (fy or 0.5)) ^ 2
        if not bestD or d < bestD then best, bestD = n, d end
    end
    return best
end

--------------------------------------------------------------------------
-- The next leg toward a dungeon. Returns a table:
--   mapID, fx, fy   where to go now (0..1 of that uiMap)
--   kind            "entrance" | "exit" | "flight" | "direct"
--   text            what to do there, in words
--   zonesLeft       zones still to cross after this leg
--   yardsAfter      "exit" only: yards to walk from that exit to the entrance
--   waitAfter       "exit" only: seconds for the boats and trams on the way
-- or nil when no entrance is known at all.
--------------------------------------------------------------------------
local function CurrentZoneKey(playerMapID)
    local z = Norm(GetRealZoneText())
    if z and GRAPH[z] then return z end
    local m = Norm(MapName(playerMapID))
    if m and GRAPH[m] then return m end
    return z or m
end

local function NextLeg(entry, playerMapID, px, py)
    local emap, ex, ey, where = EntranceOf(entry)
    if not ex then return nil end
    local entrance = { mapID = emap, fx = ex, fy = ey, kind = "entrance", text = "Entrance: " .. (where or "?"), zonesLeft = 0 }

    local destZone = entry.zone
    local saved = ns.SavedEntrance(entry)
    if saved and saved.zone then destZone = saved.zone end
    local destKey = Norm(destZone)
    local curKey = CurrentZoneKey(playerMapID)
    local faction = PlayerFaction()

    -- A dungeon inside the other faction's city: no road leads there for you.
    if entry.faction and faction and entry.faction ~= faction then
        entrance.kind = "direct"
        entrance.text = "Inside " .. (destZone or "an enemy city") .. ", a " .. entry.faction .. " city; straight line shown"
        return entrance
    end
    if not (destKey and curKey) or destKey == curKey then return entrance end

    -- your spot on the zone's own map (you may be standing on a city or
    -- area map inside it); the zone's middle when the client will not say
    local curMap = ResolveMapIDByName(ZONE_NAME[curKey] or "") or playerMapID
    if curMap ~= playerMapID and C_Map and C_Map.GetPlayerMapPosition then
        local ok, pos = pcall(C_Map.GetPlayerMapPosition, curMap, "player")
        local zx, zy
        if ok and pos then pcall(function() zx, zy = pos:GetXY() end) end
        if type(zx) == "number" and type(zy) == "number" then px, py = zx, zy end
    end
    local sx, sy = (px or 0.5) * 100, (py or 0.5) * 100
    local path, cost = FindPath(curKey, sx, sy, destKey, ex * 100, ey * 100, faction)
    if not path or #path == 0 then
        entrance.kind = "direct"
        entrance.text = "No road for " .. (faction or "you") .. " between " .. (ZONE_NAME[curKey] or GetRealZoneText() or "here") .. " and " .. destZone .. "; straight line shown"
        return entrance
    end

    -- Flying: a flight path learned at both ends takes you to the zone.
    local flying = RouteMode() == "fly"
    if flying then
        local here = NearestNode(KnownFlightNodes(curMap), px, py)
        local there = NearestNode(KnownFlightNodes(emap), ex, ey)
        if here and there and here.name ~= there.name then
            return { mapID = curMap, fx = here.x, fy = here.y, kind = "flight",
                text = "Flight master " .. here.name .. ": fly to " .. there.name, zonesLeft = 1 }
        end
    end

    -- On foot, or flying with no usable flight path yet: the zone exit.
    local edge = path[1]
    local how = edge.how and (" (" .. edge.how .. ")") or ""
    local rides = 0
    for _, e in ipairs(path) do rides = rides + CrossingCost(e) end
    local yardsAfter = cost - rides - Yards(curKey, sx, sy, edge.x, edge.y)
    local noFlight = flying and ", no flight path known yet" or ""
    return { mapID = curMap, fx = edge.x / 100, fy = edge.y / 100, kind = "exit",
        text = "Exit to " .. edge.zone .. how .. noFlight, zonesLeft = #path - 1,
        yardsAfter = math.max(0, yardsAfter), waitAfter = rides / FOOT_SPEED }
end

-- shared with the other BossNav files
ns.FlightNodes = FlightNodes
ns.IsRouteZone = IsRouteZone
ns.NextLeg = NextLeg
ns.PlayerFaction = PlayerFaction
ns.ROUTE_MODES = ROUTE_MODES
ns.RouteMode = RouteMode
ns.SetRouteMode = SetRouteMode
