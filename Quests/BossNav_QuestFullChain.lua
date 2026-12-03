-- The whole chain a quest is part of, first step to last: the quests before
-- it and the ones it leads to. Shown as the "Quest Chain" part of the quest
-- page (BossNav_QuestInfo.lua), one entry per step with who gives it, where,
-- who takes it back and whether you have done it.
local ADDON, ns = ...
-- from the files loaded before this one
local CHAIN_ENDS             = ns.QUEST_CHAIN_ENDS
local ChainFor               = ns.QuestChainFor
local PlayerFaction          = ns.PlayerFaction
local QuestStatus            = ns.QuestStatus
local StartText              = ns.QuestStartText
local TurninText             = ns.QuestTurninText

local function Has(rows, id)
    for _, r in ipairs(rows) do if r.id == id then return true end end
    return false
end

-- The steps of the longest chain with q in it (your faction's), the quest
-- the chain ends in last; nil when q is in no chain.
local function FullChain(q)
    local ends = {}
    if ChainFor(q) then ends[#ends + 1] = q end
    if q.chainOf then ends[#ends + 1] = q.chainOf end
    for _, e in ipairs(CHAIN_ENDS[q.id] or {}) do ends[#ends + 1] = e end
    -- a step both sides share leads to an Alliance and a Horde quest: keep
    -- yours (both when the client will not say)
    local f = PlayerFaction()
    f = f and f:sub(1, 1)
    local best
    for _, e in ipairs(ends) do
        local steps = ChainFor(e)
        local yours = e.id == q.id or not f or e.faction == "B" or e.faction == f
        if yours and steps and (e.id == q.id or Has(steps, q.id)) and (not best or #steps > #ChainFor(best)) then
            best = e
        end
    end
    if not best then return nil end
    local rows = {}
    for i, step in ipairs(ChainFor(best)) do rows[i] = step end
    rows[#rows + 1] = best
    return rows
end

local DONE = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t"
local GREY = "|cff6b5a3e%s|r"

-- The chain as text, one entry per step, the shown quest marked; then
-- which step q is and how many there are.
local function ChainLines(q)
    local rows = FullChain(q)
    if not rows then return nil end
    local lines, step = {}, 0
    for i, r in ipairs(rows) do
        if r.id == q.id then step = i end
        local status = QuestStatus(r)
        local mark = (r.id == q.id) and "|cff000000>|r " or "   "
        local name = string.format("%d. [%d] %s", i, r.level or 0, r.name or ("quest " .. r.id))
        if r.id == q.id then name = "|cff000000" .. name .. "|r" end
        if status == "done" then
            name = name .. "  " .. DONE .. GREY:format(" done")
        elseif status == "active" then
            name = name .. "  |cff0b6e00in your quest log|r"
        end
        local who, where = StartText(r)
        lines[#lines + 1] = mark .. name
            .. "\n      " .. GREY:format("Take from") .. "  " .. who .. "  |cff033a03" .. where .. "|r"
            .. "\n      " .. GREY:format("Hand in to") .. "  " .. TurninText(r)
    end
    return lines, step, #rows
end

-- shared with the other BossNav files
ns.QuestChainLines = ChainLines
ns.QuestFullChain = FullChain
