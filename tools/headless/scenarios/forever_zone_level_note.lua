-- Zone Level Note (CludesUIForeverEssentials_ZoneLevels.lua, Forever): off,
-- nothing; on, entering a zone with a range says it once against your level;
-- the same zone again says nothing; a map inside a zone (a town) counts as
-- that zone; a zone above you and one below read so; nothing in an instance.
local CUI = rawget(_G, "CludesUI")
local ZL = CUI._ZoneLevels
if not ZL then
    OUT:write("== no Zone Levels on this client\n")
    return
end
local MAPS = {
    [1436] = { name = "Westfall", parentMapID = 1415 },
    [1431] = { name = "Duskwood", parentMapID = 1415 },
    [1429] = { name = "Elwynn Forest", parentMapID = 1415 },
    [9001] = { name = "Sentinel Hill", parentMapID = 1436 },
    [1415] = { name = "Eastern Kingdoms", parentMapID = 947 },
}
local here, inside, level = 1436, false, 14
C_Map.GetBestMapForUnit = function() return here end
C_Map.GetMapInfo = function(id) return MAPS[id] end
IsInInstance = function() return inside end
local instanceID = 36 -- The Deadmines
GetInstanceInfo = function() return "The Deadmines", "party", 1, "Normal", 5, 0, false, instanceID end
UnitLevel = function() return level end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Enter(mapID, label)
    here = mapID
    HARNESS_FIRE_EVENT("ZONE_CHANGED_NEW_AREA")
    OUT:write(("== %s: %s\n"):format(label, #said > 0 and table.concat(said, " / ") or "(nothing)"))
    wipe(said)
end

OUT:write("== default on " .. tostring(ZL.Get("note")) .. "\n")
Enter(1436, "off, Westfall")
ZL.Cfg().note = true
ZL.Apply()
Enter(1436, "on, Westfall at 14")
Enter(9001, "Sentinel Hill (in Westfall)")
Enter(1431, "Duskwood at 14")
Enter(1429, "Elwynn Forest at 14")
inside = true
Enter(1431, "inside a dungeon, Dungeon Level Note off")
ZL.Cfg().dungeonNote = true
ZL.Apply()
Enter(1431, "inside The Deadmines, Dungeon Level Note on")
Enter(1431, "The Deadmines again")
instanceID = 999999
Enter(1431, "a dungeon with no data")
inside = false
ZL.Cfg().dungeonNote = nil
ZL.Cfg().note = nil
ZL.Apply()
Enter(1436, "off again")
CUI.Print = oldPrint
