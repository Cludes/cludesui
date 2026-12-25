-- Quest Automation's Skip Gray Quests with the client's real functions: the
-- greeting window says a quest is gray through GetAvailableQuestInfo and the
-- offer page through C_QuestLog.IsQuestTrivial; a gray one is left alone, a
-- normal one taken.
local CUI = rawget(_G, "CludesUI")
local QA = CUI._QuestAutomation
if not QA then
    OUT:write("== no Quest Automation on this client\n")
    return
end
local took = {}
rawset(_G, "IsAvailableQuestTrivial", false)
rawset(_G, "QuestIsTrivial", false)
rawset(_G, "GetNumActiveQuests", function() return 0 end)
rawset(_G, "GetNumAvailableQuests", function() return 2 end)
rawset(_G, "GetAvailableQuestInfo", function(i) return i == 1, 0, false, false, 100 + i end)
rawset(_G, "SelectAvailableQuest", function(i) took[#took + 1] = "row " .. i end)
rawset(_G, "AcceptQuest", function() took[#took + 1] = "offer" end)
local offered = 101
rawset(_G, "GetQuestID", function() return offered end)
C_QuestLog.IsQuestTrivial = function(id) return id == 101 end
IsShiftKeyDown = function() return false end
QA.Cfg().enabled = true
QA.Cfg().accept = true
QA.Cfg().skipGrey = true
QA.Apply()
local function Run(label, event)
    wipe(took)
    HARNESS_FIRE_EVENT(event)
    OUT:write("== " .. label .. ": " .. (#took > 0 and table.concat(took, ", ") or "left alone") .. "\n")
end
Run("greeting, first quest gray", "QUEST_GREETING")
Run("gray offer", "QUEST_DETAIL")
offered = 102
Run("normal offer", "QUEST_DETAIL")
QA.Cfg().skipGrey = false
offered = 101
Run("gray offer, skipping off", "QUEST_DETAIL")
QA.Cfg().enabled, QA.Cfg().accept, QA.Cfg().skipGrey = nil, nil, nil
QA.Apply()
