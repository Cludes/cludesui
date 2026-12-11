-- Battleground History (CludesUIForeverEssentials_BGHistory.lua, Forever):
-- a Horde player wins a Warsong Gulch (summary once, record 1-0, even when
-- the score updates again), then loses one (1-1); /cbg lists the record; out
-- of a battleground nothing is recorded.
local CUI = rawget(_G, "CludesUI")
local BH = CUI._BGHistory
if not BH then
    OUT:write("== no Battleground History on this client\n")
    return
end
local winner, kind = nil, "pvp"
IsInInstance = function() return kind ~= "none", kind end
GetInstanceInfo = function() return "Warsong Gulch", kind end
UnitFactionGroup = function() return "Horde" end
UnitName = function() return "Me" end
GetBattlefieldWinner = function() return winner end
GetNumBattlefieldScores = function() return 2 end
C_PvP = C_PvP or {}
local board = {
    { name = "Other-Realm", killingBlows = 9, honorableKills = 30, deaths = 1, honorGained = 500 },
    { name = "Me", killingBlows = 5, honorableKills = 23, deaths = 2, honorGained = 412 },
}
C_PvP.GetScoreInfo = function(i) return board[i] end
CludesUIDB.bgHistory = nil
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Game(label, w)
    HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD", false, false)
    HARNESS_ADVANCE(840)
    HARNESS_FIRE_EVENT("UPDATE_BATTLEFIELD_SCORE")
    winner = w
    HARNESS_FIRE_EVENT("UPDATE_BATTLEFIELD_SCORE")
    HARNESS_FIRE_EVENT("UPDATE_BATTLEFIELD_STATUS", 1)
    OUT:write(("== %s: %s\n"):format(label, #said > 0 and table.concat(said, " / ") or "nothing"))
    wipe(said)
    winner = nil
end
BH.Apply()
Game("Horde wins", 0)
Game("Alliance wins", 1)
Game("a draw (time ran out level)", 255)
BH.Show()
OUT:write("== /cbg: " .. table.concat(said, " / ") .. "\n")
wipe(said)
kind = "none"
HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD", false, false)
winner = 0
HARNESS_FIRE_EVENT("UPDATE_BATTLEFIELD_SCORE")
OUT:write("== outside a battleground: " .. (#said > 0 and table.concat(said, " / ") or "nothing") .. "\n")
CUI.Print = oldPrint
-- A game in Arathi Basin too: /cbg adds the whole record across both.
kind = "pvp"
GetInstanceInfo = function() return "Arathi Basin", kind end
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
Game("Arathi Basin win", 0)
BH.Show()
OUT:write("== /cbg, two battlegrounds: " .. table.concat(said, " / ") .. "\n")
wipe(said)
CUI.Print = oldPrint
