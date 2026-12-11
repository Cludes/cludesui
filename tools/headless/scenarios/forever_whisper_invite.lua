-- Whisper Invite (CludesUIForeverEssentials_WhisperInvite.lua, Forever): off,
-- nothing; on, "inv" and "Invite!" invite the sender, a longer whisper does
-- not; in someone else's group or a full party chat says why; if the game
-- blocks InviteUnit, it turns off and says so.
local CUI = rawget(_G, "CludesUI")
local WI = CUI._WhisperInvite
if not WI then
    OUT:write("== no Whisper Invite on this client\n")
    return
end
local grouped, leader, members = false, false, 1
IsInGroup = function() return grouped end
local raid, inGroup = false, {}
IsInRaid = function() return raid end
UnitInParty = function(n) return inGroup[n] == true end
UnitInRaid = function(n) return raid and inGroup[n] and 1 or nil end
UnitIsGroupLeader = function() return leader end
UnitIsGroupAssistant = function() return false end
GetNumGroupMembers = function() return members end
local invited = {}
C_PartyInfo.InviteUnit = function(name) invited[#invited + 1] = name end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Whisper(text, from, label)
    HARNESS_FIRE_EVENT("CHAT_MSG_WHISPER", text, from)
    OUT:write(("== %s: invited [%s]%s\n"):format(label, table.concat(invited, ","), #said > 0 and (" | " .. table.concat(said, " / ")) or ""))
    wipe(invited)
    wipe(said)
end

OUT:write("== default on " .. tostring(WI.Get("enabled")) .. "\n")
Whisper("inv", "Aldric-Forever", "off, inv")
WI.Cfg().enabled = true
WI.Apply()
Whisper("inv", "Aldric-Forever", "on, solo, inv")
Whisper("  Invite! ", "Brenna-Forever", "on, Invite!")
Whisper("can I get an inv for deadmines", "Corvin-Forever", "a longer whisper")
grouped, leader, members = true, false, 3
Whisper("inv", "Dunstan-Forever", "in a group, not leader")
leader, members = true, 5
Whisper("inv", "Edda-Forever", "leading a full party")
members = 4
Whisper("inv", "Edda-Forever", "leading a party of 4")
-- Someone already in the group, and a full raid of 40, are not invited.
inGroup.Gwen = true
Whisper("inv", "Gwen-Forever", "already in the party")
raid, members = true, 40
Whisper("inv", "Hale-Forever", "leading a full raid")
raid, members = false, 4
HARNESS_FIRE_EVENT("ADDON_ACTION_BLOCKED", "CludesUIForeverEssentials", "C_PartyInfo.InviteUnit()")
Whisper("inv", "Fenn-Forever", "blocked (on " .. tostring(WI.Get("enabled")) .. ")")
WI.Cfg().enabled = nil
WI.Apply()
CUI.Print = oldPrint
