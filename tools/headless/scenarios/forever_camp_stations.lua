-- Camp Station Alert (CludesUIForeverEssentials_CampStations.lua): off by
-- default; on, a friendly player's Sewing Machine says one chat line with a
-- ping even when the same cast arrives under two unit tokens; a non-station
-- spell, an enemy player and your own cast (Include Your Own off) say
-- nothing; your own cast with Include Your Own on is said.
local CUI = rawget(_G, "CludesUI")
local CS = CUI and CUI._CampStations
OUT:write("== module " .. tostring(CS ~= nil) .. "\n")
if not CS then return end

-- Harness gap: the fake client has no SOUNDKIT.MAP_PING (the game does).
if type(SOUNDKIT) ~= "table" then SOUNDKIT = {} end
SOUNDKIT.MAP_PING = SOUNDKIT.MAP_PING or 8808
local lines, pings = {}, 0
local realPrint = CUI.Print
CUI.Print = function(...) lines[#lines + 1] = table.concat({ ... }, " ") end
PlaySound = function(kit) if kit == (SOUNDKIT and SOUNDKIT.MAP_PING) then pings = pings + 1 end end

local units = {
    party1 = { name = "Ann", friend = true, player = true },
    target = { name = "Ann", friend = true, player = true },
    nameplate3 = { name = "Grok", friend = false, player = true },
    player = { name = "Me", friend = true, player = true, me = true },
}
UnitName = function(u) return units[u] and units[u].name end
UnitIsPlayer = function(u) return units[u] and units[u].player or false end
UnitIsFriend = function(_, u) return units[u] and units[u].friend or false end
UnitIsUnit = function(a, b) return a == b or (units[a] and units[a].me and b == "player") or false end

local function Cast(unit, guid, spellID, tag)
    local before, beforePings = #lines, pings
    HARNESS_FIRE_EVENT("UNIT_SPELLCAST_SUCCEEDED", unit, guid, spellID)
    OUT:write(("%s: lines +%d pings +%d%s\n"):format(tag, #lines - before, pings - beforePings,
        #lines > before and (" | " .. lines[#lines]:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) or ""))
end

Cast("party1", "c1", 1263079, "off by default")
CS.Cfg().enabled = true
CS.Apply()
Cast("party1", "c2", 1263079, "sewing machine")
Cast("target", "c2", 1263079, "same cast as target")
Cast("party1", "c3", 1263080, "loom")
CS.Cfg().sound = false
Cast("party1", "c4", 1263041, "anvil, sound off")
CS.Cfg().sound = true
Cast("party1", "c5", 133, "not a station")
Cast("nameplate3", "c6", 1263079, "enemy player")
Cast("player", "c7", 1263079, "own, include off")
CS.Cfg().own = true
Cast("player", "c8", 1263079, "own, include on")
CS.Cfg().enabled = false
CS.Apply()
Cast("party1", "c9", 1263079, "turned off")
CUI.Print = realPrint
