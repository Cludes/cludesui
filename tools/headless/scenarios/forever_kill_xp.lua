-- Kill XP on Tooltips (CludesUIForeverEssentials_KillXP.lua, Forever): a
-- Defias Thug kill line (120 with a 60 rested bonus) teaches its XP without
-- the bonus; the thug's line then reads "Kill XP: 60 (~67 to level)", a kill
-- with no bonus is kept whole, an unknown mob has none, a
-- new level forgets it, switched off nothing is learned.
local CUI = rawget(_G, "CludesUI")
local KX = CUI._KillXP
if not KX then
    OUT:write("== no Kill XP on Tooltips on this client\n")
    return
end
COMBATLOG_XPGAIN_FIRSTPERSON = "%s dies, you gain %d experience."
COMBATLOG_XPGAIN_EXHAUSTION1 = "%s dies, you gain %d experience. (%s exp %s bonus)"
local level = 20
UnitLevel = function() return level end
UnitXP = function() return 1000 end
UnitXPMax = function() return 5000 end
local rested = 0
GetXPExhaustion = function() return rested end
CludesUIDB.killXP = nil
KX.Apply()
HARNESS_FIRE_EVENT("CHAT_MSG_COMBAT_XP_GAIN", "Defias Thug dies, you gain 120 experience. (+60 exp Rested bonus)")
OUT:write("== Defias Thug: " .. tostring(KX.Line("Defias Thug")) .. "\n")
HARNESS_FIRE_EVENT("CHAT_MSG_COMBAT_XP_GAIN", "Riverpaw Gnoll dies, you gain 95 experience.")
-- With 1200 rested XP the first 20 thugs give double: 20 + 27 kills, not 67.
rested = 1200
OUT:write("== Defias Thug, 1200 rested: " .. tostring(KX.Line("Defias Thug")) .. "\n")
rested = 0
OUT:write("== Riverpaw Gnoll: " .. tostring(KX.Line("Riverpaw Gnoll")) .. "\n")
OUT:write("== Kobold Miner: " .. tostring(KX.Line("Kobold Miner")) .. "\n")
level = 21
OUT:write("== after a new level: " .. tostring(KX.Line("Defias Thug")) .. "\n")
KX.Cfg().enabled = false
KX.Apply()
HARNESS_FIRE_EVENT("CHAT_MSG_COMBAT_XP_GAIN", "Defias Pillager dies, you gain 130 experience.")
OUT:write("== switched off, Defias Pillager: " .. tostring(KX.Line("Defias Pillager")) .. "\n")
