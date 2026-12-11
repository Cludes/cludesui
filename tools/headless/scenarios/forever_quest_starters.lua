-- Quest Starter Alert (CludesUIForeverEssentials_QuestStarters.lua, Forever):
-- a bag holds a quest starter you do not have, one whose quest is already in
-- your log, one whose quest is already done, and a plain item. A bag update names only the first, once; a
-- second update says nothing; a new starter is named; off says nothing.
local CUI = rawget(_G, "CludesUI")
local QST = CUI._QuestStarters
if not QST then
    OUT:write("== no Quest Starter Alert on this client\n")
    return
end
local bags = {
    [0] = {
        { link = "[A Mysterious Letter]", info = { questID = 101, isActive = false } },
        { link = "[Head of VanCleef]", info = { questID = 102, isActive = true } },
        { link = "[Linen Cloth]", info = nil },
        -- Its quest already done: offers nothing, never named.
        { link = "[Head of Rend Blackhand]", info = { questID = 105, isActive = false } },
    },
}
local done = { [105] = true }
C_QuestLog.IsQuestFlaggedCompleted = function(id) return done[id] == true end
C_Container.GetContainerNumSlots = function(bag) return bags[bag] and #bags[bag] or 0 end
C_Container.GetContainerItemQuestInfo = function(bag, slot) return bags[bag] and bags[bag][slot] and bags[bag][slot].info end
C_Container.GetContainerItemLink = function(bag, slot) return bags[bag] and bags[bag][slot] and bags[bag][slot].link end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Update(label)
    HARNESS_FIRE_EVENT("BAG_UPDATE_DELAYED")
    HARNESS_FIRE_EVENT("BAG_UPDATE_DELAYED")
    for _ = 1, 10 do HARNESS_ADVANCE(0.1) end
    OUT:write(("== %s: %s\n"):format(label, #said > 0 and table.concat(said, " / ") or "nothing"))
    wipe(said)
end
CludesUIDB.questStarters = nil
QST.Apply()
Update("looted a letter")
Update("bags change again")
bags[1] = { { link = "[Torn Page]", info = { questID = 103, isActive = false } } }
Update("looted a torn page")
CludesUIDB.questStarters = { enabled = false }
QST.Apply()
bags[1][2] = { link = "[Old Map]", info = { questID = 104, isActive = false } }
Update("off")
CUI.Print = oldPrint
