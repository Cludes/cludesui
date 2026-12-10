-- Logout Rest Warning (CludesUIForeverEssentials_RestWarning.lua, Forever):
-- logging out in the open at level 30 warns in chat and on screen, the
-- screen line sitting above the logout window; at an inn, no; at max level,
-- no; switched off, no. Cancelling the logout takes the screen line away.
local CUI = rawget(_G, "CludesUI")
local RW = CUI._RestWarning
if not RW then
    OUT:write("== no Logout Rest Warning on this client\n")
    return
end
local resting, level = false, 30
IsResting = function() return resting end
UnitLevel = function() return level end
GetMaxLevelForPlayerExpansion = function() return 60 end
local popup = CreateFrame("Frame", nil, UIParent)
popup:Show()
StaticPopup_FindVisible = function(which) return (which == "CAMP" or which == "QUIT") and popup or nil end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Camp(label, event)
    HARNESS_FIRE_EVENT(event or "PLAYER_CAMPING")
    local b = _G.CludesUIRestWarning
    local where = ""
    if b and b:IsShown() then
        local _, rel, relPoint = b:GetPoint(1)
        where = (rel == popup and relPoint == "TOP") and " (+ above the logout window)" or " (+ on screen, elsewhere)"
        b:Hide()
    end
    OUT:write(("== %s: %s%s\n"):format(label, #said > 0 and table.concat(said, " / ") or "nothing", where))
    wipe(said)
end
CludesUIDB.restWarning = nil
RW.Apply()
Camp("level 30 in the open")
-- Exiting the game warns the same way; with rested XP full (a level and a
-- half), neither says anything.
UnitXPMax = function() return 1000 end
local rested = 0
GetXPExhaustion = function() return rested end
Camp("exit game in the open", "PLAYER_QUITING")
rested = 1500
Camp("logout with rested full")
Camp("exit game with rested full", "PLAYER_QUITING")
rested = 0
resting = true
Camp("level 30 at an inn")
resting, level = false, 60
Camp("level 60 in the open")
level = 30
RW.Cfg().enabled = false
RW.Apply()
Camp("switched off")
RW.Cfg().enabled = true
RW.Apply()
HARNESS_FIRE_EVENT("PLAYER_CAMPING")
popup:Hide()
for _ = 1, 4 do HARNESS_ADVANCE(0.25) end
OUT:write("== logout cancelled: screen line still shown " .. tostring(_G.CludesUIRestWarning:IsShown()) .. "\n")
CUI.Print = oldPrint
