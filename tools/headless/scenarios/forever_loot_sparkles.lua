-- Loot Sparkles (CludesUIForeverEssentials_LootSparkles.lua, Forever): on, the
-- hidden sparkle setting is written to 1; switched off out of combat it goes
-- back to 0 at once; switched off in combat it goes back to 0 when the fight
-- ends (before: it stayed 1).
local CUI = rawget(_G, "CludesUI")
local LS = CUI and CUI._LootSparkles
if not LS then
    OUT:write("== no Loot Sparkles on this client\n")
    return
end
local cvar = "0"
C_CVar.GetCVar = function(name) return name == "outlineModeShowLootEffectWhenDisabled" and cvar or nil end
C_CVar.SetCVar = function(name, value) if name == "outlineModeShowLootEffectWhenDisabled" then cvar = value end end
local fighting = false
InCombatLockdown = function() return fighting end
local oldPrint = CUI.Print
CUI.Print = function() end
local function State(label) OUT:write(("== %s: setting %s\n"):format(label, cvar)) end

LS.SetEnabled(true)
State("on")
LS.SetEnabled(false)
State("off out of combat")
LS.SetEnabled(true)
State("on again")
fighting = true
LS.SetEnabled(false)
State("off in combat")
fighting = false
HARNESS_FIRE_EVENT("PLAYER_REGEN_ENABLED")
State("after the fight")
CUI.Print = oldPrint
