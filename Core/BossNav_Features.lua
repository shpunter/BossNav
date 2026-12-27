-- What the small on/off features share: a saved setting that is on until you
-- turn it off, and a repeating update while you are in a group.
local ADDON, ns = ...
-- from the files loaded before this one
local DB                     = ns.DB
local SafeCall               = ns.SafeCall

-- For the setting saved under key, two functions: one that says whether it is
-- on, and one that switches it over and returns the new value.
local function OnByDefault(key)
    local function Enabled()
        return DB()[key] ~= false
    end
    local function Flip()
        DB()[key] = not Enabled()
        return DB()[key]
    end
    return Enabled, Flip
end

-- Runs update every `interval` seconds while you are in a group. Out of a
-- group it runs only while `made` (what the feature put on frames so far)
-- holds something, so leftovers get cleaned up.
local function RepeatInGroup(interval, made, update)
    local elapsed = 0
    CreateFrame("Frame"):SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < interval then return end
        elapsed = 0
        if not (IsInGroup and IsInGroup()) and not next(made) then return end
        SafeCall(update)
    end)
end

-- shared with the other BossNav files
ns.OnByDefault = OnByDefault
ns.RepeatInGroup = RepeatInGroup
