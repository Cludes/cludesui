-- Training Planner level-up line (CludesUIForeverEssentials_Training.lua,
-- Forever): reaching a level with new spells names them and the cost; with
-- too little gold it also says how much you are short, with enough it does
-- not. Uses a one-level stand-in spell list.
local CUI = rawget(_G, "CludesUI")
local mod = CUI and CUI._ModuleNS and CUI._ModuleNS.CludesUIForeverEssentials
if not (mod and mod.TrainingPlan) then
    OUT:write("== no Training Planner on this client\n")
    return
end
local _, class = UnitClass("player")
mod.TrainingData = { [class] = { [10] = { { 9001, 1500 }, { 9002, 2500 } } } }
local level, money = 10, 1000
UnitLevel = function() return level end
GetMoney = function() return money end
C_SpellBook.IsSpellKnown = function() return false end
GetCoinTextureString = function(c) return c .. "c" end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function LevelUp(label)
    HARNESS_FIRE_EVENT("PLAYER_LEVEL_UP", level)
    for _ = 1, 12 do HARNESS_ADVANCE(0.25) end
    OUT:write(("== %s: %s\n"):format(label, #said > 0 and table.concat(said, " / ") or "nothing"))
    wipe(said)
end
LevelUp("level 10 with 1000c")
money = 5000
LevelUp("level 10 with 5000c")
CUI.Print = oldPrint
