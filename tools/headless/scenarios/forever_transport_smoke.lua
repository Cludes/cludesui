-- Boat and Zeppelin Timers (CludesUIForeverEssentials_Transport.lua, Forever),
-- a smoke run: turned on in Menethil Harbor with a party, its board builds,
-- the zone and group events and an addon whisper go through, it ticks for a
-- while and turns off again, all without an error.
local CUI = rawget(_G, "CludesUI")
local TR = CUI._Transport
if not TR then
    OUT:write("== no Transport on this client\n")
    return
end
C_Map.GetBestMapForUnit = function() return 1437 end
local posX, posY = -3700, -600 -- by the Southshore boat's dock
UnitPosition = function() return posX, posY, 0, 0 end
IsInGroup = function() return true end
CludesUIDB.transport = { enabled = true, share = true, zone = true }
TR.Apply()
for _, ev in ipairs({ "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE" }) do
    HARNESS_FIRE_EVENT(ev)
end
HARNESS_FIRE_EVENT("CHAT_MSG_ADDON", "NauticusClassic", "garbage", "PARTY", "Other-Realm")
for _ = 1, 30 do HARNESS_ADVANCE(0.2) end
local board
for _, f in ipairs({ UIParent:GetChildren() }) do
    if f.GetName and f:GetName() == nil and f.IsShown and f:IsShown() then board = board or f end
end
local zone = _G.CludesUIShipTimer
OUT:write(("== zone timer: %s | %s"):format(tostring(zone and zone.names:GetText()), tostring(zone and zone.times:GetText())):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%d+:%d%d", "m:ss") .. "\n")
OUT:write("== transport on, ran 6 seconds\n")
-- Walk 700 yards inland: the Zone Timer hides; back on the Theramore pier: it shows.
posX = -3000
for _ = 1, 10 do HARNESS_ADVANCE(0.2) end
OUT:write("== 700 yards from the docks: zone timer shown=" .. tostring(zone and zone:IsShown()) .. "\n")
posX, posY = -3900, -590
for _ = 1, 10 do HARNESS_ADVANCE(0.2) end
OUT:write("== on the Theramore pier: zone timer shown=" .. tostring(zone and zone:IsShown()) .. "\n")
CludesUIDB.transport.enabled = false
TR.Apply()
OUT:write("== transport off\n")
