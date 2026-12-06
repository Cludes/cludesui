-- Quest Sharing (CludesUIForeverEssentials_QuestShare.lua, Forever): in a
-- party of Sneaky and Holy, /cshare shares the quests one of them lacks
-- (with who lacks it), skips one both have and one that cannot be shared,
-- three seconds apart; with everyone up to date it says so; solo it asks you
-- to group.
local CUI = rawget(_G, "CludesUI")
local QS = CUI._QuestShare
if not QS then
    OUT:write("== no Quest Sharing on this client\n")
    return
end
local log = {
    { title = "Westfall", isHeader = true },
    { title = "The Defias Brotherhood", questID = 155 },
    { title = "Red Leather Bandanas", questID = 153 },
    { title = "The Forgotten Heirloom", questID = 64 },
    { title = "A Personal Errand", questID = 999 },
}
local onQuest = { party1 = { [155] = true, [153] = true }, party2 = { [155] = true } }
local grouped = true
IsInGroup = function() return grouped end
IsInRaid = function() return false end
GetNumSubgroupMembers = function() return 2 end
UnitExists = function(u) return u == "party1" or u == "party2" end
UnitIsConnected = function() return true end
UnitName = function(u) return ({ party1 = "Sneaky", party2 = "Holy" })[u] end
InCombatLockdown = function() return false end
C_QuestLog.GetNumQuestLogEntries = function() return #log end
C_QuestLog.GetInfo = function(i) return log[i] end
C_QuestLog.IsPushableQuest = function(id) return id ~= 999 end
C_QuestLog.IsUnitOnQuest = function(unit, id) return onQuest[unit][id] == true end
C_QuestLog.GetLogIndexForQuestID = function(id)
    for i, q in ipairs(log) do
        if q.questID == id then return i end
    end
end
C_QuestLog.SetSelectedQuest = function() end
local pushed = {}
QuestLogPushQuest = function(index) pushed[#pushed + 1] = log[index].title end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Report(label)
    OUT:write("== " .. label .. ": " .. table.concat(said, " / ") .. "\n")
    if #pushed > 0 then OUT:write("   shared: " .. table.concat(pushed, ", ") .. "\n") end
    wipe(said)
    wipe(pushed)
end

CludesUIDB.questShare = { enabled = true }
QS.Share()
for _ = 1, 40 do HARNESS_ADVANCE(0.25) end
Report("party missing two")

onQuest.party1[64], onQuest.party2[153], onQuest.party2[64] = true, true, true
QS.Share()
Report("everyone up to date")

grouped = false
QS.Share()
Report("solo")

CludesUIDB.questShare.enabled = false
QS.Share()
Report("Quest Sharing off")
CludesUIDB.questShare.enabled = true

-- Share on Accept: off by default nothing is pushed; on, accepting a quest in
-- a party shares it a moment later; solo it does not.
local function Accept(label, id)
    wipe(pushed)
    wipe(said)
    HARNESS_FIRE_EVENT("QUEST_ACCEPTED", id)
    for _ = 1, 8 do HARNESS_ADVANCE(0.25) end
    OUT:write(("== %s: pushed %s | %s\n"):format(label, #pushed > 0 and table.concat(pushed, ", ") or "nothing", table.concat(said, " / ")))
end
C_QuestLog.IsPushableQuest = function() return true end
C_QuestLog.GetTitleForQuestID = function(id) for _, q in ipairs(log) do if q.questID == id then return q.title end end end
grouped = true
onQuest.party1[64], onQuest.party2[64] = nil, nil -- a quest nobody else has yet
QS.Apply()
Accept("accept, Share on Accept off", 64)
QS.Cfg().autoShare = true
QS.Apply()
Accept("accept in a party", 64)
-- A quest the party shared with you: everyone has it, so it is not shared back.
Accept("accept a quest both party members already have", 155)
grouped = false
Accept("accept solo", 64)
CUI.Print = oldPrint
