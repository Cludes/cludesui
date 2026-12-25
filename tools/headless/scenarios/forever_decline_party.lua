-- Decline Invites from Strangers (CludesUIForeverEssentials_DeclineParty.lua,
-- Forever): off, nothing; on, a stranger's invite is declined, the prompt
-- hidden and chat names them; a friend, a Battle.net friend and a guildmate
-- keep the prompt; an invite without a GUID is left alone; if the game blocks
-- DeclineGroup, it turns off and says so.
local CUI = rawget(_G, "CludesUI")
local DP = CUI._DeclineParty
if not DP then
    OUT:write("== no Decline Invites from Strangers on this client\n")
    return
end
local FRIEND, BNET, GUILD = "Player-1-F", "Player-1-B", "Player-1-G"
C_FriendList.IsFriend = function(g) return g == FRIEND end
C_BattleNet = { GetGameAccountInfoByGUID = function(g) return g == BNET and {} or nil end }
IsGuildMember = function(g) return g == GUILD end
local declined, hidden = 0, 0
DeclineGroup = function() declined = declined + 1 end
StaticPopup_Hide = function(w) if w == "PARTY_INVITE" then hidden = hidden + 1 end end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Invite(name, guid, label)
    HARNESS_FIRE_EVENT("PARTY_INVITE_REQUEST", name, false, false, false, true, false, false, guid, false)
    OUT:write(("== %s: declined %d, prompts hidden %d%s\n"):format(label, declined, hidden, #said > 0 and (" | " .. table.concat(said, " / ")) or ""))
    wipe(said)
end

OUT:write("== default on " .. tostring(DP.Get("enabled")) .. "\n")
Invite("Spammer-Forever", "Player-1-S", "off, stranger")
DP.Cfg().enabled = true
DP.Apply()
Invite("Spammer-Forever", "Player-1-S", "on, stranger")
Invite("Pal-Forever", FRIEND, "friend")
Invite("Bnet-Forever", BNET, "Battle.net friend")
Invite("Guildie-Forever", GUILD, "guildmate")
Invite("Nobody-Forever", nil, "no GUID")
-- You whispered an LFM poster for an invite: their invite keeps the prompt.
HARNESS_FIRE_EVENT("CHAT_MSG_WHISPER_INFORM", "inv please", "Leader-Forever")
Invite("Leader-Forever", "Player-1-L", "someone you whispered")
-- The older argument order, the GUID seventh.
HARNESS_FIRE_EVENT("PARTY_INVITE_REQUEST", "Older-Forever", false, false, false, true, false, "Player-1-O")
OUT:write(("== older order, stranger: declined %d%s\n"):format(declined, #said > 0 and (" | " .. table.concat(said, " / ")) or ""))
wipe(said)
HARNESS_FIRE_EVENT("PARTY_INVITE_REQUEST", "OldPal-Forever", false, false, false, true, false, FRIEND)
OUT:write(("== older order, friend: declined %d\n"):format(declined))
HARNESS_FIRE_EVENT("ADDON_ACTION_BLOCKED", "CludesUIForeverEssentials", "DeclineGroup()")
Invite("Spammer2-Forever", "Player-1-T", "blocked (on " .. tostring(DP.Get("enabled")) .. ")")
DP.Cfg().enabled = nil
DP.Apply()
CUI.Print = oldPrint
