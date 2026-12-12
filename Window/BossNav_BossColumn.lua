-- The boss column (middle of the three Dungeons columns): the dungeon's
-- bosses and a Trash row after the last one. A list longer than the column
-- scrolls with the mouse wheel, and follows the Select Next / Previous Boss
-- keys by itself so the picked row is always in view.
local ADDON, ns = ...
-- from the files loaded before this one
local GetBossRow             = ns.GetBossRow
local MAX_ROWS               = ns.MAX_ROWS
local RARE_TAG               = ns.RARE_TAG
local ROW_H                  = ns.ROW_H
local SetBossIcon            = ns.SetBossIcon
local SetRowActive           = ns.SetRowActive
local bossAnchor             = ns.bossAnchor
local bossCol                = ns.bossCol
local state                  = ns.state

local TRASH_ICON = "Interface\\Icons\\INV_Misc_Bag_10"

local scrollbar = ns.NewScrollbar(bossCol, bossAnchor, MAX_ROWS, ROW_H)
local first = 1          -- list position of the top row
local seenCfg, seenRow   -- the dungeon and row the scroll position was last set for

bossCol:EnableMouseWheel(true)
bossCol:SetScript("OnMouseWheel", function(_, delta)
    first = first - delta * 3   -- kept inside the list when drawn
    BossNav_RefreshMap()
end)

-- The last row: picks the loot of trash, rares and other non-boss sources in
-- the Items column. The map keeps its boss.
local function DrawTrashRow(r, cfg, picked)
    r.bossIdx = nil
    r.trashCfg = cfg
    SetRowActive(r, picked)
    SetBossIcon(r.icon, nil, false)
    r.icon:SetTexture(TRASH_ICON)
    r.icon:SetTexCoord(0, 1, 0, 1)
    r.text:SetText((picked and "|cffffd100" or "|cffbbbbbb") .. "Trash|r |cff888888(rares too)|r")
end

local function DrawBossRow(r, cfg, i, active, isTarget, dead)
    local b = cfg.bosses[i]
    local color = dead and "|cff777777" or ((active or isTarget) and "|cffffd100" or "|cffffffff")
    local tag = (b.rare and RARE_TAG or "") .. (dead and " |cff777777[DEAD]|r" or "")
    if not b[2] then tag = tag .. " |cff666666(no pin)|r" end
    r.bossIdx = i
    r.trashCfg = nil
    SetRowActive(r, active)
    SetBossIcon(r.icon, b[1], dead)
    r.text:SetText(color .. b[1] .. "|r" .. tag)
end

-- List position of the picked row, else of the arrow's boss, else nil.
local function CurrentRow(cfg, targetIdx)
    if ns.TrashPicked and ns.TrashPicked(cfg) then return #cfg.bosses + 1 end
    local picked = ns.ItemBoss and ns.ItemBoss()
    for i, b in ipairs(cfg.bosses) do
        if b[1] == picked then return i end
    end
    return targetIdx
end

-- Another dungeon starts at its top; a newly picked row is brought into view.
-- In between the mouse wheel decides.
local function UpdateScroll(cfg, row, total)
    if cfg.name ~= seenCfg then first, seenRow = 1, nil end
    if row and row ~= seenRow then
        first = math.max(math.min(first, row), row - MAX_ROWS + 1)
    end
    seenCfg, seenRow = cfg.name, row
    first = math.max(1, math.min(first, total - MAX_ROWS + 1))
end

-- The highlighted row is the boss the Items column is filtered to - none
-- after picking a dungeon, which lists all its loot. targetIdx (inside a
-- dungeon only) is the boss the arrow leads to; its name is gold.
local function DrawRows(cfg, targetIdx, killed)
    local n = #cfg.bosses
    local total = n + ((ns.HasTrash and ns.HasTrash(cfg)) and 1 or 0)
    local trash = ns.TrashPicked and ns.TrashPicked(cfg)
    local picked = ns.ItemBoss and ns.ItemBoss()
    UpdateScroll(cfg, CurrentRow(cfg, targetIdx), total)
    for line = 1, math.min(MAX_ROWS, total) do
        local i = first + line - 1
        local r = GetBossRow(line)
        r.travelIdx = nil
        r:SetMapButton(false)
        r.mark:Show()
        if i > n then
            DrawTrashRow(r, cfg, trash)
        else
            local name = cfg.bosses[i][1]
            DrawBossRow(r, cfg, i, picked == name, i == targetIdx, killed[name])
        end
        r:Show()
    end
    scrollbar:Draw(first, total)
end

-- Bosses of the dungeon the columns are about: the one you are in, else the
-- one picked in the dungeon list (with its saved kills).
local function DrawBossColumn()
    scrollbar:Hide()
    if not (ns.TravelMode and ns.TravelMode()) then
        if state.cfg then DrawRows(state.cfg, state.bossIdx, state.killed) end
        return
    end
    -- outside there is no arrow target among the bosses
    local cfg = ns.PreviewState and ns.PreviewState()
    if cfg then DrawRows(cfg, nil, ns.SavedKilled(cfg)) end
end

-- shared with the other BossNav files
ns.DrawBossColumn = DrawBossColumn
