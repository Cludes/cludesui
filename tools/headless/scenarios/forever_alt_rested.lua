-- Alt Rested XP (CludesUIForeverEssentials_AltRested.lua, Forever): this
-- character is saved on logout; two alts logged out a day ago (one at an
-- inn with 10% rested, one outside with none) and one at an inn for weeks
-- show, most rested first: the full one, 25% (full in about 8 days), and
-- 4% outside (with the not-at-an-inn note). The current character is not
-- listed; with no alts it says to log in to them.
local CUI = rawget(_G, "CludesUI")
local AR = CUI._AltRested
if not AR then
    OUT:write("== no Alt Rested XP on this client\n")
    return
end
UnitGUID = function() return "Player-1-ME" end
UnitXPMax = function() return 20000 end
UnitLevel = function() return 24 end
UnitName = function() return "Me" end
GetXPExhaustion = function() return 3000 end
IsResting = function() return true end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
CludesUIDB.altRested = nil
CludesUIDB.altRestedCfg = nil
AR.Apply()
AR.Show()
OUT:write("== no alts yet: " .. table.concat(said, " / ") .. "\n")
wipe(said)
HARNESS_FIRE_EVENT("PLAYER_LOGOUT")
local now = time()
local day = 24 * 3600
CludesUIDB.altRested["Player-1-A"] = { name = "Innkeeper", class = "MAGE", level = 30, max = 30000, rested = 3000, resting = true, at = now - day }
CludesUIDB.altRested["Player-1-B"] = { name = "Wanderer", class = "ROGUE", level = 18, max = 10000, rested = 0, resting = false, at = now - day }
CludesUIDB.altRested["Player-1-C"] = { name = "Sleeper", class = "PRIEST", level = 40, max = 50000, rested = 0, resting = true, at = now - 40 * day }
-- A level 60 saved before the cap check: never listed.
GetMaxPlayerLevel = function() return 60 end
CludesUIDB.altRested["Player-1-D"] = { name = "Capped", class = "WARRIOR", level = 60, max = 209800, rested = 0, resting = true, at = now - day }
AR.Show()
for _, line in ipairs(said) do OUT:write("== " .. line .. "\n") end
local me = CludesUIDB.altRested["Player-1-ME"]
OUT:write(("== saved me: level %s, rested %s, resting %s\n"):format(tostring(me and me.level), tostring(me and me.rested), tostring(me and me.resting)))
-- This character reaches 60: logging out clears its entry.
UnitLevel = function() return 60 end
HARNESS_FIRE_EVENT("PLAYER_LOGOUT")
OUT:write("== at 60, saved me: " .. tostring(CludesUIDB.altRested["Player-1-ME"] ~= nil) .. "\n")
-- /calts forget: a deleted character comes off the list (any case); an
-- unknown name and a missing name say so.
local function Slash(msg)
    wipe(said)
    SlashCmdList.CUIALTRESTED(msg)
    OUT:write(("== /calts %s: %s\n"):format(msg, table.concat(said, " / ")))
end
Slash("forget wanderer")
OUT:write("== wanderer saved: " .. tostring(CludesUIDB.altRested["Player-1-B"] ~= nil) .. "\n")
Slash("forget Nobody")
Slash("forget")
CUI.Print = oldPrint
