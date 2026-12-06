-- The general Items list (no boss picked) shows each item once per dungeon.
-- An item that several sources drop (the four dragons of the Sunken Temple)
-- becomes one entry: the sources joined, "Dreamscythe, Weaver, Hazzas", and
-- the best drop chance among them. A boss counts before trash or rares.
local ADDON, ns = ...

-- list: entries { id, boss, dungeon, chance, logged, extra } in display
-- order. Returns a new list, each item once, kept at its first place.
local function MergeSameItems(list)
    local out, byKey = {}, {}
    for _, e in ipairs(list) do
        local key = e.dungeon .. "|" .. e.id
        local m = byKey[key]
        if not m then
            m = {
                id = e.id, dungeon = e.dungeon, extra = e.extra,
                chance = e.chance, logged = e.logged,
                bosses = { e.boss }, seen = { [e.boss] = true },
            }
            byKey[key] = m
            out[#out + 1] = m
        else
            if not m.seen[e.boss] then
                m.seen[e.boss] = true
                m.bosses[#m.bosses + 1] = e.boss
            end
            if not e.extra then m.extra = nil end
            if (e.chance or 0) > (m.chance or 0) then
                m.chance, m.logged = e.chance, e.logged
            end
        end
    end
    for _, m in ipairs(out) do
        m.boss = table.concat(m.bosses, ", ")
        m.bosses, m.seen = nil, nil
    end
    return out
end

-- shared with the other BossNav files
ns.MergeSameItems = MergeSameItems
