-- Reading answers the client may hide. Inside dungeons and in combat this
-- client gives addons "secret values" that must not be looked at; these
-- helpers turn such an answer into nil, so callers only check for nil.
local ADDON, ns = ...
-- from the files loaded before this one
local IsSecret               = ns.IsSecret

-- v itself, or nil when it is hidden
local function PlainValue(v)
    if IsSecret(v) then return nil end
    return v
end

-- true when there is a value and it is not hidden
local function Readable(v)
    return not IsSecret(v) and v ~= nil
end

local function Pass(ok, ...)
    if not ok then return nil end
    for i = 1, select("#", ...) do
        if IsSecret((select(i, ...))) then return nil end
    end
    return ...
end

-- Calls a game function and returns its answers; nil when the function is
-- missing, fails or hides any of them.
local function ReadCall(fn, ...)
    if type(fn) ~= "function" then return nil end
    return Pass(pcall(fn, ...))
end

-- shared with the other BossNav files
ns.PlainValue = PlainValue
ns.ReadCall = ReadCall
ns.Readable = Readable
