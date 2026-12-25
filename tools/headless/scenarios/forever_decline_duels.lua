-- Decline Duels (CludesUIForeverEssentials_DeclineDuels.lua, Forever): off,
-- a duel is left alone; on, a stranger's duel is declined and named; a
-- friend's and a guildmate's are left alone; with Allow Friends and Guild
-- off, the friend's is declined too; a blocked CancelDuel switches it off.
local CUI = rawget(_G, "CludesUI")
local DD = CUI._DeclineDuels
if not DD then
    OUT:write("== no Decline Duels on this client\n")
    return
end
local cancelled = 0
CancelDuel = function() cancelled = cancelled + 1 end
C_FriendList = C_FriendList or {}
C_FriendList.GetFriendInfo = function(name) return name == "Pal" and { name = "Pal" } or nil end
IsInGuild = function() return true end
GetNumGuildMembers = function() return 2 end
local roster = { "Guildy-Nightslayer", "Other-Nightslayer" }
GetGuildRosterInfo = function(i) return roster[i] end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Duel(label, who)
    HARNESS_FIRE_EVENT("DUEL_REQUESTED", who)
    OUT:write(("== %s: declined %d%s\n"):format(label, cancelled, #said > 0 and (" | " .. table.concat(said, " / ")) or ""))
    cancelled = 0
    wipe(said)
end
CludesUIDB.declineDuels = nil
DD.Apply()
Duel("off (default), stranger", "Gankmaster")
DD.Cfg().enabled = true
DD.Apply()
Duel("on, stranger", "Gankmaster")
Duel("on, friend", "Pal")
Duel("on, guildmate", "Guildy")
Duel("on, friend from another realm", "Pal-Nightslayer")
BNGetNumFriends = function() return 1 end
C_BattleNet = C_BattleNet or {}
C_BattleNet.GetFriendAccountInfo = function() return { gameAccountInfo = { characterName = "Bestie" } } end
Duel("on, Battle.net friend", "Bestie")
DD.Cfg().allowFriends = false
Duel("friends not allowed, friend", "Pal")
HARNESS_FIRE_EVENT("ADDON_ACTION_BLOCKED", "CludesUI", "CancelDuel()")
OUT:write("== after a block: setting " .. tostring(DD.Get("enabled")) .. " | " .. table.concat(said, " / ") .. string.char(10))
wipe(said)
Duel("after the block", "Gankmaster")
DD.Cfg().enabled = true
DD.Apply()
HARNESS_FIRE_EVENT("ADDON_ACTION_BLOCKED", "SomeoneElse", "CancelDuel()")
OUT:write("== another addon's block: setting " .. tostring(DD.Get("enabled")) .. string.char(10))
HARNESS_FIRE_EVENT("ADDON_ACTION_BLOCKED", "CludesUIForeverEssentials", "CancelDuel()")
OUT:write("== our other folder's block: setting " .. tostring(DD.Get("enabled")) .. string.char(10))
wipe(said)
CUI.Print = oldPrint
