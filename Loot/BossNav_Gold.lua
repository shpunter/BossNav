-- Gold earned in the current dungeon.
local ADDON, ns = ...
-- from the files loaded before this one
local IsSecret               = ns.IsSecret
local TouchProgress          = ns.TouchProgress
local state                  = ns.state

--------------------------------------------------------------------------
-- Money tracking. Every increase of the purse while inside a known dungeon
-- (loot, vendoring, quest turn-ins) is added to state.gold, which is saved
-- with the dungeon progress so a death, relog or crash keeps the total.
-- Spending (repairs, vendors) is not subtracted: the number is what the run
-- brought in. Reading the purse is guarded against secret values.
--------------------------------------------------------------------------
local lastMoney = nil   -- copper, last non-secret reading

local function ReadMoney()
    if type(GetMoney) ~= "function" then return nil end
    local ok, m = pcall(GetMoney)
    if not ok or IsSecret(m) or type(m) ~= "number" then return nil end
    return m
end

-- Call when the purse may have changed (PLAYER_MONEY) and when entering the world.
local function OnMoneyChanged()
    local m = ReadMoney()
    if not m then return end
    if lastMoney and m > lastMoney and state.cfg and state.inInstance and not state.testMode then
        state.gold = (state.gold or 0) + (m - lastMoney)
        TouchProgress()
    end
    lastMoney = m
end

local function GoldEarned()
    return state.gold or 0
end

-- How a coin with its number looks. The icons are the game's own; ":0" sizes them to the
-- line height of whatever font shows them.
local BRIGHT = {   -- the usual coin colours, for dark windows
    "|cffffd700%d|r|TInterface\\MoneyFrame\\UI-GoldIcon:0|t",
    "|cffc7c7cf%d|r|TInterface\\MoneyFrame\\UI-SilverIcon:0|t",
    "|cffeda55f%d|r|TInterface\\MoneyFrame\\UI-CopperIcon:0|t",
}
local QUEST = {    -- in the text's own colour, like the game's quest window
    "%d|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t",
    "%d|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t",
    "%d|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t",
}
local PLAIN = { "%dg", "%ds", "%dc" }   -- for chat lines (the chat box drops colours and icons)

-- Every amount of money BossNav shows goes through here. From the largest coin it has
-- on, all are shown, even if 0: "5s 0c".
local function MoneyText(copper, look)
    copper = math.floor(copper or 0)
    local parts = {}
    if copper >= 10000 then parts[1] = look[1]:format(math.floor(copper / 10000)) end
    if copper >= 100 then parts[#parts + 1] = look[2]:format(math.floor(copper / 100) % 100) end
    parts[#parts + 1] = look[3]:format(copper % 100)
    return table.concat(parts, " ")
end

local function GoldText()
    local earned = GoldEarned()
    if earned <= 0 then return "No gold earned here yet." end
    return "Gold earned here: " .. MoneyText(earned, BRIGHT)
end

local function PlainMoney(copper) return MoneyText(copper, PLAIN) end
local function QuestMoney(copper) return MoneyText(copper, QUEST) end

-- shared with the other BossNav files
ns.GoldEarned = GoldEarned
ns.PlainMoney = PlainMoney
ns.QuestMoney = QuestMoney
ns.GoldText = GoldText
ns.OnMoneyChanged = OnMoneyChanged
