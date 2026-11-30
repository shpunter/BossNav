-- Dungeon drops that come with a random bonus, like "Archaedic Stone of the
-- Eagle". The game only knows the plain item until one drops, so the item
-- card shows base stats; this list lets the card say the bonus is missing.
-- Taken from the cmangos classic database (item_template.RandomProperty),
-- only the items in BossNav_ItemData.lua. Forever may have changed some.
local ADDON, ns = ...

local RANDOM = {}
for _, id in ipairs({
    862, 9387, 9388, 9389, 9390, 9409, 9410, 9428, 9455, 9461, 9640,
    10777, 10783, 10784, 10785, 10786, 10787, 10788, 10795, 10796, 10800, 10828,
    11118, 11764, 11765, 11766, 11767, 11934, 11945, 11946,
    12527, 12926, 12952, 12953, 12960, 13258, 13386, 13387, 13409,
    18295, 18319, 18382, 18529, 18684, 19921, 22225,
}) do RANDOM[id] = true end

local function HasRandomBonus(id)
    return RANDOM[id] == true
end

-- shared with the other BossNav files
ns.ItemHasRandomBonus = HasRandomBonus
