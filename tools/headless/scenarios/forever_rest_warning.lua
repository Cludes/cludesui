-- Logout Rest Warning (CludesUIForeverEssentials_RestWarning.lua, Forever):
-- logging out in the open at level 30 warns; at an inn, no; at max level,
-- no; switched off, no.
local CUI = rawget(_G, "CludesUI")
local RW = CUI._RestWarning
if not RW then
    OUT:write("== no Logout Rest Warning on this client\n")
    return
end
local resting, level = false, 30
IsResting = function() return resting end
UnitLevel = function() return level end
GetMaxLevelForPlayerExpansion = function() return 60 end
local shown = {}
if UIErrorsFrame then UIErrorsFrame.AddMessage = function(_, t) shown[#shown + 1] = "screen" end end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Camp(label)
    HARNESS_FIRE_EVENT("PLAYER_CAMPING")
    OUT:write(("== %s: %s%s\n"):format(label, #said > 0 and table.concat(said, " / ") or "nothing", #shown > 0 and " (+ on screen)" or ""))
    wipe(said)
    wipe(shown)
end
CludesUIDB.restWarning = nil
RW.Apply()
Camp("level 30 in the open")
resting = true
Camp("level 30 at an inn")
resting, level = false, 60
Camp("level 60 in the open")
level = 30
RW.Cfg().enabled = false
RW.Apply()
Camp("switched off")
CUI.Print = oldPrint
