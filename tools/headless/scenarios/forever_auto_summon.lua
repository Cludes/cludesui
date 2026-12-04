-- Auto Accept Summon (CludesUIForeverEssentials_AutoSummon.lua, Forever):
-- off, a summon is left alone; on, it is accepted after the wait and chat
-- names who and where; in combat it is left alone; an expired summon is left
-- alone; a blocked ConfirmSummon switches the feature off.
local CUI = rawget(_G, "CludesUI")
local AS = CUI._AutoSummon
if not AS then
    OUT:write("== no Auto Accept Summon on this client\n")
    return
end
local timeLeft, fighting = 110, false
local accepted = 0
C_SummonInfo = C_SummonInfo or {}
C_SummonInfo.GetSummonConfirmTimeLeft = function() return timeLeft end
C_SummonInfo.GetSummonConfirmSummoner = function() return "Grimlock" end
C_SummonInfo.GetSummonConfirmAreaName = function() return "The Deadmines" end
C_SummonInfo.ConfirmSummon = function() accepted = accepted + 1 end
InCombatLockdown = function() return fighting end
UnitAffectingCombat = function() return fighting end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Summon(label)
    HARNESS_FIRE_EVENT("CONFIRM_SUMMON")
    for _ = 1, 20 do HARNESS_ADVANCE(0.1) end
    OUT:write(("== %s: accepted %d%s\n"):format(label, accepted, #said > 0 and (" | " .. table.concat(said, " / ")) or ""))
    accepted = 0
    wipe(said)
end
CludesUIDB.autoSummon = nil
AS.Apply()
Summon("off (default)")
AS.Cfg().enabled = true
AS.Apply()
Summon("on")
fighting = true
Summon("in combat")
-- The fight ends with the summon still waiting: it is accepted then.
fighting = false
HARNESS_FIRE_EVENT("PLAYER_REGEN_ENABLED")
for _ = 1, 20 do HARNESS_ADVANCE(0.1) end
OUT:write(("== fight over, summon still up: accepted %d%s\n"):format(accepted, #said > 0 and (" | " .. table.concat(said, " / ")) or ""))
accepted = 0
wipe(said)
fighting, timeLeft = false, 0
Summon("summon expired")
timeLeft = 110
HARNESS_FIRE_EVENT("ADDON_ACTION_BLOCKED", "CludesUIForeverEssentials", "C_SummonInfo.ConfirmSummon()")
OUT:write("== after a block: setting " .. tostring(AS.Get("enabled")) .. " | " .. table.concat(said, " / ") .. string.char(10))
wipe(said)
Summon("after the block")
CUI.Print = oldPrint
