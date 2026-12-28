-- How long the way to the target takes at your speed right now: "~4 min".
-- An estimate: distances are straight lines from crossing to crossing, so a
-- winding road takes longer, and boats and the tram count as an average wait.
local ADDON, ns = ...
-- from the files loaded before this one
local ReadCall               = ns.ReadCall

local RUN_SPEED = 7   -- yards a second on foot, when the client hides yours

-- Yards a second you cover: your running speed (mount and speed buffs
-- counted, standing still too), swimming speed in water, real speed in flight.
local function TravelSpeed()
    local current, run, _, swim = ReadCall(GetUnitSpeed, "player")
    local speed = run
    if ReadCall(UnitOnTaxi, "player") then speed = current
    elseif ReadCall(IsSwimming) then speed = swim end
    if type(speed) ~= "number" or speed <= 0 then return RUN_SPEED end
    return speed
end

-- 42 -> "45 sec", 200 -> "3 min", 3900 -> "1 h 5 min"
local function TimeText(seconds)
    if seconds < 57.5 then
        return string.format("%d sec", math.max(5, math.floor(seconds / 5 + 0.5) * 5))
    end
    local minutes = math.max(1, math.floor(seconds / 60 + 0.5))
    if minutes < 60 then return string.format("%d min", minutes) end
    return string.format("%d h %d min", math.floor(minutes / 60), minutes % 60)
end

-- The words for a leg (ns.NextLeg) whose spot is yards away; "" when no road
-- is known. A flight's length is unknown, so there it is the time to the
-- flight master only.
local function TravelTimeText(leg, yards)
    if not leg or leg.kind == "direct" then return "" end
    local seconds = (yards + (leg.yardsAfter or 0)) / TravelSpeed() + (leg.waitAfter or 0)
    local text = "~" .. TimeText(seconds)
    if leg.kind == "flight" then text = text .. " + flight" end
    return text
end

-- shared with the other BossNav files
ns.TravelTimeText = TravelTimeText
