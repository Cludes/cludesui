-- Gear Sets automatic swaps (CludesUIForeverEssentials_GearSets.lua, Forever):
-- your everyday gear is not a saved set. Entering an inn puts on the
-- "Resting" set; leaving puts back each piece you had on. Leaving while in
-- combat waits for the fight to end.
local CUI = rawget(_G, "CludesUI")
local GS = CUI._GearSets
if not GS then
    OUT:write("== no Gear Sets on this client\n")
    return
end
local worn = { [1] = "Helm of Valor", [5] = "Breastplate of Valor", [16] = "Arcanite Reaper" }
local REST = { [1] = "Lucky Fishing Hat", [5] = "Tuxedo Jacket" }
local resting, fighting = false, false
IsResting = function() return resting end
IsMounted = function() return false end
InCombatLockdown = function() return fighting end
GetInventoryItemLink = function(_, slot) return worn[slot] end
C_EquipmentSet.GetEquipmentSetIDs = function() return { 7 } end
C_EquipmentSet.GetEquipmentSetInfo = function(id)
    local on = worn[1] == REST[1] and worn[5] == REST[5]
    return "Resting", 134400, 7, on
end
C_EquipmentSet.GetEquipmentSetID = function(name) return name == "Resting" and 7 or nil end
C_EquipmentSet.UseEquipmentSet = function() for slot, link in pairs(REST) do worn[slot] = link end end
local equipped = {}
EquipItemByName = function(link, slot) worn[slot] = link; equipped[#equipped + 1] = link end
local cfg = GS.Cfg()
cfg.enabled, cfg.restingSet = true, "Resting"
GS.Apply()
local function Show(label)
    OUT:write(("== %s: head %s, chest %s, weapon %s\n"):format(label, tostring(worn[1]), tostring(worn[5]), tostring(worn[16])))
end
Show("start")
resting = true
HARNESS_FIRE_EVENT("PLAYER_UPDATE_RESTING")
Show("in the inn")
resting, fighting = false, true
HARNESS_FIRE_EVENT("PLAYER_UPDATE_RESTING")
Show("left the inn, in combat")
fighting = false
HARNESS_FIRE_EVENT("PLAYER_REGEN_ENABLED")
Show("fight over")
