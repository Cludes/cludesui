-- Pet Happiness Alert (CludesUIForeverEssentials_PetHappiness.lua, Forever):
-- a hunter's pet going happy -> content says nothing (off by default), ->
-- unhappy warns with its damage and diet; a second drop to unhappy within
-- five minutes stays quiet; with "content" on, a drop to content warns.
local CUI = rawget(_G, "CludesUI")
local PH = CUI._PetHappiness
if not PH then
    OUT:write("== no Pet Happiness Alert on this client\n")
    return
end
UnitClass = function() return "Hunter", "HUNTER" end
HasPetUI = function() return true, true end
UnitName = function(u) return u == "pet" and "Wolfie" or "Me" end
local mood, damage = 3, 125
C_PetInfo.GetPetHappiness = function() return mood, damage, 1 end
C_PetInfo.GetPetFoodTypes = function() return { "Meat", "Fish" } end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Mood(m, d, label)
    mood, damage = m, d
    HARNESS_FIRE_EVENT("UNIT_HAPPINESS", "pet")
    OUT:write("== " .. label .. ": " .. (#said > 0 and table.concat(said, " / ") or "(nothing)") .. "\n")
    wipe(said)
end
CludesUIDB.petHappiness = { enabled = true }
PH.Apply()
Mood(3, 125, "happy")
Mood(2, 100, "content")
Mood(1, 75, "unhappy")
Mood(3, 125, "fed, happy")
Mood(1, 75, "unhappy again within five minutes")
CludesUIDB.petHappiness.content = true
Mood(3, 125, "happy")
Mood(2, 100, "content, with the content warning on")
CUI.Print = oldPrint
