-- Say When Low on Mana (CludesUIForeverEssentials_GroupWatch.lua, Forever):
-- off, nothing; on, a healer in a dungeon party dropping below 10% says it
-- once in party chat, not again until back above 30%; a damage dealer and
-- someone out of a group say nothing.
local CUI = rawget(_G, "CludesUI")
local opts = rawget(_G, "CludesUIDB")
if not (CUI and CUI.IS_FOREVER) then
    OUT:write("== no Healer Mana on this client\n")
    return
end
local mp, mpMax, class, grouped = 1000, 1000, "PRIEST", true
UnitPower = function() return mp end
UnitPowerMax = function() return mpMax end
UnitClass = function() return class:sub(1, 1) .. class:sub(2):lower(), class end
UnitGroupRolesAssigned = function() return "NONE" end
IsInGroup = function() return grouped end
IsInRaid = function() return false end
IsInInstance = function() return true, "party" end
C_ChatInfo.InChatMessagingLockdown = function() return false end
local sent = {}
C_ChatInfo.SendChatMessage = function(text, channel) sent[#sent + 1] = channel .. ": " .. text end
local function Mana(value, label)
    mp = value
    HARNESS_FIRE_EVENT("UNIT_POWER_UPDATE", "player", "MANA")
    OUT:write(("== %s: %s\n"):format(label, #sent > 0 and table.concat(sent, " / ") or "(nothing)"))
    wipe(sent)
end
local function Set(val)
    opts.healerMana = opts.healerMana or {}
    opts.healerMana.sayLow = val
    -- the options page applies through Healer Mana's Apply
    CUI._GroupWatch.healer.Apply()
end

OUT:write("== default sayLow " .. tostring(CUI._GroupWatch.healer.Get("sayLow")) .. "\n")
Set(false)
Mana(50, "off, priest at 5%")
Mana(1000, "off, back to full")
Set(true)
Mana(400, "on, priest at 40%")
Mana(90, "priest at 9%")
Mana(50, "priest at 5%")
Mana(250, "back to 25%")
Mana(80, "down to 8% again")
Mana(350, "back to 35%")
Mana(60, "down to 6% after 30%")
class = "MAGE"
Mana(1000, "mage full")
Mana(50, "mage at 5%")
class, grouped = "PRIEST", false
Mana(1000, "solo priest full")
Mana(50, "solo priest at 5%")
grouped = true
Set(nil)
