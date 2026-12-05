-- Group finder class filter: tick class icons to keep only single players
-- of those classes. Nothing ticked = any class. Groups aren't filtered by
-- class (the listing doesn't say what classes the members play).
-- Keyboard use: /bnav lfg class mage (tick / untick), /bnav lfg class off.
local ADDON, ns = ...
-- from the files loaded before this one
local DB                     = ns.DB
local IsSecret               = ns.IsSecret

local CLASSES = {
    "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST",
    "SHAMAN", "MAGE", "WARLOCK", "DRUID",
}

local function Checked()
    local db = DB()
    if type(db.lfgClasses) ~= "table" then db.lfgClasses = {} end
    return db.lfgClasses
end

local function Active()
    return next(Checked()) ~= nil
end

local function IsChecked(class)
    return Checked()[class] == true
end

local function Toggle(class)
    local c = Checked()
    c[class] = (not c[class]) or nil
end

local function Clear()
    wipe(Checked())
end

-- "Mage" / "mage" / "MAGE" -> "MAGE"
local localized = {}
local function ToFile(name)
    if type(name) ~= "string" or IsSecret(name) then return nil end
    local up = name:upper()
    for _, c in ipairs(CLASSES) do
        if c == up then return c end
    end
    if not next(localized) then
        for _, t in ipairs({ LOCALIZED_CLASS_NAMES_MALE, LOCALIZED_CLASS_NAMES_FEMALE }) do
            for file, loc in pairs(t or {}) do localized[loc:upper()] = file end
        end
    end
    return localized[up]
end

-- the class of a search result's leader, from whichever field the client fills
local function ClassOf(info)
    if type(info) ~= "table" then return nil end
    return ToFile(info.classFilename) or ToFile(info.classFileName)
        or ToFile(info.class) or ToFile(info.className)
end

-- strict = true: an unreadable class fails (auto invite);
-- otherwise it passes (the listing stays visible)
local function ClassOK(info, strict)
    if not Active() then return true end
    local class = ClassOf(info)
    if not class then return not strict end
    return IsChecked(class)
end

local function ClassName(class)
    local t = LOCALIZED_CLASS_NAMES_MALE
    return t and t[class] or (class:sub(1, 1) .. class:sub(2):lower())
end

local function ClassText()
    local t = {}
    for _, c in ipairs(CLASSES) do
        if IsChecked(c) then t[#t + 1] = ClassName(c) end
    end
    return #t > 0 and table.concat(t, "/") or nil
end

-- shared with the other BossNav files
ns.LFG_CLASSES = CLASSES
ns.LFGClassActive = Active
ns.LFGClassChecked = IsChecked
ns.LFGToggleClass = Toggle
ns.LFGClearClasses = Clear
ns.LFGClassFile = ToFile
ns.LFGClassOf = ClassOf
ns.LFGClassOK = ClassOK
ns.LFGClassName = ClassName
ns.LFGClassText = ClassText
