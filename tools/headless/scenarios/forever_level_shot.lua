-- Level-Up Screenshot and Boss Kill Screenshot
-- (CludesUIForeverEssentials_LevelShot.lua, Forever): off, nothing; on, one
-- screenshot about 1.5 s after a level-up; Boss Kill Screenshot takes one
-- after the first kill of each boss (not a wipe, not a second kill); if the
-- game blocks Screenshot, both turn themselves off and say so.
local CUI = rawget(_G, "CludesUI")
local LS = CUI._LevelShot
if not LS then
    OUT:write("== no Level-Up Screenshot on this client\n")
    return
end
local shots = 0
Screenshot = function() shots = shots + 1 end
UnitGUID = function() return "Player-1-00000001" end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Tick(n) HARNESS_TICK(0.1, n) end

OUT:write(("== defaults: level-up %s, boss kills %s\n"):format(tostring(LS.Get("enabled")), tostring(LS.Get("bossKills"))))
HARNESS_FIRE_EVENT("PLAYER_LEVEL_UP", 21)
HARNESS_FIRE_EVENT("ENCOUNTER_END", 1084, "Onyxia", 9, 40, 1)
Tick(20)
OUT:write("== both off, level 21 and a kill: screenshots " .. shots .. "\n")

LS.Cfg().enabled = true
LS.Apply()
HARNESS_FIRE_EVENT("PLAYER_LEVEL_UP", 22)
Tick(5)
OUT:write("== level-up on, level 22, after 0.5 s: screenshots " .. shots .. "\n")
Tick(15)
OUT:write("== level-up on, level 22, after 2 s: screenshots " .. shots .. "\n")

LS.Cfg().bossKills = true
LS.Apply()
HARNESS_FIRE_EVENT("ENCOUNTER_END", 585, "Mutanus", 1, 5, 0)
Tick(15)
OUT:write("== boss kills on, a wipe: screenshots " .. shots .. "\n")
HARNESS_FIRE_EVENT("ENCOUNTER_END", 585, "Mutanus", 1, 5, 1)
Tick(15)
OUT:write("== first kill of 585: screenshots " .. shots .. "\n")
HARNESS_FIRE_EVENT("ENCOUNTER_END", 585, "Mutanus", 1, 5, 1)
Tick(15)
OUT:write("== second kill of 585: screenshots " .. shots .. "\n")
HARNESS_FIRE_EVENT("ENCOUNTER_END", 586, "Lord Cobrahn", 1, 5, 1)
Tick(15)
OUT:write("== first kill of 586: screenshots " .. shots .. ", remembered " .. tostring(CludesUIDB.levelShotKills["Player-1-00000001"][585]) .. "\n")

HARNESS_FIRE_EVENT("ADDON_ACTION_BLOCKED", "CludesUIForeverEssentials", "Screenshot()")
OUT:write(("== blocked: level-up on %s, boss kills on %s | %s\n"):format(tostring(LS.Get("enabled")), tostring(LS.Get("bossKills")), table.concat(said, " / ")))
HARNESS_FIRE_EVENT("PLAYER_LEVEL_UP", 23)
HARNESS_FIRE_EVENT("ENCOUNTER_END", 587, "Skum", 1, 5, 1)
Tick(20)
OUT:write("== after block, level 23 and a new boss: screenshots " .. shots .. "\n")
CUI.Print = oldPrint
CludesUIDB.levelShot = nil
CludesUIDB.levelShotKills = nil
