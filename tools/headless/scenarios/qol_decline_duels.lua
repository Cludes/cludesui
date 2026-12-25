-- Retail Decline Duels and Decline Pet Duels: off; a stranger's duel and pet
-- duel are declined; a friend's from another realm is left alone; declined
-- too once friends are included; a blocked call switches that one off.
local CUI = rawget(_G, "CludesUI")
if not CUI._ApplyDeclineDuels or CUI.IS_FOREVER then OUT:write("not on this client\n") return end
local duel, pet = 0, 0
CancelDuel = function() duel = duel + 1 end
C_PetBattles.CancelPVPDuel = function() pet = pet + 1 end
C_FriendList.GetFriendInfo = function(name) return name == "Pal-Draenor" and { name = name } or nil end
IsInGuild = function() return false end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Ask(label, who)
    HARNESS_FIRE_EVENT("DUEL_REQUESTED", who)
    HARNESS_FIRE_EVENT("PET_BATTLE_PVP_DUEL_REQUESTED", who)
    OUT:write(label, ": duel ", duel, " pet ", pet, " ", table.concat(said, " / "), "\n")
    duel, pet = 0, 0
    wipe(said)
end
CUI._ApplyDeclineDuels()
Ask("off", "Gankmaster")
CludesUIDB.declineDuels, CludesUIDB.declinePetDuels = true, true
CUI._ApplyDeclineDuels()
Ask("on, stranger", "Gankmaster")
Ask("on, friend", "Pal-Draenor")
CludesUIDB.declineDuelsFriends = true
Ask("friends included", "Pal-Draenor")
HARNESS_FIRE_EVENT("ADDON_ACTION_BLOCKED", "CludesUI", "CancelDuel()")
Ask("after a blocked duel call", "Gankmaster")
CUI.Print = oldPrint
