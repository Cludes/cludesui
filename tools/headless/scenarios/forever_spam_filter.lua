-- Gold Spam Filter (CludesUIForeverEssentials_SpamFilter.lua, Forever):
-- adverts that name a site and sell gold or boosts are hidden, including
-- spaced-out ones; ordinary trade lines, a site without selling, and a guild
-- mate's advert are kept; off, nothing is hidden.
local CUI = rawget(_G, "CludesUI")
local SF = CUI._SpamFilter
if not SF then
    OUT:write("== no Gold Spam Filter on this client\n")
    return
end
IsInGuild = function() return true end
GetNumGuildMembers = function() return 1 end
GetGuildRosterInfo = function() return "Guildy-Nightslayer" end
UnitInParty = function() return false end
UnitInRaid = function() return nil end
local LINES = {
    { "Spammer", "Cheap gold fast delivery at www.goldking.com use code WOW" },
    { "Spammer", "B U Y  G 0 L D  >>  g o l d s h o p . c 0 m  << 5% off" },
    { "Spammer", "Powerleveling 1-60 safe hand made, visit mmoboost dot com" },
    { "Trader", "WTS [Linen Cloth] 20g each, also need a healer for Deadmines" },
    { "Trader", "LF enchanter, check the guide on wowhead.com for mats" },
    { "Guildy", "guild bank site: www.ourguild.com cheap repairs from me" },
    { "Trader", "Combat rogue lf group, coming to Stockade now" },
}
local function Run(label)
    local out = {}
    for _, l in ipairs(LINES) do
        out[#out + 1] = (SF.Filter(nil, "CHAT_MSG_CHANNEL", l[2], l[1]) and "hide" or "keep")
    end
    OUT:write(("== %s: %s\n"):format(label, table.concat(out, " ")))
end
CludesUIDB.spamFilter = nil
SF.Apply()
Run("on (default)")
SF.Cfg().enabled = false
SF.Apply()
Run("off")
OUT:write("== hidden count " .. SF.Hidden() .. string.char(10))
