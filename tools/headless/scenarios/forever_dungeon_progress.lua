-- Dungeon Progress Note (CludesUIForeverEssentials_DungeonProgress.lua,
-- Forever), on the real Dungeon Journal data: off, nothing; on, Deadmines
-- kills count up (Sneed and his Shredder are one fight); a wipe adds
-- nothing; a new instance starts again; a Dire Maul kill counts its wing.
local CUI = rawget(_G, "CludesUI")
local DP = CUI._DungeonProgress
if not DP then
    OUT:write("== no Dungeon Progress Note on this client\n")
    return
end
local instanceID = 36
IsInInstance = function() return true, "party" end
GetInstanceInfo = function() return "x", "party", 1, "Normal", 5, 0, false, instanceID end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Kill(id, success, label)
    HARNESS_FIRE_EVENT("ENCOUNTER_END", id, "boss", 1, 5, success)
    local mine = {}
    for _, line in ipairs(said) do
        if line:find("^Dungeon Progress:") then mine[#mine + 1] = line end
    end
    OUT:write(("== %s: %s\n"):format(label, #mine > 0 and table.concat(mine, " / ") or "(nothing)"))
    wipe(said)
end

OUT:write("== default on " .. tostring(DP.Get("enabled")) .. "\n")
Kill(2741, 1, "off, Rhahk'Zor")
DP.Cfg().enabled = true
DP.Apply()
HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD")
Kill(2741, 1, "on, Rhahk'Zor")
Kill(2742, 0, "wipe on Sneed")
Kill(2742, 1, "Sneed and his Shredder")
instanceID = 429
HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD")
Kill(2792, 1, "new instance, Dire Maul: Pusillin")
instanceID = 36
HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD")
Kill(2741, 1, "a fresh Deadmines: Rhahk'Zor")
DP.Cfg().enabled = nil
DP.Apply()
CUI.Print = oldPrint
