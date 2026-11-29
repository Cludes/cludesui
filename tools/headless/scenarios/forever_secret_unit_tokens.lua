-- Forever: nameplate and unit events whose unit token arrives as a secret
-- value (the game hides the unit). Unit* refuse a secret token, so every
-- handler must drop it: no errors from Glimmer, the Instance Tracker, PvP or
-- the Quest List (rare alerts) when such events fire.
local HIDDEN = {}
local realSecret = issecretvalue
issecretvalue = function(v) return v == HIDDEN or (realSecret and realSecret(v)) or false end
for _, name in ipairs({ "UnitGUID", "UnitExists", "UnitIsUnit", "UnitLevel", "UnitIsPlayer", "UnitClassification", "UnitName", "UnitIsDead" }) do
    local real = _G[name]
    rawset(_G, name, function(unit, ...)
        if unit == HIDDEN then error(name .. ": secret unit token") end
        return real(unit, ...)
    end)
end
local CUI = rawget(_G, "CludesUI")
if not CUI.IS_FOREVER then
    OUT:write("== not Forever\n")
    return
end
CludesUIDB.pvp = CludesUIDB.pvp or {}
for _, event in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UNIT_FLAGS" }) do
    HARNESS_FIRE_EVENT(event, HIDDEN)
end
OUT:write("== secret unit tokens fired on nameplate and unit events\n")
