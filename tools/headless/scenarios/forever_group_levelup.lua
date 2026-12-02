-- Group Level-Up Note (CludesUIForeverEssentials_GroupJoin.lua, Forever):
-- off, nothing; on, a party member going up a level is named with the new
-- level; a level event with no change, the player's own unit and a raid
-- unit say nothing; Group Join Note stays off (no join lines).
local CUI = rawget(_G, "CludesUI")
local GJ = CUI._GroupJoin
if not GJ then
    OUT:write("== no Group Join Note on this client\n")
    return
end
local PEOPLE = {
    { name = "Aldric", level = 24, class = "WARRIOR" },
    { name = "Brenna", level = 22, class = "PRIEST" },
}
local function Who(unit)
    local i = tonumber(unit:match("^party(%d)$") or "")
    return i and PEOPLE[i]
end
UnitGUID = function(unit) local p = Who(unit); return p and ("Player-1-" .. p.name) or nil end
UnitName = function(unit) local p = Who(unit); return p and p.name end
UnitLevel = function(unit) local p = Who(unit); return p and p.level or 0 end
UnitClass = function(unit) local p = Who(unit); if p then return p.class, p.class end end
IsInRaid = function() return false end
IsInGroup = function() return true end
UnitIsGroupLeader = function() return false end
C_ClassColor = { GetClassColor = function() return nil end }
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Level(unit, label)
    HARNESS_FIRE_EVENT("UNIT_LEVEL", unit)
    OUT:write(("== %s: %s\n"):format(label, #said > 0 and table.concat(said, " / ") or "(nothing)"))
    wipe(said)
end

OUT:write(("== defaults: join note %s, level-up note %s\n"):format(tostring(GJ.Get("enabled")), tostring(GJ.Get("levels"))))
PEOPLE[1].level = 25
Level("party1", "off, Aldric to 25")
GJ.Cfg().levels = true
GJ.Apply()
HARNESS_FIRE_EVENT("GROUP_ROSTER_UPDATE")
OUT:write("== roster read: " .. (#said > 0 and table.concat(said, " / ") or "(no join lines)") .. "\n")
wipe(said)
PEOPLE[1].level = 26
Level("party1", "on, Aldric to 26")
Level("party1", "Aldric again, still 26")
PEOPLE[2].level = 23
Level("party2", "Brenna to 23")
Level("player", "the player's own unit")
Level("raid3", "a raid unit")
GJ.Cfg().levels = nil
GJ.Apply()
CUI.Print = oldPrint
