-- Raid Lead nicknames: someone joining your group later is told yours, at most
-- once a minute, and nothing is sent while the game blocks addon messages.
local CUI = rawget(_G, "CludesUI")
local mod = CUI._ModuleNS.CludesUIRaidLead
if not (mod and mod.SetMyNickname) then OUT:write("no raid lead\n") return end
local sent, size, blocked = 0, 0, false
mod.SendNickname = function(_, channel) if channel ~= "GUILD" then sent = sent + 1 end end
IsInGuild = function() return false end
IsInGroup = function() return size > 0 end
GetNumGroupMembers = function() return size end
C_ChatInfo.InChatMessagingLockdown = function() return blocked end
local function Roster(n, wait) size = n HARNESS_FIRE_EVENT("GROUP_ROSTER_UPDATE") HARNESS_ADVANCE(wait) end
local function Show(label) OUT:write(label, ": group messages=", sent, "\n") sent = 0 end
CludesUIDB.cuiNickname = nil
Roster(2, 100)
Show("no nickname, someone joins")
CludesUIDB.cuiNickname = "Bear"
size = 3
HARNESS_FIRE_EVENT("GROUP_JOINED")
Roster(3, 10)
Show("you join")
HARNESS_ADVANCE(100)
Show("nobody joins")
Roster(4, 10)
Show("someone joins")
Roster(5, 1) Roster(6, 1) Roster(7, 1)
Show("three more straight after")
HARNESS_ADVANCE(70)
Show("a minute later")
HARNESS_ADVANCE(100)
Roster(6, 100)
Show("someone leaves")
blocked = true
Roster(7, 100)
Show("messages blocked")
blocked = false
CludesUIDB.cuiNickname = ""
Roster(8, 100)
Show("nickname cleared")
