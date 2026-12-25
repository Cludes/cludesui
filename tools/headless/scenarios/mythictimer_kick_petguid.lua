-- Kick Tracker on a localized client: a warlock's demon is named by the
-- creature ID in the pet's GUID, also when the game hides the GUID's realm
-- part with non-digit text.
local CUI = rawget(_G, "CludesUI")
local ns = CUI._ModuleNS.CludesUIMythicTimer
local KE = ns and ns.KickEngine
if not KE then OUT:write("no kick engine\n") return end
local guids = {
    player = "Player-1-ME",
    party1 = "Player-1-L1",
    party2 = "Player-1-L2",
    partypet1 = "Pet-0-3299-2657-12345-417-0000000001",
    partypet2 = "Pet-0-opaque-2657-12345-417-0000000002",
}
UnitExists = function(u) return guids[u] ~= nil end
UnitIsPlayer = function(u) return u == "player" or u == "party1" or u == "party2" end
UnitGUID = function(u) return guids[u] end
UnitClass = function(u)
    if u == "player" then return "Mage", "MAGE", 8 end
    return "Hexenmeister", "WARLOCK", 9
end
UnitCreatureFamily = function() return "Teufelsjaeger" end
KE.Subscribe("scenario", {})
for _, u in ipairs({ "party1", "party2" }) do
    local m = KE.Member(u)
    OUT:write(u, " ", guids["partypet" .. u:sub(-1)], " demon=", tostring(m and m.pet), "\n")
end
KE.Unsubscribe("scenario")
