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

-- Ready Check Summary: Tanky ready, Holy not ready, Stabby no answer.
local units = { raid1 = "Me", raid2 = "Tanky", raid3 = "Holy", raid4 = "Stabby" }
GetNumGroupMembers = function() return 4 end
UnitExists = function(u) return units[u] ~= nil end
UnitIsUnit = function(a, b) return a == b or (units[a] == "Me" and b == "player") end
UnitName = function(u) return units[u] or (u == "player" and "Me") or nil end
wipe(said)
HARNESS_FIRE_EVENT("READY_CHECK", "Me", 30)
wipe(said)
HARNESS_FIRE_EVENT("READY_CHECK_CONFIRM", "raid2", true)
HARNESS_FIRE_EVENT("READY_CHECK_CONFIRM", "raid3", false)
HARNESS_FIRE_EVENT("READY_CHECK_FINISHED", false)
OUT:write("== my ready check ends: " .. table.concat(said, " / ") .. "\n")
wipe(said)
HARNESS_FIRE_EVENT("READY_CHECK", "Me", 30)
wipe(said)
for _, u in ipairs({ "raid2", "raid3", "raid4" }) do HARNESS_FIRE_EVENT("READY_CHECK_CONFIRM", u, true) end
HARNESS_FIRE_EVENT("READY_CHECK_FINISHED", false)
OUT:write("== everyone ready: " .. table.concat(said, " / ") .. "\n")
wipe(said)
HARNESS_FIRE_EVENT("READY_CHECK", "Tanky", 30)
HARNESS_FIRE_EVENT("READY_CHECK_CONFIRM", "raid3", false)
HARNESS_FIRE_EVENT("READY_CHECK_FINISHED", false)
OUT:write("== someone else's check ends: " .. (#said > 0 and table.concat(said, " / ") or "nothing") .. "\n")
CUI.Print = oldPrint

-- Drakefire Amulet check at level 60: I have it, Tanky answers yes, Holy no,
-- Stabby never answers; someone asking me gets an addon whisper back.
local sentAddon = {}
C_ChatInfo.SendAddonMessage = function(prefix, text, channel, target) sentAddon[#sentAddon + 1] = prefix .. " " .. text .. " " .. channel .. (target and (" " .. target) or "") end
C_Item = C_Item or {}
C_Item.GetItemCount = function(id) return id == 16309 and 1 or 0 end
UnitLevel = function() return 60 end
UnitResistance = function(_, school) if school == 2 then return 0, 85, 85, 0 end return 0, 0, 0, 0 end
CludesUIDB.raidCheck = nil
CUI._RaidCheck.Apply()
wipe(said)
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
CUI._RaidCheck.Show()
HARNESS_FIRE_EVENT("CHAT_MSG_ADDON", "CUIRC", "A1 F120 D96", "WHISPER", "Tanky-Realm")
HARNESS_FIRE_EVENT("CHAT_MSG_ADDON", "CUIRC", "A0 F15 D12", "WHISPER", "Holy")
for _ = 1, 25 do HARNESS_ADVANCE(0.1) end
OUT:write("== amulet: " .. tostring(said[#said]) .. string.char(10))
OUT:write("== asked with: " .. tostring(sentAddon[1]) .. string.char(10))
wipe(sentAddon)
HARNESS_FIRE_EVENT("CHAT_MSG_ADDON", "CUIRC", "Q", "RAID", "Holy-Realm")
OUT:write("== answered: " .. tostring(sentAddon[1]) .. string.char(10))
CUI.Print = oldPrint

-- A 40-player raid with 30 still in their capitals: every posted line fits
-- a chat line (255 characters).
roster = { { "Me", 60, "Dustwallow Marsh", true, false, "HEALER" } }
for i = 2, 40 do
    roster[i] = { "Raidmember" .. i, i % 7 == 0 and 58 or 60, i <= 31 and "Orgrimmar" or "Dustwallow Marsh", true, false, "DAMAGER" }
end
GetNumGroupMembers = function() return #roster end
UnitExists = function() return true end
UnitName = function() return "Me" end
wipe(sent)
RC.Post()
local longest = 0
for _, line in ipairs(sent) do longest = math.max(longest, #line) end
OUT:write(("== big raid: %d lines posted, longest %d characters\n"):format(#sent, longest))

-- Buffs in the Raid Check: a raid of four with a priest and a mage. Tanky
-- lacks Fortitude and food, Frosty has no flask, Holy is too far to read;
-- warriors are not asked for Intellect; no druid, so no Mark. Off by default,
-- and not read in combat.
local classes = { player = "PRIEST", raid2 = "WARRIOR", raid3 = "MAGE", raid4 = "PALADIN" }
local who = { player = "Me", raid1 = "Me", raid2 = "Tanky", raid3 = "Frosty", raid4 = "Holy" }
local fort, int, fed, flask = { spellId = 10938, name = "Fortitude" }, { spellId = 10157, name = "Intellect" }, { spellId = 24799, name = "Well Fed", icon = 136000 }, { spellId = 17626, name = "Flask" }
local worn = { player = { fort, int, fed, flask }, raid2 = { flask }, raid3 = { fort, int, fed } }
IsInRaid = function() return true end
GetNumGroupMembers = function() return 4 end
UnitExists = function(u) return who[u] ~= nil end
UnitName = function(u) return who[u] end
UnitIsUnit = function(a, b) return who[a] == who[b] end
UnitClass = function(u) return classes[u], classes[u] end
UnitIsConnected = function() return true end
UnitIsDeadOrGhost = function() return false end
UnitIsVisible = function(u) return u ~= "raid4" end
local combat = false
InCombatLockdown = function() return combat end
CUI.AuraKit.AurasRestricted = function() return false end
C_UnitAuras.GetAuraDataByIndex = function(u, i) return worn[u] and worn[u][i] end
GetRaidRosterInfo = function(i)
    local n = who["raid" .. i]
    return n, 0, 1, 60, "x", "x", "Dustwallow Marsh", true, false, nil, nil, "DAMAGER"
end
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
UnitLevel = function() return 30 end
CludesUIDB.raidCheck = nil
local function Report(label)
    wipe(said)
    RC.Show()
    OUT:write("== " .. label .. ": " .. table.concat(said, " / ") .. "\n")
end
Report("buffs off")
RC.Cfg().buffs = true
Report("buffs on")
wipe(sent)
RC.Post()
OUT:write("== buffs posted: " .. table.concat(sent, " / ") .. "\n")
combat = true
Report("in combat")
CUI.Print = oldPrint
