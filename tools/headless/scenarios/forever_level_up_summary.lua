-- Level-Up Summary (CludesUIForeverEssentials_XP.lua, Forever): XP per Hour
-- on at level 20 from 0 XP; three kills and two quests turned in, 41 minutes
-- on, level 21: chat says Level 21 reached in 41:00: 3 kills, 2 quests; the
-- stored split keeps the counts; the next level counts from zero.
local CUI = rawget(_G, "CludesUI")
local XP = CUI._XP
if not XP then
    OUT:write("== no XP per Hour on this client\n")
    return
end
local level, xp = 20, 0
UnitXP = function() return xp end
UnitXPMax = function() return 10000 end
UnitLevel = function() return level end
UnitGUID = function() return "Player-1-ME" end
IsResting = function() return false end
GetMaxLevelForPlayerExpansion = function() return 60 end
IsXPUserDisabled = function() return false end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
CludesUIDB.xpTicker = { enabled = true }
XP.ticker.Apply()
for _ = 1, 3 do
    HARNESS_FIRE_EVENT("CHAT_MSG_COMBAT_XP_GAIN", "Defias Thug dies, you gain 150 experience.")
end
HARNESS_FIRE_EVENT("QUEST_TURNED_IN", 64, 800, 0)
HARNESS_FIRE_EVENT("QUEST_TURNED_IN", 65, 900, 0)
for _ = 1, 41 do HARNESS_ADVANCE(60) end
level, xp = 21, 100
HARNESS_FIRE_EVENT("PLAYER_LEVEL_UP", 21)
OUT:write("== ding: " .. table.concat(said, " / ") .. "\n")
local char = CludesUIDB.xpTicker.chars and CludesUIDB.xpTicker.chars["Player-1-ME"]
local split = char and char.levels[20]
OUT:write(("== stored level 20: %s kills, %s quests; level 21 so far: %s kills\n"):format(
    tostring(split and split.kills), tostring(split and split.quests), tostring(char and char.current and (char.current.kills or 0))))
CUI.Print = oldPrint
