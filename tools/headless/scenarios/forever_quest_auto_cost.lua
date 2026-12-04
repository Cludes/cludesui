-- Quest Automation (CludesUIForeverEssentials_QuestAutomation.lua, Forever):
-- Auto Turn In hands in a finished quest on its progress page, but never one
-- that costs gold: chat names the quest and the cost and leaves it to you.
local CUI = rawget(_G, "CludesUI")
local QA = CUI._QuestAutomation
if not QA then
    OUT:write("== no Quest Automation on this client\n")
    return
end
local completed, said = 0, {}
local cost = 0
IsQuestCompletable = function() return true end
CompleteQuest = function() completed = completed + 1 end
GetQuestMoneyToGet = function() return cost end
GetTitleText = function() return "The Tome of Divinity" end
IsShiftKeyDown = function() return false end
C_CurrencyInfo = C_CurrencyInfo or {}
C_CurrencyInfo.GetCoinTextureString = function(c) return c .. "c" end
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local cfg = QA.Cfg()
cfg.enabled, cfg.turnIn = true, true
QA.Apply()
local function Try(label, copper)
    cost, completed, said = copper, 0, {}
    HARNESS_FIRE_EVENT("QUEST_PROGRESS")
    OUT:write(("== %s: handed in %d, chat: %s\n"):format(label, completed, table.concat(said, " / ")))
end
Try("no cost", 0)
Try("costs 50 silver", 5000)
IsShiftKeyDown = function() return true end
Try("costs 50 silver, Shift held", 5000)
