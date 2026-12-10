-- Reset Dungeons (CludesUIForeverEssentials_InstanceReset.lua, Forever):
-- inside a dungeon it says to leave first; in a group but not leader it
-- says only the leader can; as leader outside it resets and, with Instance
-- Tracker on, says the count this hour; solo outside it resets.
local CUI = rawget(_G, "CludesUI")
local IR = CUI._InstanceReset
if not IR then
    OUT:write("== no Reset Dungeons on this client\n")
    return
end
local inside, grouped, leader, resets = false, false, false, 0
IsInInstance = function() return inside, inside and "party" or "none" end
IsInGroup = function() return grouped end
UnitIsGroupLeader = function() return leader end
ResetInstances = function() resets = resets + 1 end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Try(label)
    SlashCmdList.CUIRESET("")
    OUT:write(("== %s: resets %d | %s\n"):format(label, resets, #said > 0 and table.concat(said, " / ") or "nothing"))
    resets = 0
    wipe(said)
end
inside = true
Try("inside a dungeon")
inside, grouped = false, true
Try("in a group, not leader")
leader = true
CludesUIDB.instanceTracker = { enabled = true }
Try("leader outside, Instance Tracker on")
-- At the hourly cap (10 entered, the oldest 47 minutes ago): it also says
-- when the next dungeon can be entered (13 min).
local now = time()
local entries = {}
for i = 1, 10 do
    entries[i] = { t = now - 47 * 60 + (i - 1) * 60, map = 36 }
end
CludesUIDB.instanceTracker = { enabled = true, entries = entries }
Try("leader outside, at the cap")
grouped, leader = false, false
CludesUIDB.instanceTracker = nil
Try("solo outside")
CUI.Print = oldPrint
