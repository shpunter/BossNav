-- Item tooltips: hovering any item (inspect window, bags, chat links, loot)
-- adds a Source section: the profession that makes it, the quests that
-- reward it and where it drops, e.g.
--     ------ Source ------
--     Crafted: Tailoring
--     Quest: Bloodmaster's Ring (Riverglades)       Horde 45
--     Overseer Wrex, Alcaz Prison                   38%
-- Drop places come from BossNav_ItemSources.lua, professions from
-- BossNav_CraftData.lua, quests from BossNav_QuestRewardData.lua.
local ADDON, ns = ...
-- from the files loaded before this one
local IsSecret               = ns.IsSecret
local ItemDropSources        = ns.ItemDropSources
local ItemProfessions        = ns.ItemProfessions
local ItemPlaceText          = ns.ItemPlaceText
local ItemQuestRewards       = ns.ItemQuestRewards

local MAX_PLACES = 3          -- places named per item, the rest is "+N more"
local MAX_QUESTS = 2          -- quests named per item, the rest is "+N more quests"
-- quest faction shown at the line's right end, before the quest level
local FACTION = { A = "|cff4a9effAlliance|r", H = "|cffff4a4aHorde|r", B = "" }

local function Readable(v)
    return v ~= nil and not (IsSecret and IsSecret(v))
end

local function AddLines(tooltip, id, resize)
    if not Readable(id) or type(id) ~= "number" then return end
    local places = ItemDropSources(id)
    local profs = ItemProfessions(id)
    local quests = ItemQuestRewards(id)
    if not places and not profs and not quests then return end
    -- divider: a gap, then a grey rule with a gold heading
    tooltip:AddLine(" ")
    tooltip:AddLine("|cff555555------|r |cffffd100Source|r |cff555555------|r")
    if profs then
        tooltip:AddLine("Crafted: " .. table.concat(profs, " or "), 0.4, 1, 0.4)
    end
    if quests then
        for i = 1, math.min(#quests, MAX_QUESTS) do
            local q = quests[i]
            tooltip:AddDoubleLine("Quest: " .. q.name .. " |cff888888(" .. q.zone .. ")|r",
                FACTION[q.faction] .. (q.level > 0 and (" " .. q.level) or ""),
                1, 0.82, 0.5, 0.8, 0.8, 0.8)
        end
        if #quests > MAX_QUESTS then
            tooltip:AddLine(string.format("+%d more quests", #quests - MAX_QUESTS), 0.5, 0.5, 0.5)
        end
    end
    if places then
        for i = 1, math.min(#places, MAX_PLACES) do
            local where, chance = ItemPlaceText(places[i])
            tooltip:AddDoubleLine(where, chance or "", 0.67, 0.8, 1, 1, 0.82, 0)
        end
        if #places > MAX_PLACES then
            tooltip:AddLine(string.format("+%d more", #places - MAX_PLACES), 0.5, 0.5, 0.5)
        end
        tooltip:AddLine("Alt+click: open in BossNav", 0.5, 0.5, 0.5)
    end
    tooltip:AddLine("|cff555555-------------------------------|r")
    -- older clients need a Show() to resize to the new lines. Newer ones resize
    -- by themselves; an extra Show() there re-places the comparison tooltips
    -- on every refresh, so they jump.
    if resize then tooltip:Show() end
end

-- Item ID from a tooltip that already shows an item (older clients)
local function IdFromTooltip(tooltip)
    local ok, _, link = pcall(tooltip.GetItem, tooltip)
    if not ok or not Readable(link) or type(link) ~= "string" then return nil end
    return tonumber(link:match("item:(%d+)"))
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
    and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        local ok, id = pcall(function() return data and data.id end)
        if ok then pcall(AddLines, tooltip, id) end
    end)
else
    for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
        if tip then
            tip:HookScript("OnTooltipSetItem", function(self)
                pcall(AddLines, self, IdFromTooltip(self), true)
            end)
        end
    end
end
