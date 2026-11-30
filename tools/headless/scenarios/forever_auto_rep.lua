-- Auto Watch Reputation (CludesUIForeverEssentials_AutoRep.lua, Forever): a
-- gain with Stormwind switches the bar to it; a gain with the faction already
-- watched changes nothing; a loss changes nothing; switched off, nothing.
local CUI = rawget(_G, "CludesUI")
local AR = CUI._AutoRep
if not AR then
    OUT:write("== no Auto Watch Reputation on this client\n")
    return
end
FACTION_STANDING_INCREASED = "Reputation with %s increased by %d."
FACTION_STANDING_DECREASED = "Reputation with %s decreased by %d."
local rows = {
    { name = "Alliance", isHeader = true },
    { name = "Stormwind", factionID = 72 },
    { name = "Ironforge", factionID = 47, isWatched = true },
    { name = "Defias Brotherhood", factionID = 15 },
}
local watched = {}
C_Reputation = C_Reputation or {}
C_Reputation.GetNumFactions = function() return #rows end
C_Reputation.GetFactionDataByIndex = function(i) return rows[i] end
C_Reputation.SetWatchedFactionByIndex = function(i)
    for j, r in ipairs(rows) do r.isWatched = (j == i) end
    watched[#watched + 1] = rows[i].name
end
local function Gain(label, msg)
    HARNESS_FIRE_EVENT("CHAT_MSG_COMBAT_FACTION_CHANGE", msg)
    OUT:write(("== %s: %s\n"):format(label, #watched > 0 and ("watching " .. table.concat(watched, ", ")) or "no change"))
    wipe(watched)
end
CludesUIDB.autoRep = nil
AR.Apply()
Gain("gain with Stormwind", "Reputation with Stormwind increased by 75.")
Gain("gain with Stormwind again", "Reputation with Stormwind increased by 25.")
Gain("loss with Defias", "Reputation with Defias Brotherhood decreased by 25.")
AR.Cfg().enabled = false
AR.Apply()
Gain("off, gain with Ironforge", "Reputation with Ironforge increased by 10.")
