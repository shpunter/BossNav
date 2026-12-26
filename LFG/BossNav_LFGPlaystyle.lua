-- How fast a listed player wants to go: the playstyle they picked when they
-- listed (the "Relaxed" / "Learning" line in the game's own window).
-- It comes from C_LFGList.GetSearchResultInfo(id).generalPlaystyle:
-- 1 Learning, 2 Relaxed, 3 Competitive, 4 Expert (slowest to fastest).
-- The word is the game's own (GetGeneralPlaystyleString), so it matches
-- the game's window; the colour goes from green (slow) to red (fast).
local ADDON, ns = ...
-- from the files loaded before this one
local Plain = ns.PlainValue

local FALLBACK = { "Learning", "Relaxed", "Competitive", "Expert" }
local COLOR    = { "ff66ccff", "ff33dd33", "ffffaa33", "ffff4040" }

-- 1-4, or nil when the player picked none or the game does not say
local function Style(resultID)
    if not (C_LFGList and C_LFGList.GetSearchResultInfo) then return nil end
    local ok, info = pcall(C_LFGList.GetSearchResultInfo, resultID)
    local s = ok and type(info) == "table" and Plain(info.generalPlaystyle)
    if type(s) == "number" and FALLBACK[s] then return s end
end

local function Word(style)
    if not style then return nil end
    if GetGeneralPlaystyleString then
        local ok, text = pcall(GetGeneralPlaystyleString, style)
        if ok and type(text) == "string" and text ~= "" then return text end
    end
    return FALLBACK[style]
end

-- the coloured word for a listing, "" when there is none
local function PlaystyleText(resultID)
    local style = Style(resultID)
    local word = Word(style)
    if not word then return "" end
    return "|c" .. COLOR[style] .. word .. "|r"
end

-- shared with the other BossNav files
ns.LFGPlaystyle = Style
ns.LFGPlaystyleText = PlaystyleText
