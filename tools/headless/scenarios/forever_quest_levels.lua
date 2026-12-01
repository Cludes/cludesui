-- Quest Level in Quest Window (CludesUIForeverEssentials_QuestLevels.lua,
-- Forever): a quest from the quest data offered by an NPC gets its level
-- after the title, once even if the window redraws; a quest not in the data,
-- the quest log view, and the setting off leave the title alone.
local CUI = rawget(_G, "CludesUI")
local QLV = CUI._QuestLevels
if not QLV then
    OUT:write("== no Quest Level in Quest Window on this client\n")
    return
end
local QL = CUI._QuestList
local known = 2 -- find a quest ID the data has
for id = 1, 30000 do
    if QL.QuestLevel(id) then known = id break end
end
UnitLevel = function() return 30 end
UnitEffectiveLevel = function() return 30 end
C_QuestLog.GetTrivialRange = function() return 8 end
QuestInfoTitleHeader = QuestInfoTitleHeader or UIParent:CreateFontString(nil, "OVERLAY")
QuestInfoFrame = QuestInfoFrame or CreateFrame("Frame")
local questID = known
GetQuestID = function() return questID end
local function Show(label, title)
    QuestInfoTitleHeader:SetText(title)
    QLV.Update()
    OUT:write(("== %s: %s\n"):format(label, (QuestInfoTitleHeader:GetText():gsub("|c%x%x(%x%x%x%x%x%x)", "{%1}"):gsub("|r", ""))))
end
OUT:write("== quest " .. known .. " level " .. tostring(QL.QuestLevel(known)) .. "\n")
Show("offered", "A Quest")
QLV.Update()
OUT:write("== redrawn once more: " .. (QuestInfoTitleHeader:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) .. "\n")
questID = 999999
Show("not in the data", "Unknown Quest")
questID = known
QuestInfoFrame.questLog = true
Show("quest log view", "A Quest")
QuestInfoFrame.questLog = nil
QLV.Cfg().enabled = false
Show("setting off", "A Quest")
