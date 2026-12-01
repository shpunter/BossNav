-- Quests tab of the map window: the quests of a dungeon in the sidebar, and a
-- panel over the map saying who gives the selected one and where. Inside a
-- dungeon it lists that dungeon; outside, the dungeon picked with /bnav go.
-- The quest data lives in BossNav_QuestData.lua.
-- Which quests are listed is BossNav_QuestList.lua; picking one and
-- /bnav quest is BossNav_QuestPick.lua.
local ADDON, ns = ...
-- from the files loaded before this one
local canvas                 = ns.canvas
local CANVAS_W               = ns.CANVAS_W
local ChainFor               = ns.QuestChainFor
local headerText             = ns.headerText
local IsReady                = ns.QuestIsReady
local listAnchor             = ns.listAnchor
local Locked                 = ns.QuestLocked
local MARK_W                 = ns.MARK_W
local NAME_FONT_SIZE         = ns.NAME_FONT_SIZE
local NavSpot                = ns.QuestNavSpot
local navText                = ns.navText
local PlaceTag               = ns.QuestPlaceTag
local PlayerClass            = ns.QuestPlayerClass
local PlayerFaction          = ns.PlayerFaction
local PlayerLevel            = ns.PlayerLevel
local QUEST_STATUS_WORD      = ns.QUEST_STATUS_WORD
local QUEST_XP               = ns.QUEST_XP
local QuestEnd               = ns.QuestEnd
local QuestLevelColor        = ns.QuestLevelColor
local QuestLevelRGB          = ns.QuestLevelRGB
local QuestRewardXP          = ns.QuestRewardXP
local QuestStatus            = ns.QuestStatus
local QuestXPText            = ns.QuestXPText
local SelectQuest            = ns.SelectQuest
local SetFontSize            = ns.SetFontSize
local sidebar                = ns.sidebar
local SIDEBAR_W              = ns.SIDEBAR_W
local StartText              = ns.QuestStartText
local state                  = ns.state
local statusText             = ns.statusText
local Thousands              = ns.Thousands
local TurninText             = ns.QuestTurninText
local VisibleQuests          = ns.VisibleQuests

local ROW_H = 24
local MAX_ROWS = 20
local FACTION_WORD = { A = "Alliance", H = "Horde", B = "Both factions" }

-- Faction crest(s) as inline text icons: one for a one-side quest, both for
-- a quest either side can take.
local ICON_A = "|TInterface\\FriendsFrame\\PlusManz-Alliance:%d:%d|t"
local ICON_H = "|TInterface\\FriendsFrame\\PlusManz-Horde:%d:%d|t"
local function FactionIcons(q, size)
    local a, h = ICON_A:format(size, size), ICON_H:format(size, size)
    if q.faction == "A" then return a end
    if q.faction == "H" then return h end
    return a .. h
end

-- The game's quest-giver mark in front of a row: "!" not started yet,
-- yellow "?" in your log and ready to hand in, nothing otherwise (in your
-- log and not finished, or handed in).
local function QuestIcon(status, ready)
    if status == nil then return "Interface\\GossipFrame\\AvailableQuestIcon" end
    if ready then return "Interface\\GossipFrame\\ActiveQuestIcon" end
    return nil
end

-- Sidebar row columns, in pixels from the row's left edge (after MARK_W).
local ICON_COL = { quest = 0, alliance = 18, horde = 33, text = 51 }
local XP_W = 64   -- the XP column at the right end of a row
local CREST_A = "Interface\\FriendsFrame\\PlusManz-Alliance"
local CREST_H = "Interface\\FriendsFrame\\PlusManz-Horde"

--------------------------------------------------------------------------
-- Sidebar rows
--------------------------------------------------------------------------
local questRows = {}
local function GetQuestRow(i)
    if not questRows[i] then
        local b = CreateFrame("Button", nil, sidebar)
        b:SetSize(SIDEBAR_W - 8, ROW_H)
        b:SetPoint("TOPLEFT", listAnchor, "TOPLEFT", 4, -(i - 1) * ROW_H)
        ns.AddRoundHover(b)   -- rounded mouse-over box
        -- "Show on the map" button at the right end of the row
        local m = CreateFrame("Button", nil, b)
        m:SetSize(18, 18)
        m:SetPoint("RIGHT", b, "RIGHT", -2, 0)
        m:SetFrameLevel(b:GetFrameLevel() + 2)
        m:SetNormalTexture("Interface\\Icons\\INV_Misc_Map_01")
        m:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        m:SetScript("OnClick", function()
            if b.questIdx and ns.ShowQuestOnWorldMap then
                ns.ShowQuestOnWorldMap(b.questIdx)
            end
        end)
        m:SetScript("OnEnter", function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(b.handIn and "Show where to hand it in" or "Show where to take it", 1, 0.82, 0)
            GameTooltip:Show()
        end)
        m:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        b.mapBtn = m
        -- layout like the dungeon list: ">" | quest text
        b.mark = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        -- pushed right so the ">" sits just in front of what it points at
        b.mark:SetPoint("LEFT", b, "LEFT", 6, 0)
        b.mark:SetWidth(MARK_W)
        b.mark:SetJustifyH("RIGHT")
        b.mark:SetWordWrap(false)
        SetFontSize(b.mark, NAME_FONT_SIZE)
        -- fixed icon columns, so the level starts at the same spot on every
        -- row: "!" / "?", then the Alliance crest, then the Horde crest
        local function Icon(x, size)
            local t = b:CreateTexture(nil, "OVERLAY")
            t:SetSize(size, size)
            t:SetPoint("LEFT", b, "LEFT", MARK_W + x, 0)
            return t
        end
        b.qicon = Icon(ICON_COL.quest, 16)
        b.allianceIcon = Icon(ICON_COL.alliance, 14)
        b.allianceIcon:SetTexture(CREST_A)
        b.hordeIcon = Icon(ICON_COL.horde, 14)
        b.hordeIcon:SetTexture(CREST_H)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        b.text:SetPoint("LEFT", b, "LEFT", MARK_W + ICON_COL.text, 0)
        b.text:SetWidth(SIDEBAR_W - 8 - MARK_W - ICON_COL.text - 24 - XP_W)
        -- the experience it gives you, right-aligned in front of the map button
        b.xp = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.xp:SetPoint("RIGHT", b, "RIGHT", -24, 0)
        b.xp:SetWidth(XP_W)
        b.xp:SetJustifyH("RIGHT")
        b.xp:SetWordWrap(false)
        b.text:SetJustifyH("LEFT")
        b.text:SetWordWrap(false)
        -- Line through a handed-in quest (font strings cannot strike through)
        b.strike = b:CreateTexture(nil, "OVERLAY", nil, 7)
        b.strike:SetHeight(1.5)
        b.strike:SetPoint("LEFT", b.text, "LEFT", 0, 0)
        b.strike:Hide()
        b:SetScript("OnClick", function(self)
            if self.questIdx then
                SelectQuest(self.questIdx)
                BossNav_RefreshMap()
            end
        end)
        questRows[i] = b
    end
    return questRows[i]
end

--------------------------------------------------------------------------
-- Scrolling: the list keeps its place (questFirst = list position of the
-- top row) and only moves when the selected quest would leave the view, or
-- with the mouse wheel. A thin bar at the right edge shows where you are.
--------------------------------------------------------------------------
local scrollbar = ns.NewScrollbar(sidebar, listAnchor, MAX_ROWS, ROW_H)
local questCount = 0      -- rows in the list at the last redraw
local lastIdx             -- selection at the last redraw
local lastCfg             -- dungeon at the last redraw

local function ClampFirst(first)
    return math.max(1, math.min(first, math.max(1, questCount - MAX_ROWS + 1)))
end

-- The sidebar's wheel already scrolls the dungeon list (BossNav_TravelPanel);
-- on the Quests tab it scrolls the quest list instead.
sidebar:HookScript("OnMouseWheel", function(_, delta)
    if state.tab ~= "quest" or questCount <= MAX_ROWS then return end
    state.questFirst = ClampFirst((state.questFirst or 1) - delta * 3)
    BossNav_RefreshMap()
end)

--------------------------------------------------------------------------
-- Detail panel over the map
--------------------------------------------------------------------------
local panel = CreateFrame("Frame", nil, canvas)
panel:SetAllPoints()
panel:SetFrameLevel(canvas:GetFrameLevel() + 6)   -- above the map tiles and pins
local panelBg = panel:CreateTexture(nil, "BACKGROUND")
panelBg:SetAllPoints()
panelBg:SetColorTexture(0.03, 0.03, 0.04, 1)
panel:Hide()

local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -14)
title:SetWidth(CANVAS_W - 32)
title:SetJustifyH("LEFT")

local body = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
body:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
body:SetWidth(CANVAS_W - 32)
body:SetJustifyH("LEFT")
body:SetJustifyV("TOP")
body:SetSpacing(4)

local empty = panel:CreateFontString(nil, "OVERLAY", "GameFontDisable")
empty:SetPoint("CENTER")
empty:SetWidth(CANVAS_W - 60)
empty:SetJustifyH("CENTER")

-- Colours that read on the quest window's parchment.
local LABEL = "|cff3d2b12%s|r  "
local INK = { A = "0a2a75", H = "7a0d0d", B = "4a3300" }
local function DarkLevelColor(q, myLevel)
    local r, g, b = QuestLevelRGB(q, myLevel)
    if not r then return "|cff000000" end
    return string.format("|cff%02x%02x%02x", r * 85, g * 85, b * 85)
end

-- The selected quest, drawn like the game's quest window
-- (BossNav_QuestInfo.lua) with where to take it under the title.
local function ShowQuest(q, myLevel)
    local lvl = DarkLevelColor(q, myLevel) .. q.level .. "|r"
        .. ((q.qlevel and q.qlevel ~= q.level) and ("  |cff3d2b12(quest level " .. q.qlevel .. ")|r") or "")
    local lines = {}
    lines[#lines + 1] = LABEL:format("Level") .. lvl .. "   " .. LABEL:format("For")
        .. FactionIcons(q, 14) .. " |cff" .. INK[q.faction] .. FACTION_WORD[q.faction] .. "|r"
        .. (q.classes and ("   " .. LABEL:format("Class") .. q.classes) or "")
    local status = QuestStatus(q)
    if status == "done" then
        lines[#lines + 1] = LABEL:format("Status") .. "Done - you already handed it in"
    elseif status == "active" then
        lines[#lines + 1] = LABEL:format("Status") .. "In your quest log"
    end
    local who, where = StartText(q)
    lines[#lines + 1] = LABEL:format("Take it from") .. who .. "  |cff033a03" .. where .. "|r"
    local xp, full = QuestRewardXP(q), QUEST_XP[q.id]
    if xp then
        lines[#lines + 1] = LABEL:format("Experience") .. Thousands(xp)
            .. ((full and full[2] ~= xp) and ("  |cff3d2b12(" .. Thousands(full[2]) .. " at its level)|r") or "")
    end
    lines[#lines + 1] = LABEL:format("Hand it in to") .. TurninText(q)
    lines[#lines + 1] = LABEL:format("Arrow leads to")
        .. (QuestEnd(q) == "handin" and "where to hand it in" or "where to take it")
        .. "  |cff3d2b12(Switch Quest Navigation key, or /bnav quest handin / take)|r"
    if q.chainOf then
        lines[#lines + 1] = LABEL:format("Chain") .. string.format("step %d of %d before %s", q.step, q.steps, q.chainOf.name)
    end
    local chain = ChainFor(q)
    if chain then
        local names = {}
        for i, step in ipairs(chain) do names[i] = step.name end
        lines[#lines + 1] = LABEL:format("Do first") .. table.concat(names, ", ")
    elseif q.pre then
        lines[#lines + 1] = LABEL:format("Do first") .. q.pre
    end
    if q.note then lines[#lines + 1] = LABEL:format("Tip") .. q.note end
    title:Hide(); body:Hide(); empty:Hide()
    ns.ShowQuestInfo(q, q.name, lines)
end

--------------------------------------------------------------------------
-- Render (called by BossNav_RefreshMap; returns true when the Quests tab is shown)
--------------------------------------------------------------------------
local function HideRows(from)
    for i = from, #questRows do questRows[i]:Hide() end
end

local function RenderQuestTab()
    if state.tab ~= "quest" then
        panel:Hide()
        ns.HideQuestInfo()
        HideRows(1)
        scrollbar:Hide()
        return false
    end

    local list, cfg = VisibleQuests()
    local count = #list
    state.questIdx = math.max(1, math.min(state.questIdx or 1, math.max(count, 1)))
    local faction = PlayerFaction()
    headerText:SetText("|cffffd100Quests|r  |cff888888" .. (cfg and cfg.name or "no dungeon picked") .. "|r")
    local myClass = PlayerClass()
    local forWhom = (faction or "you") .. (myClass and (" " .. myClass:sub(1, 1):upper() .. myClass:sub(2)) or "")
    statusText:SetText(cfg and string.format("%d quest%s for %s", count, count == 1 and "" or "s",
        state.questAll and "every faction and class" or forWhom) or "")
    navText:SetText("")
    panel:Show()

    -- Sidebar: 20 rows fit; scroll only as far as needed to keep a newly
    -- selected quest in view, so the wheel's position holds otherwise
    questCount = count
    if cfg ~= lastCfg then   -- another dungeon: start at the top
        lastCfg, lastIdx, state.questFirst = cfg, nil, 1
    end
    local first = state.questFirst or 1
    if state.questIdx ~= lastIdx then
        if state.questIdx < first then
            first = state.questIdx
        elseif state.questIdx > first + MAX_ROWS - 1 then
            first = state.questIdx - MAX_ROWS + 1
        end
        lastIdx = state.questIdx
    end
    first = ClampFirst(first)
    state.questFirst = first
    scrollbar:Draw(first, count)
    local myLevel = PlayerLevel()
    local shown = 0
    for i = first, math.min(count, first + MAX_ROWS - 1) do
        local q = list[i]
        shown = shown + 1
        local r = GetQuestRow(shown)
        r.questIdx = i
        -- selected like a dungeon row: the gold band, colours unchanged
        -- only while a quest (not the dungeon) is the selection
        local questSel = ns.QuestSelected and ns.QuestSelected()
        ns.SetRowActive(r, questSel and i == state.questIdx)
        -- level and name coloured like the dungeon list: red / grey / green;
        -- a done or in-log quest is crossed out and tagged instead of the place
        local status = QuestStatus(q)
        local ready = status == "active" and IsReady(q)
        -- the map button while the quest is still to be picked up (the
        -- giver) or is in your log (whoever takes it back), when that one
        -- has a spot on the world map
        local spot = NavSpot(q, (i == state.questIdx) and nil or (status == "active" and "handin" or "take"))
        r.handIn = spot.handIn
        if status ~= "done" and spot.zone and spot.x and not spot.inside then
            r.mapBtn:Show()
        else
            r.mapBtn:Hide()
        end
        local lvlColor = QuestLevelColor(q, myLevel) or "|cff888888"
        local nameColor = QuestLevelColor(q, myLevel) or "|cffffffff"
        local qtex = QuestIcon(status, ready)
        -- a chain quest you can't take yet: the "!" greyed out
        local locked = Locked(q, status)
        if qtex then r.qicon:SetTexture(qtex); r.qicon:SetDesaturated(locked); r.qicon:Show() else r.qicon:Hide() end
        -- a chain step: its "!" moved in under the crests, which it doesn't
        -- show (its quest's row has them), and its step number before the name
        local isStep = q.chainOf ~= nil
        r.qicon:ClearAllPoints()
        r.qicon:SetPoint("LEFT", r, "LEFT", MARK_W + (isStep and ICON_COL.horde or ICON_COL.quest), 0)
        r.allianceIcon:SetShown(not isStep and q.faction ~= "H")
        r.hordeIcon:SetShown(not isStep and q.faction ~= "A")
        local main = string.format("%s[%d]|r %s%s%s|r", lvlColor, q.level,
            isStep and ("|cff888888" .. q.step .. ".|r ") or "", nameColor, q.name)
        local tag = ready and "ready to hand in" or (status and QUEST_STATUS_WORD[status])
            or (locked and "needs earlier quest") or PlaceTag(q)
        r.text:SetText(main)
        local strikeW = math.min(r.text:GetStringWidth() or 0, r.text:GetWidth())
        r.text:SetText(main .. " |cff666666(" .. tag .. ")|r")
        -- only a handed-in quest is crossed out
        if status == "done" and strikeW > 0 then
            r.strike:SetWidth(strikeW)
            r.strike:SetColorTexture(0.85, 0.85, 0.85, 0.9)
            r.strike:Show()
        else
            r.strike:Hide()
        end
        -- experience at your level, purple like the HUD's; none once handed in
        local xpText = status ~= "done" and QuestXPText(q)
        r.xp:SetText(xpText and ("|cffb48cff" .. xpText .. "|r") or "")
        r:Show()
    end
    HideRows(shown + 1)

    if not cfg or count == 0 then ns.HideQuestInfo() end
    if not cfg then
        title:Hide(); body:Hide()
        empty:SetText("Pick a dungeon first: /bnav go name, or the Dungeons tab.\nThe quests of that dungeon show up here.")
        empty:Show()
    elseif count == 0 then
        title:Hide(); body:Hide()
        empty:SetText("No known quests for " .. cfg.name .. (state.questAll and "." or " for your faction and class.\n/bnav quest all shows every quest."))
        empty:Show()
    else
        ShowQuest(list[state.questIdx], myLevel)
    end
    -- the world map highlights the selected quest's giver
    if ns.RefreshWorldMapPins then pcall(ns.RefreshWorldMapPins) end
    return true
end

-- shared with the other BossNav files
ns.RenderQuestTab = RenderQuestTab
