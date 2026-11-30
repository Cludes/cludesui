-- Raid Check (CludesUIForeverEssentials_RaidCheck.lua, Forever): a raid of
-- six (you a healer in Dustwallow Marsh): a tank here, an offline mage, a
-- rogue in Orgrimmar, a dead priest, a level 58 warrior. The check names each,
-- counts roles, posts one line to raid chat, and runs on a ready check you
-- start but not on someone else's.
local CUI = rawget(_G, "CludesUI")
local RC = CUI._RaidCheck
if not RC then
    OUT:write("== no Raid Check on this client\n")
    return
end
local roster = {
    { "Me", 60, "Dustwallow Marsh", true, false, "HEALER" },
    { "Tanky-Realm", 60, "Dustwallow Marsh", true, false, "TANK" },
    { "Frosty", 60, "Ironforge", false, false, "DAMAGER" },
    { "Stabby", 60, "Orgrimmar", true, false, "DAMAGER" },
    { "Holy", 60, "Dustwallow Marsh", true, true, "HEALER" },
    { "Smash", 58, "Dustwallow Marsh", true, false, "NONE" },
}
IsInRaid = function() return true end
IsInGroup = function() return true end
GetNumGroupMembers = function() return #roster end
GetRaidRosterInfo = function(i)
    local r = roster[i]
    return r[1], 0, 1, r[2], "Warrior", "WARRIOR", r[3], r[4], r[5], nil, nil, r[6]
end
UnitName = function() return "Me" end
UnitGroupRolesAssigned = function() return "HEALER" end
GetRealZoneText = function() return "Dustwallow Marsh" end
local said, sent = {}, {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
SendChatMessage = function(t, ch) sent[#sent + 1] = ch .. ": " .. t end
if C_ChatInfo then C_ChatInfo.SendChatMessage = SendChatMessage end
RC.Show()
for _, l in ipairs(said) do OUT:write("== " .. l .. "\n") end
wipe(said)
RC.Post()
OUT:write("== posted " .. table.concat(sent, " / ") .. "\n")
HARNESS_FIRE_EVENT("READY_CHECK", "Tanky-Realm", 30)
OUT:write("== someone else's ready check: " .. #said .. " lines\n")
HARNESS_FIRE_EVENT("READY_CHECK", "Me", 30)
OUT:write("== my ready check: " .. #said .. " lines\n")
CUI.Print = oldPrint
