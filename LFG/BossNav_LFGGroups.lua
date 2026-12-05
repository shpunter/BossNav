-- Group finder "Groups" switch: ticked (default) shows listings of groups
-- (2+ members); unticked hides them, leaving only single players.
-- Keyboard use: /bnav lfg groups (show / hide).
local ADDON, ns = ...
-- from the files loaded before this one
local DB                     = ns.DB

local function Shown()
    return DB().lfgHideGroups ~= true
end

local function Toggle()
    DB().lfgHideGroups = Shown() or nil
    -- BossNav_LFGFilter.lua loads after this file; it prints and redraws
    if ns.LFGFilterChanged then ns.LFGFilterChanged() end
end

-- shared with the other BossNav files
ns.LFGGroupsShown = Shown
ns.LFGToggleGroups = Toggle
