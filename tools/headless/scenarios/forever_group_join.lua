-- Group Join Note (CludesUIForeverEssentials_GroupJoin.lua, Forever): off,
-- nothing; joining someone else's group names no one; while leading, each
-- new member is named with level and class a moment later; someone leaving
-- names no one; a raid names no one; inviting while solo names the first
-- joiner too.
local CUI = rawget(_G, "CludesUI")
local GJ = CUI._GroupJoin
if not GJ then
    OUT:write("== no Group Join Note on this client\n")
    return
end
local PEOPLE = {
    A = { name = "Aldric", level = 24, class = "WARRIOR", className = "Warrior" },
    B = { name = "Brenna", level = 22, class = "PRIEST", className = "Priest" },
    C = { name = "Corvin", level = 25, class = "MAGE", className = "Mage" },
    D = { name = "Dunstan", level = 23, class = "ROGUE", className = "Rogue" },
}
local party, leader, raid = {}, false, false
local function Who(unit)
    local i = tonumber(unit:match("^party(%d)$") or "")
    return i and PEOPLE[party[i] or ""]
end
UnitGUID = function(unit)
    local p = Who(unit)
    return p and ("Player-1-" .. p.name) or nil
end
UnitName = function(unit) local p = Who(unit); return p and p.name end
UnitLevel = function(unit) local p = Who(unit); return p and p.level or 0 end
UnitClass = function(unit) local p = Who(unit); if p then return p.className, p.class end end
IsInRaid = function() return raid end
IsInGroup = function() return #party > 0 end
UnitIsGroupLeader = function() return leader end
C_ClassColor = { GetClassColor = function() return nil end }
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Roster(list, label)
    party = list
    HARNESS_FIRE_EVENT("GROUP_ROSTER_UPDATE")
    HARNESS_TICK(0.1, 15)
    OUT:write(("== %s: %s\n"):format(label, #said > 0 and table.concat(said, " / ") or "(nothing)"))
    wipe(said)
end

OUT:write("== default on " .. tostring(GJ.Get("enabled")) .. "\n")
Roster({ "A" }, "off, Aldric joins")
Roster({}, "off, group gone")
GJ.Cfg().enabled = true
GJ.Apply()
Roster({ "A", "B" }, "joined Aldric's group (Brenna there)")
Roster({ "A", "B", "C" }, "Corvin joins")
Roster({ "A", "C" }, "Brenna leaves")
Roster({}, "group gone")
leader = true
Roster({ "D" }, "solo, invited Dunstan, he joins")
raid = true
Roster({ "D", "B" }, "in a raid, Brenna joins")
raid, leader = false, false
GJ.Cfg().enabled = nil
GJ.Apply()
CUI.Print = oldPrint
