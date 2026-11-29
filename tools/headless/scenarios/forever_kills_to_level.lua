-- Kills to Level (CludesUIForeverEssentials_XP.lua, Forever): 6,000 XP to
-- go; two kills of 150 and one of 180 with a rested bonus (the line reads on)
-- average 160: the XP card says ~38 kills to level; a quest's XP line is not
-- a kill; with Kills to Level off the line is gone.
local CUI = rawget(_G, "CludesUI")
local XP = CUI._XP
if not XP then
    OUT:write("== no XP per Hour on this client\n")
    return
end
UnitXP = function() return 4000 end
UnitXPMax = function() return 10000 end
UnitLevel = function() return 20 end
IsResting = function() return false end
GetMaxLevelForPlayerExpansion = function() return 60 end
IsXPUserDisabled = function() return false end
CludesUIDB.xpTicker = { enabled = true }
XP.ticker.Apply()
local function Card(label)
    HARNESS_ADVANCE(1.1)
    local card = rawget(_G, "CludesUIXPTicker")
    local lines = {}
    for _, region in ipairs({ card:GetRegions() }) do
        local t = region.GetText and region:GetText()
        if t and t:find("kills to level") then lines[#lines + 1] = (t:match("~%d+ kills to level[^\n]*") or t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
    end
    OUT:write("== " .. label .. ": " .. (#lines > 0 and table.concat(lines, " / ") or "(no kills line)") .. "\n")
end
Card("before any kill")
HARNESS_FIRE_EVENT("CHAT_MSG_COMBAT_XP_GAIN", "Defias Thug dies, you gain 150 experience.")
HARNESS_FIRE_EVENT("CHAT_MSG_COMBAT_XP_GAIN", "Defias Thug dies, you gain 150 experience.")
HARNESS_FIRE_EVENT("CHAT_MSG_COMBAT_XP_GAIN", "Defias Pillager dies, you gain 180 experience. (+90 exp Rested bonus)")
HARNESS_FIRE_EVENT("CHAT_MSG_COMBAT_XP_GAIN", "Experience gained: 1200.")
Card("three kills")
CludesUIDB.xpTicker.kills = false
Card("Kills to Level off")
