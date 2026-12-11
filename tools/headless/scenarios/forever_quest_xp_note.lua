-- Quest XP Share (CludesUIForeverEssentials_QuestXPNote.lua, Forever): off,
-- nothing; on, a hand-in names its XP with commas and its share of a level;
-- a tiny reward reads less than 1%; a quest with no XP (at the level cap)
-- says nothing.
local CUI = rawget(_G, "CludesUI")
local QX = CUI._QuestXPNote
if not QX then
    OUT:write("== no Quest XP Share on this client\n")
    return
end
local most = 10400
UnitXPMax = function() return most end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function TurnIn(xp, label)
    HARNESS_FIRE_EVENT("QUEST_TURNED_IN", 123, xp, 500)
    local mine = {}
    for _, line in ipairs(said) do
        if line:find("^Quest XP:") then mine[#mine + 1] = line end
    end
    OUT:write(("== %s: %s\n"):format(label, #mine > 0 and table.concat(mine, " / ") or "(nothing)"))
    wipe(said)
end

OUT:write("== default on " .. tostring(QX.Get("enabled")) .. "\n")
TurnIn(1250, "off, 1250 XP")
QX.Cfg().enabled = true
QX.Apply()
TurnIn(1250, "on, 1250 XP of 10400")
TurnIn(42, "42 XP")
most = 1250000
TurnIn(1250000, "a whole level, big numbers")
TurnIn(0, "no XP")
-- With its title known, the line names the quest.
most = 10400
C_QuestLog.GetTitleForQuestID = function(id) return id == 123 and "The Defias Brotherhood" or nil end
TurnIn(1250, "titled quest")
QX.Cfg().enabled = nil
QX.Apply()
CUI.Print = oldPrint
