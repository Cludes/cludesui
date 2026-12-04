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
Gain("off by default, gain with Stormwind", "Reputation with Stormwind increased by 75.")
AR.Cfg().enabled = true
AR.Apply()
Gain("gain with Stormwind", "Reputation with Stormwind increased by 75.")
Gain("gain with Stormwind again", "Reputation with Stormwind increased by 25.")
Gain("loss with Defias", "Reputation with Defias Brotherhood decreased by 25.")
AR.Cfg().enabled = false
AR.Apply()
Gain("off, gain with Ironforge", "Reputation with Ironforge increased by 10.")

-- Reputation to Next Standing: Stormwind at Friendly 2,000 of 6,000 to Honored.
FACTION_STANDING_LABEL6 = "Honored"
BreakUpLargeNumbers = function(n) return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")) end
rows[2].reaction, rows[2].currentStanding, rows[2].nextReactionThreshold = 5, 2000, 6000
rows[4].reaction, rows[4].currentStanding, rows[4].nextReactionThreshold = 8, 999, 999
local function Note(label, msg)
    local _, out = AR.Filter(nil, "CHAT_MSG_COMBAT_FACTION_CHANGE", msg)
    OUT:write(("== %s: %s%s"):format(label, out and (out:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) or "(unchanged)", string.char(10)))
end
Note("gain at Friendly", "Reputation with Stormwind increased by 250.")
Note("gain at Exalted", "Reputation with Defias Brotherhood increased by 5.")
Note("a loss", "Reputation with Stormwind decreased by 25.")
AR.Cfg().toNext = false
Note("switched off", "Reputation with Stormwind increased by 250.")

-- A faction under a closed header: found, watched by its ID, and the header
-- closes again afterwards.
local tree = {
    { name = "Alliance", isHeader = true, factionID = 469, kids = { { name = "Stormwind", factionID = 72 } } },
    { name = "Other", isHeader = true, factionID = 169, isCollapsed = true, kids = { { name = "Thorium Brotherhood", factionID = 59, reaction = 4, currentStanding = 100, nextReactionThreshold = 3000 } } },
}
local function Visible()
    local list = {}
    for _, h in ipairs(tree) do
        list[#list + 1] = h
        if not h.isCollapsed then for _, k in ipairs(h.kids) do list[#list + 1] = k end end
    end
    return list
end
C_Reputation.GetNumFactions = function() return #Visible() end
C_Reputation.GetFactionDataByIndex = function(i) return Visible()[i] end
C_Reputation.ExpandFactionHeader = function(i) Visible()[i].isCollapsed = false end
C_Reputation.CollapseFactionHeader = function(i) Visible()[i].isCollapsed = true end
C_Reputation.SetWatchedFactionByID = function(id) watched[#watched + 1] = "id " .. id end
AR.Cfg().enabled, AR.Cfg().toNext = true, true
AR.Apply()
FACTION_STANDING_LABEL5 = "Friendly"
Gain("gain under a closed header", "Reputation with Thorium Brotherhood increased by 20.")
Note("note under a closed header", "Reputation with Thorium Brotherhood increased by 20.")
OUT:write("== header closed again: " .. tostring(tree[2].isCollapsed) .. string.char(10))
