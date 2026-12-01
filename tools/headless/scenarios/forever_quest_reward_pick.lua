-- Pick Most Valuable Reward (Quest Automation, Forever): a quest with three
-- reward choices (a 2 gold sword, a 50 silver cloak, 5 potions at 30 silver
-- each). Auto Turn In alone stops and takes nothing; with Pick Most Valuable
-- it takes the sword; when one choice's price is not known yet it stops; a
-- single reward is taken either way; holding Shift does nothing.
local CUI = rawget(_G, "CludesUI")
local QA = CUI._QuestAutomation
if not QA then
    OUT:write("== no Quest Automation on this client\n")
    return
end
local CHOICES = {
    { link = "item:1", price = 20000, total = 1 },
    { link = "item:2", price = 5000, total = 1 },
    { link = "item:3", price = 3000, total = 5 },
}
local count = 3
GetNumQuestChoices = function() return count end
GetQuestItemInfo = function(_, i) return "x", 0, CHOICES[i].total end
GetQuestItemLink = function(_, i) return CHOICES[i].link end
C_Item.GetItemInfo = function(link)
    for _, c in ipairs(CHOICES) do
        if c.link == link then return "x", link, 2, 10, 10, "Weapon", "Sword", 1, "", 0, c.price end
    end
end
local shift = false
IsShiftKeyDown = function() return shift end
local taken
GetQuestReward = function(i) taken = i end
local function TurnIn(label)
    taken = nil
    HARNESS_FIRE_EVENT("QUEST_COMPLETE")
    OUT:write(("== %s: took %s\n"):format(label, tostring(taken)))
end
CludesUIDB.questAutomation = { enabled = true }
QA.Apply()
TurnIn("three choices, Pick Most Valuable off")
QA.Cfg().pickValuable = true
TurnIn("three choices, Pick Most Valuable on")
CHOICES[2].price = nil
TurnIn("one price not known yet")
CHOICES[2].price = 5000
count = 1
TurnIn("one reward")
count = 3
shift = true
TurnIn("holding Shift")
