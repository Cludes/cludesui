-- Instance Tracker run timer (CludesUIForeverEssentials_InstanceTracker.lua,
-- Forever): entering the Deadmines (two Journal bosses here) waits for the
-- pull; combat in the first seconds after zoning in does not start it; two
-- seconds of combat later does; a wipe and two kills count, the second kill
-- clears the run and stops the clock; leaving saves a cleared run with its
-- wipes, party and kills; the next run shows that best clear and a faster
-- clear says so.
local CUI = rawget(_G, "CludesUI")
local IT = CUI and CUI._InstanceTracker
if not IT then
    OUT:write("== no Instance Tracker on this client\n")
    return
end
local inside, fighting, money = true, false, 10000
IsInInstance = function() return inside, inside and "party" or "none" end
GetInstanceInfo = function() return "The Deadmines", "party", 1, "Normal", 5, 0, false, 36 end
UnitGUID = function(u) return u == "player" and "Player-1-ME" or nil end
UnitIsDeadOrGhost = function() return false end
IsInRaid = function() return false end
GetNumSubgroupMembers = function() return 1 end
UnitExists = function(u) return u == "player" or u == "party1" end
UnitName = function(u) return u == "party1" and "Tanky" or "Me" end
UnitIsUnit = function(a, b) return a == b end
UnitIsVisible = function() return true end
UnitAffectingCombat = function(u) return u == "player" and fighting end
GetMoney = function() return money end
GetCoinTextureString = function(c) return c .. "c" end
UnitXP = function() return 0 end
UnitXPMax = function() return 1000 end
CUI._DungeonQuests = CUI._DungeonQuests or {}
CUI._DungeonQuests.Current = function()
    return inside and { wings = { { bosses = { {}, {} } } } } or nil, false
end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Hud(label)
    local hud = _G.CludesUIInstanceTracker
    local text = hud and select(1, hud:GetRegions())
    local shown = text and text.GetText and text:GetText() or "?"
    shown = shown:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n", " / ")
    OUT:write(("== %s: %s%s\n"):format(label, shown, #said > 0 and (" | chat: " .. table.concat(said, " / ")) or ""))
    wipe(said)
end
local function Wait(seconds)
    for _ = 1, seconds do HARNESS_ADVANCE(1) end
end

CludesUIDB.instanceTracker = { enabled = true, pastRuns = false, summary = false }
IT.Apply()
HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD", false, false)
Hud("zoned in")
fighting = true
Wait(3)
Hud("combat right after zoning in")
fighting = false
Wait(5)
fighting = true
Wait(3)
Hud("pulled")
Wait(60)
HARNESS_FIRE_EVENT("ENCOUNTER_START", 1, "Rhahk'zor", 1, 5)
Wait(10)
HARNESS_FIRE_EVENT("ENCOUNTER_END", 1, "Rhahk'zor", 1, 5, 0)
Hud("a wipe")
money = 15000
Wait(30)
HARNESS_FIRE_EVENT("ENCOUNTER_END", 1, "Rhahk'zor", 1, 5, 1)
Hud("first boss")
Wait(120)
HARNESS_FIRE_EVENT("ENCOUNTER_END", 2, "Edwin VanCleef", 1, 5, 1)
Hud("last boss")
Wait(300)
Hud("five minutes later, still inside")
fighting = false
inside = false
HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD", false, false)
local run = IT.Runs()[1]
OUT:write(("== saved: %s, %ds, cleared %s, wipes %s, kills %d, party %s\n"):format(tostring(run and run.name),
    run and run.seconds or -1, tostring(run and run.cleared), tostring(run and run.wipes),
    run and run.kills and #run.kills or -1, run and run.party and table.concat(run.party, ",") or "-"))
-- The next run: the best clear shows, and a faster clear says so.
inside = true
HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD", false, false)
Wait(6)
fighting = true
Wait(3)
Hud("second run pulled")
HARNESS_FIRE_EVENT("ENCOUNTER_END", 1, "Rhahk'zor", 1, 5, 1)
Wait(60)
HARNESS_FIRE_EVENT("ENCOUNTER_END", 2, "Edwin VanCleef", 1, 5, 1)
Hud("second run cleared faster")
-- Taken from one instance straight into another: the first run is saved.
GetInstanceInfo = function() return "Wailing Caverns", "party", 1, "Normal", 5, 0, false, 43 end
HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD", false, false)
local left = IT.Runs()[1]
OUT:write(("== straight into another: saved %s, runs %d, pulled %s\n"):format(tostring(left and left.name), #IT.Runs(), tostring(left and left.pulled)))
CludesUIDB.instanceTracker.enabled = false
IT.Apply()
CUI.Print = oldPrint
