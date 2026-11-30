-- Auto Dismount and Auto Stand (CludesUIForeverEssentials_AutoDismount.lua,
-- Forever): mounted, a "you are mounted" error dismounts; an unrelated error
-- does nothing; not mounted, nothing; opening a flight map mounted dismounts;
-- a "you must be standing" error stands you up unless Auto Stand is off; a
-- blocked Dismount switches the feature off.
local CUI = rawget(_G, "CludesUI")
local AD = CUI._AutoDismount
if not AD then
    OUT:write("== no Auto Dismount on this client\n")
    return
end
local mounted = true
local did = {}
IsMounted = function() return mounted end
Dismount = function() did[#did + 1] = "dismount" mounted = false end
DoEmote = function(e) did[#did + 1] = "emote " .. e end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Try(label, event, msg)
    HARNESS_FIRE_EVENT(event, 1, msg)
    OUT:write(("== %s: %s%s\n"):format(label, #did > 0 and table.concat(did, ", ") or "nothing",
        #said > 0 and (" | " .. table.concat(said, " / ")) or ""))
    wipe(did)
    wipe(said)
end
CludesUIDB.autoDismount = nil
AD.Apply()
Try("mounted, cast fails (mounted)", "UI_ERROR_MESSAGE", "SPELL_FAILED_NOT_MOUNTED")
Try("not mounted, attack fails (mounted)", "UI_ERROR_MESSAGE", "ERR_ATTACK_MOUNTED")
mounted = true
Try("mounted, out of range", "UI_ERROR_MESSAGE", "ERR_OUT_OF_RANGE")
Try("mounted, flight map opens", "TAXIMAP_OPENED")
Try("sitting, cast fails (standing)", "UI_ERROR_MESSAGE", "SPELL_FAILED_NOT_STANDING")
AD.Cfg().stand = false
Try("Auto Stand off, loot fails (standing)", "UI_ERROR_MESSAGE", "ERR_LOOT_NOTSTANDING")
mounted = true
HARNESS_FIRE_EVENT("ADDON_ACTION_BLOCKED", "CludesUIForeverEssentials", "Dismount()")
Try("after the game blocked it", "UI_ERROR_MESSAGE", "ERR_NOT_WHILE_MOUNTED")
OUT:write("== setting now " .. tostring(CludesUIDB.autoDismount.enabled) .. string.char(10))
CUI.Print = oldPrint
