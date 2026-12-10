-- Quest Log Space (CludesUIForeverEssentials_QuestLogSpace.lua, Forever): a
-- level 30 with room for 25 quests. At 20 quests accepting one says nothing;
-- at 23 it says room for 2 and names the quests far below level 30 (lowest
-- first; finished ones are listed to hand in, never to abandon); at 25 it
-- says the log is full.
local CUI = rawget(_G, "CludesUI")
local QLS = CUI._QuestLogSpace
if not QLS then
    OUT:write("== no Quest Log Space on this client\n")
    return
end
local log = {}
local function Fill(n)
    wipe(log)
    log[1] = { title = "Westfall", isHeader = true }
    for i = 1, n do
        log[#log + 1] = { title = "Quest " .. i, level = 25 + (i % 6) }
    end
    if n >= 3 then
        log[2].title, log[2].level = "The Collector", 12
        log[3].title, log[3].level = "Red Leather Bandanas", 18
        log[4].title, log[4].level = "Hidden Thing", 5
        log[4].isHidden = true
        -- Finished: listed to hand in, never to abandon, even far below level.
        log[5].title, log[5].level, log[5].questID = "Bounty on Murlocs", 10, 905
        log[6].title, log[6].questID = "The Defias Brotherhood", 906
    end
end
C_QuestLog.GetNumQuestLogEntries = function() return #log end
C_QuestLog.GetInfo = function(i) return log[i] end
C_QuestLog.GetMaxNumQuestsCanAccept = function() return 25 end
local DONE = { [905] = true, [906] = true }
C_QuestLog.IsComplete = function(id) return DONE[id] == true end
UnitLevel = function() return 30 end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
CludesUIDB.questLogSpace = { enabled = true }
QLS.Apply()
for _, n in ipairs({ 20, 24, 26 }) do
    Fill(n)
    HARNESS_FIRE_EVENT("QUEST_ACCEPTED", 100 + n)
    for _ = 1, 4 do HARNESS_ADVANCE(0.25) end
    OUT:write(("== %d quests shown: %s\n"):format(n - 1, #said > 0 and table.concat(said, " / ") or "(nothing)"))
    wipe(said)
end
CUI.Print = oldPrint
