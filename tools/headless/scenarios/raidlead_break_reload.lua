-- A break survives /reload: the bar comes back with the time that is left,
-- and an ended break stays gone.
local CUI = rawget(_G, "CludesUI")
local mod = CUI and CUI._ModuleNS and CUI._ModuleNS.CludesUIRaidLead
if not (mod and mod.ReceiveBreak) then OUT:write("== no raid lead\n") return end
local serverNow = 1000000
GetServerTime = function() return serverNow end
local function Bar()
    local bar = rawget(_G, "CludesUIRaidLeadBreak")
    if not (bar and bar:IsShown()) then return "no bar" end
    local low, high = bar:GetMinMaxValues()
    return ("%d of %d seconds"):format(math.floor(bar:GetValue() + 0.5), high)
end
-- A reload: the file loads again over the same saved settings.
local function Reload()
    local bar = rawget(_G, "CludesUIRaidLeadBreak")
    if bar then bar:Hide() end
    rawset(_G, "CludesUIRaidLeadBreak", nil)
    assert(loadfile("CludesUIRaidLead/BreakTimer.lua"))("CludesUIRaidLead", mod)
    HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD", false, true)
end

mod.ReceiveBreak(300, "Ann")
OUT:write("== break started: " .. Bar() .. "\n")
serverNow = serverNow + 100
Reload()
OUT:write("== reload 100 s in: " .. Bar() .. "\n")
mod.ReceiveBreak(0, "Ann")
Reload()
OUT:write("== reload after it was ended: " .. Bar() .. "\n")
mod.ReceiveBreak(60, "Ann")
serverNow = serverNow + 90
Reload()
OUT:write("== reload after it ran out: " .. Bar() .. "\n")
mod.ReceiveBreak(300, "Ann")
local realGUID = UnitGUID
UnitGUID = function() return "Player-1-000000AB" end
Reload()
OUT:write("== another character logs in: " .. Bar() .. "\n")
UnitGUID = realGUID
Reload()
OUT:write("== back on the first character: " .. Bar() .. "\n")
