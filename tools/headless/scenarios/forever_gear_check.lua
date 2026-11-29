-- Repair Check (CludesUIForeverEssentials_GearCheck.lua, Forever): entering
-- a dungeon with a broken chest and worn boots names them, worst first;
-- a reload inside says nothing again; outside an instance nothing is said;
-- with everything above the line nothing is said.
local CUI = rawget(_G, "CludesUI")
local GC = CUI._GearCheck
if not GC then
    OUT:write("== no Repair Check on this client\n")
    return
end
local inside = true
local dura = { [1] = { 60, 60 }, [5] = { 0, 100 }, [8] = { 12, 40 }, [16] = { 90, 100 } }
GetInventoryItemDurability = function(slot)
    local d = dura[slot]
    if d then return d[1], d[2] end
end
IsInInstance = function() return inside, inside and "party" or "none" end
GetInstanceInfo = function() return "The Deadmines", "party", 1, "Normal", 5, 0, false, 36 end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Report(label)
    OUT:write("== " .. label .. ": " .. (#said > 0 and table.concat(said, " / ") or "(nothing)") .. "\n")
    wipe(said)
end
CludesUIDB.gearCheck = { enabled = true }
GC.Apply()
HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD", false, false)
for _ = 1, 8 do HARNESS_ADVANCE(0.5) end
Report("entering the Deadmines")
HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD", false, true)
for _ = 1, 8 do HARNESS_ADVANCE(0.5) end
Report("reload inside")
inside = false
HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD", false, false)
for _ = 1, 8 do HARNESS_ADVANCE(0.5) end
Report("outside")
dura = { [1] = { 60, 60 } }
inside = true
HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD", false, false)
for _ = 1, 8 do HARNESS_ADVANCE(0.5) end
Report("repaired, entering again")
CUI.Print = oldPrint
