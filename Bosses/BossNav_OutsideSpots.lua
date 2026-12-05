-- Outside spots: a boss row with outside = true and zone, x, y (BossNav_Data.lua)
-- stands in the open world near the dungeon, e.g. the Maraudon Khan spirits in
-- the caves before the portal. Picking it in the Bosses column while you are
-- outside points the arrow at it, the same way as a quest giver.
local ADDON, ns = ...

-- b: a boss row. True when the arrow now leads to it.
local function LeadToOutsideSpot(b)
    if not (b and b.outside and b.zone and b.x and b.y and ns.SetQuestTarget) then return false end
    ns.SetQuestTarget({ id = "spot:" .. b[1], giver = b.spot or b[1], name = b.extra or b[1],
        zone = b.zone, x = b.x, y = b.y }, true)
    return true
end

-- shared with the other BossNav files
ns.LeadToOutsideSpot = LeadToOutsideSpot
