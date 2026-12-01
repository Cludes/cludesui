-- Past Runs When You Enter (Instance Tracker, Forever): with three Deadmines
-- runs on record (31m and 45m with bosses, a 2m walk-out without), entering
-- the Deadmines says the best and the average of the two real runs; one real
-- run reads as "your last run"; a dungeon never run says nothing.
local CUI = rawget(_G, "CludesUI")
local IT = CUI._InstanceTracker
if not (IT and IT.PastRuns) then
    OUT:write("== no Past Runs on this client\n")
    return
end
UnitGUID = function() return "Player-1-ME" end
CludesUIDB.instanceTracker = { enabled = true, runs = { ["Player-1-ME"] = {
    { name = "The Deadmines", seconds = 31 * 60, bosses = 6 },
    { name = "The Deadmines", seconds = 120, bosses = 0 },
    { name = "The Deadmines", seconds = 45 * 60, bosses = 4 },
    { name = "Wailing Caverns", seconds = 40 * 60, bosses = 5 },
} } }
OUT:write("== Deadmines: " .. tostring(IT.PastRuns("The Deadmines")) .. "\n")
OUT:write("== Wailing Caverns: " .. tostring(IT.PastRuns("Wailing Caverns")) .. "\n")
OUT:write("== Shadowfang Keep: " .. tostring(IT.PastRuns("Shadowfang Keep")) .. "\n")
-- Entering prints it in chat.
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local inside = false
IsInInstance = function() return inside, inside and "party" or "none" end
GetInstanceInfo = function() return "The Deadmines", "party", 1, "Normal", 5, 0, false, 36 end
IT.Apply()
inside = true
HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD", false, false)
for _ = 1, 5 do HARNESS_ADVANCE(0.1) end
OUT:write("== entering: " .. (#said > 0 and table.concat(said, " / ") or "nothing") .. "\n")
CUI.Print = oldPrint
