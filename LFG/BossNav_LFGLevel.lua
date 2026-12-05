-- Group finder level filter: keep only listings whose player (or group
-- leader) is inside the saved level range. Either end may be empty:
-- 48-55, 50 and up, up to 40, or no range at all.
-- Keyboard use: /bnav lfg lvl 48 55, /bnav lfg lvl 50, /bnav lfg lvl off.
local ADDON, ns = ...
-- from the files loaded before this one
local DB                     = ns.DB
local IsSecret               = ns.IsSecret

local function Range()
    local db = DB()
    return tonumber(db.lfgMinLevel), tonumber(db.lfgMaxLevel)
end

local function Active()
    local lo, hi = Range()
    return lo ~= nil or hi ~= nil
end

-- strict = true: an unreadable level fails (auto invite);
-- otherwise an unreadable level passes (the listing stays visible)
local function LevelOK(level, strict)
    if not Active() then return true end
    if type(level) ~= "number" or IsSecret(level) then return not strict end
    local lo, hi = Range()
    return (not lo or level >= lo) and (not hi or level <= hi)
end

local function Clamp(n)
    n = tonumber(n)
    if not n then return nil end
    n = math.floor(n)
    if n < 1 then return nil end
    return math.min(n, 80)
end

local function SetLevels(lo, hi)
    lo, hi = Clamp(lo), Clamp(hi)
    if lo and hi and lo > hi then lo, hi = hi, lo end
    local db = DB()
    db.lfgMinLevel, db.lfgMaxLevel = lo, hi
end

local function LevelText()
    local lo, hi = Range()
    if lo and hi then return "lvl " .. lo .. "-" .. hi end
    if lo then return "lvl " .. lo .. "+" end
    if hi then return "lvl up to " .. hi end
    return nil
end

-- shared with the other BossNav files
ns.LFGLevelRange = Range
ns.LFGLevelActive = Active
ns.LFGLevelOK = LevelOK
ns.LFGSetLevels = SetLevels
ns.LFGLevelText = LevelText
