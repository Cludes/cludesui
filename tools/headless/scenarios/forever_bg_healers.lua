-- Healer Marks in Battlegrounds (CludesUIForeverEssentials_BGHealers.lua,
-- Forever): a Horde player in a battleground. The scoreboard has an
-- Alliance healer, an Alliance warrior, a Horde healer (an ally) and an
-- Alliance priest who has barely healed. Only the first is a healer; their
-- nameplate gets the icon, the warrior's does not; off, nothing is marked.
local CUI = rawget(_G, "CludesUI")
local HM = CUI._BGHealers
if not HM then
    OUT:write("== no Healer Marks on this client\n")
    return
end
IsInInstance = function() return true, "pvp" end
UnitFactionGroup = function() return "Horde" end
local board = {
    { name = "Holyman-Realm", faction = 1, healingDone = 42000, damageDone = 3000 },
    { name = "Smashy", faction = 1, healingDone = 800, damageDone = 35000 },
    { name = "OurHealer", faction = 0, healingDone = 50000, damageDone = 1000 },
    { name = "Newpriest", faction = 1, healingDone = 900, damageDone = 100 },
}
GetNumBattlefieldScores = function() return #board end
C_PvP = C_PvP or {}
C_PvP.GetScoreInfo = function(i) return board[i] end
local plates, names = {}, { nameplate1 = "Holyman", nameplate2 = "Smashy" }
for unit in pairs(names) do plates[unit] = CreateFrame("Frame", nil, UIParent) end
C_NamePlate.GetNamePlateForUnit = function(u) return plates[u] end
C_NamePlate.GetNamePlates = function() return {} end
UnitName = function(u) return names[u] end
UnitIsPlayer = function() return true end
UnitIsEnemy = function() return true end
local function Marked(unit)
    for _, region in ipairs({ plates[unit]:GetRegions() }) do
        if region:IsShown() then return "icon" end
    end
    return "none"
end
CludesUIDB.bgHealers = nil
HM.Apply()
HARNESS_FIRE_EVENT("UPDATE_BATTLEFIELD_SCORE")
HARNESS_FIRE_EVENT("NAME_PLATE_UNIT_ADDED", "nameplate1")
OUT:write("== off (default): Holyman " .. Marked("nameplate1") .. "\n")
HM.Cfg().enabled = true
HM.Apply()
HARNESS_FIRE_EVENT("UPDATE_BATTLEFIELD_SCORE")
local list = {}
for name in pairs(HM.Healers()) do list[#list + 1] = name end
table.sort(list)
OUT:write("== healers: " .. table.concat(list, ", ") .. "\n")
HARNESS_FIRE_EVENT("NAME_PLATE_UNIT_ADDED", "nameplate1")
HARNESS_FIRE_EVENT("NAME_PLATE_UNIT_ADDED", "nameplate2")
OUT:write("== Holyman " .. Marked("nameplate1") .. ", Smashy " .. Marked("nameplate2") .. "\n")
