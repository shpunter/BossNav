-- What another addon needs to work BossNav's group finder window
-- (BossNav_LFGCopy.lua) with the keyboard. The KeyboardNavigator addon uses it: it has the
-- arrow keys and Enter while the game's group finder is open. BossNav itself
-- binds no keys here and works the same without KeyboardNavigator.
local ADDON, ns = ...
-- from the files loaded before this one
local CLASSES                = ns.LFG_CLASSES
local LFGCheckControls       = ns.LFGCheckControls
local LFGClassButtons        = ns.LFGClassButtons

-- Everything above the list: checkboxes, level boxes, class icons and Reload,
-- which is shown only when the game's refresh button was found.
local function Controls()
    local list = LFGCheckControls()
    local icons = LFGClassButtons()
    for _, class in ipairs(CLASSES) do list[#list + 1] = icons[class] end
    list[#list + 1] = BossNavLFGReload
    return list
end

BossNavLFG = {
    window   = ns.LFGCopyWindow,
    reload   = BossNavLFGReload,
    Controls = Controls,
    Listings = ns.LFGCopyListings,   -- list of { name, members, ... }, as shown, also out of view
    Line     = ns.LFGCopyLine,       -- (index) -> its line, its Invite button; nil out of view
    ScrollTo = ns.LFGCopyScrollTo,   -- (index)
}
