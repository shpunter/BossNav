-- Finds the game's frames that show group members: the party portrait frames
-- and the raid-style party / raid blocks.
local ADDON, ns = ...
-- from the files loaded before this one
local Forbidden              = ns.ClassForbidden
local Plain                  = ns.PlainValue

-- fn(frame, unit, i) for each party portrait frame, under every name the game has used
local function EachPartyFrame(fn)
    for i = 1, 4 do
        local frame = _G["PartyMemberFrame" .. i] or (_G.PartyFrame and _G.PartyFrame["MemberFrame" .. i])
        fn(frame, "party" .. i, i)
    end
end

-- fn(frame, unit) for one raid-style block or nameplate, unless the game keeps
-- it to itself. unit is nil when the block shows nobody.
local function VisitBlock(uf, fn)
    if type(uf) ~= "table" or Forbidden(uf) then return end
    fn(uf, Plain(uf.displayedUnit) or Plain(uf.unit))
end

local BLOCKS = {}   -- names of every raid-style block
for i = 1, 5 do BLOCKS[#BLOCKS + 1] = "CompactPartyFrameMember" .. i end
for i = 1, 40 do BLOCKS[#BLOCKS + 1] = "CompactRaidFrame" .. i end
for g = 1, 8 do
    for m = 1, 5 do BLOCKS[#BLOCKS + 1] = "CompactRaidGroup" .. g .. "Member" .. m end
end

-- fn(frame, unit) for every raid-style block
local function EachBlock(fn)
    for _, name in ipairs(BLOCKS) do VisitBlock(_G[name], fn) end
end

-- shared with the other BossNav files
ns.EachBlock = EachBlock
ns.EachPartyFrame = EachPartyFrame
ns.VisitBlock = VisitBlock
