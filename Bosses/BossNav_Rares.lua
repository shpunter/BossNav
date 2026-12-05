-- Rares in the boss list.
--
-- A boss row with rare = true (BossNav_Data.lua) is a rare mob: it is listed
-- with the bosses and tagged "(rare)", but it may not spawn, so it is left out
-- of the "Killed n/m" counts and the arrow never leads to it on its own.
local ADDON, ns = ...

local RARE_TAG = " |cffc0c0ff(rare)|r"

-- killed, total over the bosses of list that are not rares
local function CountKills(list, killed)
    local n, total = 0, 0
    for _, b in ipairs(list) do
        if not b.rare then
            total = total + 1
            if killed[b[1]] then n = n + 1 end
        end
    end
    return n, total
end

-- shared with the other BossNav files
ns.CountKills = CountKills
ns.RARE_TAG = RARE_TAG
