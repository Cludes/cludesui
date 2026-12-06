-- XP per Hour and Group XP (CludesUIForeverEssentials_XP.lua, Forever): the
-- card before any XP and after a kill and 10 minutes, paused; a level-up
-- with one kill and one quest (singular counts); /cxp with no word; the
-- Group XP sample rows in Unlock Mode.
local CUI = rawget(_G, "CludesUI")
local XP = CUI._XP
if not XP then
    OUT:write("== no XP per Hour on this client\n")
    return
end
local level, xp = 20, 0
UnitXP = function() return xp end
UnitXPMax = function() return 10000 end
UnitLevel = function() return level end
UnitGUID = function() return "Player-1-ME" end
IsResting = function() return false end
GetMaxLevelForPlayerExpansion = function() return 60 end
IsXPUserDisabled = function() return false end
GetXPExhaustion = function() return 0 end
local said = {}
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Plain(t) return ((t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n", " / ")) end

CludesUIDB.xpTicker = { enabled = true }
XP.ticker.Apply()
local card = _G.CludesUIXPTicker
OUT:write("== card, no XP: " .. Plain(card.rate:GetText()) .. "\n")
HARNESS_FIRE_EVENT("CHAT_MSG_COMBAT_XP_GAIN", "Defias Thug dies, you gain 150 experience.")
xp = 150
HARNESS_FIRE_EVENT("PLAYER_XP_UPDATE", "player")
for _ = 1, 10 do HARNESS_ADVANCE(60) end
SlashCmdList.CUIXP("pause")
OUT:write("== card: " .. Plain(card.rate:GetText()) .. " | " .. Plain(card.info:GetText()) .. "\n")
SlashCmdList.CUIXP("start")
for _, b in ipairs({ card.toggle, card.reset }) do
    local tip = {}
    GameTooltip.SetText = function(_, t) tip[#tip + 1] = t end
    b:GetScript("OnEnter")(b)
    OUT:write("== button tip: " .. table.concat(tip) .. "\n")
end

HARNESS_FIRE_EVENT("QUEST_TURNED_IN", 64, 800, 0)
level, xp = 21, 100
HARNESS_FIRE_EVENT("PLAYER_LEVEL_UP", 21)
SlashCmdList.CUIXP("")
OUT:write("== chat: " .. table.concat(said, " | ") .. "\n")

CludesUIDB.groupXP = { enabled = true }
CUI._unlockActive = true
XP.group.Apply()
local rows = {}
for _, row in ipairs({ _G.CludesUIGroupXP:GetChildren() }) do
    if row:IsShown() and row.name then rows[#rows + 1] = row.name:GetText() .. ": " .. Plain(row.text:GetText()) end
end
CUI._unlockActive = nil
OUT:write("== group rows: " .. table.concat(rows, " | ") .. "\n")
