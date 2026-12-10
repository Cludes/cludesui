-- Dungeon Quests (CludesUIForeverEssentials_DungeonQuests.lua, Forever):
-- entering the Deadmines with its first quest in your log and the second
-- done prints a summary; the quest tracker's Dungeon Quests button shows
-- inside and its tooltip lists them; clicking it shares the one in your log; a shared dungeon quest from a player is
-- accepted with Accept Shared on, and a normal quest is not.
local CUI = rawget(_G, "CludesUI")
local DQ = CUI._DungeonQuests
if not DQ then
    OUT:write("== no Dungeon Quests on this client\n")
    return
end
IsInInstance = function() return true, "party" end
GetInstanceInfo = function() return "The Deadmines", "party", 1, "Normal", 5, 0, false, 36 end
UnitFactionGroup = function() return "Alliance" end
local printed = {}
local oldPrint = CUI.Print
CUI.Print = function(t) printed[#printed + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD", false, false)
for _ = 1, 5 do HARNESS_ADVANCE(0.1) end
local dungeon = DQ.Current()
local rows = DQ.QuestsOf(dungeon)
OUT:write(("== %s: %d quests for the Alliance\n"):format(dungeon and dungeon.name or "?", #rows))
local inLogId, doneId = rows[1] and rows[1].quest[1], rows[2] and rows[2].quest[1]
C_QuestLog.IsOnQuest = function(id) return id == inLogId end
C_QuestLog.IsQuestFlaggedCompleted = function(id) return id == doneId end
C_QuestLog.GetLogIndexForQuestID = function(id) return id == inLogId and 4 or nil end
C_QuestLog.IsPushableQuest = function() return true end

-- A fresh entry prints the summary.
wipe(printed)
HARNESS_FIRE_EVENT("ZONE_CHANGED_NEW_AREA")
for _ = 1, 30 do HARNESS_ADVANCE(0.1) end
OUT:write("== summary: " .. tostring(printed[1]) .. "\n")
OUT:write("== summary line now: " .. tostring(DQ.SummaryLine(dungeon)) .. "\n")

-- In a party with two members under the dungeon's range: they are named.
local party = { party1 = { "Sneaky", 15 }, party2 = { "Tanky", 20 }, party3 = { "Holy", 16 } }
local realExists, realName, realLevel, realIsUnit = UnitExists, UnitName, UnitLevel, UnitIsUnit
local realInGroup, realInRaid, realSubgroup = IsInGroup, IsInRaid, GetNumSubgroupMembers
IsInGroup = function() return true end
IsInRaid = function() return false end
GetNumSubgroupMembers = function() return 3 end
UnitExists = function(u) return party[u] ~= nil or realExists(u) end
UnitName = function(u) return party[u] and party[u][1] or realName(u) end
UnitLevel = function(u) return party[u] and party[u][2] or realLevel(u) end
UnitIsUnit = function(a, b) return a == b end
OUT:write("== summary in a party: " .. tostring(DQ.SummaryLine(dungeon)) .. "\n")
UnitExists, UnitName, UnitLevel, UnitIsUnit = realExists, realName, realLevel, realIsUnit
IsInGroup, IsInRaid, GetNumSubgroupMembers = realInGroup, realInRaid, realSubgroup

-- The tooltip.
local lines = {}
local fake = { AddLine = function(_, t) lines[#lines + 1] = t end, AddDoubleLine = function(_, l, r) lines[#lines + 1] = l .. " | " .. r end }
DQ.FillTooltip(fake, dungeon)
OUT:write("== tooltip: " .. table.concat(lines, " / ") .. "\n")
-- The quest tracker's header button (custom tracker only): shown in here.
HARNESS_FIRE_EVENT("QUEST_LOG_UPDATE")
HARNESS_ADVANCE(0.5)
local button = rawget(_G, "CUI_QuestTrackerDungeonQuests")
OUT:write("== tracker button " .. (button and tostring(button:IsShown()) or "absent") .. "\n")

-- Sharing: in a group, the quest in your log is pushed.
IsInGroup = function() return true end
local pushed = {}
QuestLogPushQuest = function(index) pushed[#pushed + 1] = index end
wipe(printed)
DQ.ShareAll(dungeon)
for _ = 1, 40 do HARNESS_ADVANCE(0.1) end
OUT:write(("== shared %d (log index %s); said: %s\n"):format(#pushed, tostring(pushed[1]), table.concat(printed, " / ")))

-- Accept Shared.
local accepted = 0
AcceptQuest = function() accepted = accepted + 1 end
QuestGetAutoAccept = function() return false end
UnitIsPlayer = function(u) return u == "questnpc" end
CludesUIDB.dungeonQuests = { acceptShared = true }
DQ.Apply()
GetQuestID = function() return inLogId end
HARNESS_FIRE_EVENT("QUEST_DETAIL")
GetQuestID = function() return 99999 end
HARNESS_FIRE_EVENT("QUEST_DETAIL")
OUT:write("== accepted " .. accepted .. " (a dungeon quest yes, another quest no)\n")

-- Leaving: the quest in your log is now complete, so the turn-in line names it.
C_QuestLog.IsComplete = function(id) return id == inLogId end
wipe(printed)
OUT:write("== turn-in line: " .. tostring(DQ.TurnInLine(dungeon)) .. "\n")
IsInInstance = function() return false, "none" end
HARNESS_FIRE_EVENT("ZONE_CHANGED_NEW_AREA")
for _ = 1, 30 do HARNESS_ADVANCE(0.1) end
HARNESS_FIRE_EVENT("QUEST_LOG_UPDATE")
HARNESS_ADVANCE(0.5)
OUT:write("== tracker button after leaving " .. (button and tostring(button:IsShown()) or "absent") .. "\n")
OUT:write("== on leaving: " .. (#printed > 0 and table.concat(printed, " / ") or "nothing") .. "\n")
CUI.Print = oldPrint
