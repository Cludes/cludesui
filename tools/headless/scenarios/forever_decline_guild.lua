-- Decline Guild Invites (CludesUIForeverEssentials_DeclineGuild.lua,
-- Forever): off, an invite is left alone; on, a stranger's is declined and
-- named; a friend's is left alone; a blocked DeclineGuild switches it off.
local CUI = rawget(_G, "CludesUI")
local DG = CUI._DeclineGuild
if not DG then
    OUT:write("== no Decline Guild Invites on this client\n")
    return
end
local declined = 0
DeclineGuild = function() declined = declined + 1 end
C_FriendList = C_FriendList or {}
C_FriendList.GetFriendInfo = function(name) return name == "Pal" and { name = "Pal" } or nil end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Invite(label, who, guild)
    HARNESS_FIRE_EVENT("GUILD_INVITE_REQUEST", who, guild)
    OUT:write(("== %s: declined %d%s\n"):format(label, declined, #said > 0 and (" | " .. table.concat(said, " / ")) or ""))
    declined = 0
    wipe(said)
end
CludesUIDB.declineGuildInvites = nil
DG.Apply()
Invite("off (default), stranger", "Recruiter", "Mega Guild")
DG.Cfg().enabled = true
DG.Apply()
Invite("on, stranger", "Recruiter-Nightslayer", "Mega Guild")
Invite("on, friend", "Pal-Nightslayer", "Our Guild")
-- A Battle.net friend's character, and a recruiter you whispered.
BNGetNumFriends = function() return 1 end
C_BattleNet = C_BattleNet or {}
C_BattleNet.GetFriendAccountInfo = function() return { gameAccountInfo = { characterName = "Bestie" } } end
Invite("on, Battle.net friend", "Bestie-Nightslayer", "Our Guild")
HARNESS_FIRE_EVENT("CHAT_MSG_WHISPER_INFORM", "can I join?", "Officer-Nightslayer")
Invite("on, an officer you whispered", "Officer", "Their Guild")
HARNESS_FIRE_EVENT("ADDON_ACTION_BLOCKED", "CludesUIForeverEssentials", "DeclineGuild()")
OUT:write("== after a block: setting " .. tostring(DG.Get("enabled")) .. " | " .. table.concat(said, " / ") .. string.char(10))
wipe(said)
Invite("after the block", "Recruiter", "Mega Guild")
CUI.Print = oldPrint
