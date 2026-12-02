-- Level-Up Screenshot (CludesUIForeverEssentials_LevelShot.lua, Forever): off,
-- a level-up takes no screenshot; on, one screenshot about 1.5 s after it;
-- if the game blocks Screenshot, the feature turns itself off and says so.
local CUI = rawget(_G, "CludesUI")
local LS = CUI._LevelShot
if not LS then
    OUT:write("== no Level-Up Screenshot on this client\n")
    return
end
local shots = 0
Screenshot = function() shots = shots + 1 end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

OUT:write("== default on " .. tostring(LS.Get("enabled")) .. "\n")
HARNESS_FIRE_EVENT("PLAYER_LEVEL_UP", 21)
HARNESS_TICK(0.1, 20)
OUT:write("== off, level 21: screenshots " .. shots .. "\n")

LS.Cfg().enabled = true
LS.Apply()
HARNESS_FIRE_EVENT("PLAYER_LEVEL_UP", 22)
HARNESS_TICK(0.1, 5)
OUT:write("== on, level 22, after 0.5 s: screenshots " .. shots .. "\n")
HARNESS_TICK(0.1, 15)
OUT:write("== on, level 22, after 2 s: screenshots " .. shots .. "\n")

HARNESS_FIRE_EVENT("ADDON_ACTION_BLOCKED", "CludesUIForeverEssentials", "Screenshot()")
OUT:write("== blocked: still on " .. tostring(LS.Get("enabled")) .. " | " .. table.concat(said, " / ") .. "\n")
HARNESS_FIRE_EVENT("PLAYER_LEVEL_UP", 23)
HARNESS_TICK(0.1, 20)
OUT:write("== after block, level 23: screenshots " .. shots .. "\n")
CUI.Print = oldPrint
CludesUIDB.levelShot = nil
