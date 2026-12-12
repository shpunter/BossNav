-- Turns the game's own chat strings into patterns that read those lines back.
local ADDON, ns = ...

-- global: name of a game string such as "%s has selected Need for: %s";
-- fallback: English text used when the client lacks it. Returns a Lua pattern
-- with one capture per placeholder, or nil when there is no string at all.
local function ChatPattern(global, fallback)
    local s = _G[global]
    if type(s) ~= "string" or s == "" then s = fallback end
    if not s then return nil end
    -- Modern clients prefix every loot line with a loot-history link,
    -- "|HlootHistory:%d|h[Loot]|h: ...". It is cut off here; the reader of
    -- the chat line cuts it off there too, so the captures line up.
    s = s:gsub("^|HlootHistory:%%d|h%[.-%]|h:%s*", "")
    s = s:gsub("%%(%d)%$([sd])", "%%%2")        -- "%1$s" -> "%s"
    s = s:gsub("([%(%)%.%[%]%+%-%*%?%^%$])", "%%%1")
    s = s:gsub("%%s", "(.+)")
    s = s:gsub("%%d", "(%%d+)")
    return "^" .. s .. "$"
end

-- shared with the other BossNav files
ns.ChatPattern = ChatPattern
