-- Finds the game's frames that show group members: the party portrait frames
-- and the raid-style party / raid blocks, and the name text and portrait on them.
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

-- the name text of a party portrait frame or a raid-style block;
-- i: the party frame's number
local function GroupFrameName(frame, i)
    local n = frame.name or frame.Name
    if not n and i then n = _G["PartyMemberFrame" .. i .. "Name"] end
    if type(n) == "table" and n.GetObjectType then return n end
    return nil
end

-- the round picture of a party portrait frame; nil on a raid-style block
local function GroupFramePortrait(frame, i)
    local p = frame.Portrait or frame.portrait
    if not p and i then p = _G["PartyMemberFrame" .. i .. "Portrait"] end
    if type(p) == "table" and p.GetDrawLayer then return p end
    return nil
end

-- shared with the other BossNav files
ns.EachBlock = EachBlock
ns.EachPartyFrame = EachPartyFrame
ns.GroupFrameName = GroupFrameName
ns.GroupFramePortrait = GroupFramePortrait
ns.VisitBlock = VisitBlock
