-- Rested XP Full Note (CludesUIForeverEssentials_RestedFull.lua, Forever):
-- off, nothing; full already when turned on, nothing; filling up says once;
-- more updates while full say nothing; spending below the cap and filling
-- again says once more; a login while full says nothing.
local CUI = rawget(_G, "CludesUI")
local RF = CUI._RestedFull
if not RF then
    OUT:write("== no Rested XP Full Note on this client\n")
    return
end
local most, rested = 10000, 15000
UnitXPMax = function() return most end
GetXPExhaustion = function() return rested end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Rest(value, label, event)
    rested = value
    HARNESS_FIRE_EVENT(event or "UPDATE_EXHAUSTION")
    OUT:write(("== %s: %s\n"):format(label, #said > 0 and table.concat(said, " / ") or "(nothing)"))
    wipe(said)
end

OUT:write("== default on " .. tostring(RF.Get("enabled")) .. "\n")
Rest(15000, "off, full")
RF.Cfg().enabled = true
RF.Apply()
Rest(15000, "turned on while full")
Rest(9000, "spent down to 60%")
Rest(14000, "resting, 93%")
Rest(14960, "resting, 99.7% (counts as full)")
Rest(15000, "still full")
Rest(12000, "spent some")
Rest(15000, "full again")
Rest(15000, "login while full", "PLAYER_ENTERING_WORLD")
RF.Cfg().enabled = nil
RF.Apply()
CUI.Print = oldPrint
