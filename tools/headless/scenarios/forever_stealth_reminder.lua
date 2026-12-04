-- Stealth Reminder (CludesUIForeverEssentials_CombatExtras.lua, Forever): a
-- rogue out of combat and out of stealth sees "Not stealthed"; not while
-- stealthed, resting, mounted or on a flight path.
-- Run as a rogue: COMPARE_CLASS=ROGUE (the class is read when the file loads).
local CUI = rawget(_G, "CludesUI")
local CE = CUI._CombatExtras
if not CE then
    OUT:write("== no Combat Extras on this client\n")
    return
end
UnitClass = function() return "Rogue", "ROGUE" end
local state = { stealthed = false, resting = false, mounted = false, taxi = false }
IsStealthed = function() return state.stealthed end
IsResting = function() return state.resting end
IsMounted = function() return state.mounted end
UnitOnTaxi = function() return state.taxi end
InCombatLockdown = function() return false end
UnitIsDeadOrGhost = function() return false end
CE.stealth.Cfg().enabled = true
CE.stealth.Apply()
local function Check(label, key)
    if key then state[key] = true end
    HARNESS_FIRE_EVENT("UPDATE_STEALTH")
    local f = _G.CludesUIStealthReminder
    OUT:write(("== %s: reminder %s\n"):format(label, tostring(f and f:IsShown())))
    if key then state[key] = false end
end
Check("out in the world")
Check("stealthed", "stealthed")
Check("at an inn", "resting")
Check("mounted", "mounted")
Check("on a flight path", "taxi")
