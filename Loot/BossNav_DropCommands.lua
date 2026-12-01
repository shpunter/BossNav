-- /bnav drops: prints what the drop log (BossNav_DropLog.lua) has collected
-- for the dungeon you are in, or for a dungeon you name.
local ADDON, ns = ...
-- from the files loaded before this one
local DropLog                = ns.DropLog
local NamesMatch             = ns.NamesMatch
local Print                  = ns.Print
local state                  = ns.state

local function FindDungeon(text)
    if text and text ~= "" then
        for dungeon in pairs(DropLog()) do
            if NamesMatch(dungeon, text) or dungeon:lower():find(text:lower(), 1, true) then return dungeon end
        end
        return nil
    end
    return state.cfg and state.cfg.dataName
end

local function ItemText(s, id, n)
    local name = (s.names and s.names[id]) or ("item " .. id)
    if n == 0 then return name .. " (seen in chat)" end
    if s.opened > 0 then
        return string.format("%s %d/%d (%d%%)", name, n, s.opened, math.floor(n * 100 / s.opened + 0.5))
    end
    return name .. " x" .. n
end

local function DropsCommand(rest)
    rest = rest or ""
    local dungeon = FindDungeon(rest)
    local log = dungeon and DropLog()[dungeon]
    if not log then
        local names = {}
        for d in pairs(DropLog()) do names[#names + 1] = d end
        table.sort(names)
        Print("drop log: nothing for " .. (rest ~= "" and rest or "this place") .. ". Logged dungeons: "
            .. (#names > 0 and table.concat(names, ", ") or "none yet"))
        return
    end
    Print("drop log for " .. dungeon .. " (looted / chance so far):")
    local sources = {}
    for source in pairs(log) do sources[#sources + 1] = source end
    table.sort(sources)
    for _, source in ipairs(sources) do
        local s = log[source]
        local parts = {}
        for id, n in pairs(s.items) do parts[#parts + 1] = ItemText(s, id, n) end
        table.sort(parts)
        Print("  " .. source .. ": " .. s.opened .. " looted" .. (#parts > 0 and (" - " .. table.concat(parts, ", ")) or ""))
    end
end

ns.AddCommand({ "drops", "droplog" }, DropsCommand, {
    "  /bnav drops           what dropped in this dungeon so far, from your own looting (counts and chance)",
    "  /bnav drops <name>    the same for another dungeon, e.g. /bnav drops zul",
})
