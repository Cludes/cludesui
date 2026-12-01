-- Where to Level (/czones, CludesUIForeverEssentials_ZoneLevels.lua,
-- Forever): a level 24 gets the zones and dungeons within two levels of
-- their ranges, lowest first; a level 60 gets the 60 zones and no raids.
local CUI = rawget(_G, "CludesUI")
local ZL = CUI._ZoneLevels
if not (ZL and ZL.WhereToLevel) then
    OUT:write("== no Where to Level on this client\n")
    return
end
local NAMES = {
    [1433] = "Redridge Mountains", [1431] = "Duskwood", [1437] = "Wetlands", [1424] = "Hillsbrad Foothills",
    [1413] = "The Barrens", [1442] = "Stonetalon Mountains", [1440] = "Ashenvale", [1441] = "Thousand Needles",
    [1423] = "Eastern Plaguelands", [1430] = "Deadwind Pass", [1451] = "Silithus", [1428] = "Burning Steppes",
    [1422] = "Western Plaguelands",
}
C_Map.GetMapInfo = function(id) return NAMES[id] and { name = NAMES[id] } or nil end
local level = 24
UnitLevel = function() return level end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
SlashCmdList.CUIZONES("")
for _, l in ipairs(said) do OUT:write("== 24: " .. l .. "\n") end
wipe(said)
level = 60
SlashCmdList.CUIZONES("")
for _, l in ipairs(said) do OUT:write("== 60: " .. l .. "\n") end
CUI.Print = oldPrint
