-- Corpse Finder (CludesUIForeverEssentials_CorpseFinder.lua, Forever): the
-- turn words for bearings around you; a ghost 60 yards south of the corpse
-- facing north sees "60 yards, ahead"; facing west, "to the right"; in a
-- dungeon nothing; off, nothing shows.
local CUI = rawget(_G, "CludesUI")
local CF = CUI._CorpseFinder
if not CF then
    OUT:write("== no Corpse Finder on this client\n")
    return
end
local pi = math.pi
OUT:write(("== ways: %s | %s | %s | %s | %s\n"):format(CF.Way(0, 0), CF.Way(pi / 4, 0), CF.Way(-pi / 2, 0), CF.Way(3 * pi / 4, 0), CF.Way(pi, 0)))
local inside, facing, ghost = false, 0, true
IsInInstance = function() return inside, inside and "party" or "none" end
UnitIsGhost = function() return ghost end
GetPlayerFacing = function() return facing end
C_Map.GetBestMapForUnit = function() return 1429 end
C_Map.GetPlayerMapPosition = function() return { x = 0.5, y = 0.6, GetXY = function(v) return v.x, v.y end } end
C_DeathInfo = C_DeathInfo or {}
C_DeathInfo.GetCorpseMapPosition = function() return { x = 0.5, y = 0.5 } end
-- Map y grows south; world x is north. 0.1 of map = 600 yards here, so 60.
C_Map.GetWorldPosFromMapPos = function(_, pos) return 0, { x = (1 - pos.y) * 600, y = (1 - pos.x) * 600 } end
OUT:write("== facing north: " .. tostring(CF.Line()) .. "\n")
facing = pi / 2
OUT:write("== facing west: " .. tostring(CF.Line()) .. "\n")
inside = true
OUT:write("== in a dungeon: " .. tostring(CF.Line()) .. "\n")
inside = false
CludesUIDB.corpseFinder = { enabled = true }
CF.Apply()
for _ = 1, 3 do HARNESS_ADVANCE(0.25) end
local f = CF.Frame()
OUT:write("== on screen: " .. tostring(f and f:IsShown() and f.text:GetText()) .. "\n")
ghost = false
for _ = 1, 3 do HARNESS_ADVANCE(0.25) end
OUT:write("== alive again, shown: " .. tostring(f and f:IsShown()) .. "\n")
-- Across a zone border: the corpse is not on your zone's map (1429), only on
-- its parent, the continent (1415), where it is 60 yards north as before.
ghost = true
facing = 0
C_DeathInfo.GetCorpseMapPosition = function(map) return map == 1415 and { x = 0.5, y = 0.5 } or nil end
C_Map.GetMapInfo = function(map) return map == 1429 and { parentMapID = 1415 } or { parentMapID = 0 } end
OUT:write("== corpse in the next zone: " .. tostring(CF.Line()) .. "\n")
C_DeathInfo.GetCorpseMapPosition = function() return nil end
OUT:write("== corpse on no map: " .. tostring(CF.Line()) .. "\n")
