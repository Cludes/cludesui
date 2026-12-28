-- PvP target alert: an enemy player (your target, stood in for) targets you.
-- Off: no warning. On: one warning, none while they keep you targeted, a
-- second after they stopped for more than 10 seconds; a secret answer never
-- warns; an own-faction player never does.
local CUI = rawget(_G, "CludesUI")
if not (CUI and CUI.IS_FOREVER) then
    OUT:write("== not Forever\n")
    return
end
local enemy, targetsMe, secret = true, false, false
local SECRET = {}
issecretvalue = function(v) return v == SECRET end
UnitExists = function(u) return u == "target" or u == "player" end
UnitIsPlayer = function(u) return u == "target" end
UnitName = function(u) if u == "target" then return "Grimbash", nil end return "Me", nil end
UnitIsEnemy = function(_, u) return u == "target" and enemy end
UnitIsUnit = function(a, b)
    if a == "targettarget" and b == "player" then
        if secret then return SECRET end
        return targetsMe
    end
    return a == b
end
IsInInstance = function() return false, "none" end

local warnings = {}
PlaySound = function()
    local frame = _G.CludesUIPvPAlert
    local t = frame and frame.text:GetText() or "?"
    warnings[#warnings + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
local api = CUI._PvP
local function Run(tag, seconds)
    wipe(warnings)
    HARNESS_ADVANCE(seconds)
    OUT:write(("== %s: %d warning(s) %s\n"):format(tag, #warnings, table.concat(warnings, " | ")))
end

api.Cfg().enabled = true
api.Apply()
HARNESS_ADVANCE(1.5)
targetsMe = true
Run("option off, targeted", 3)
targetsMe = false
Run("option off, stopped", 15)

api.Cfg().targetWarn = true
targetsMe = true
Run("on, targeted", 1.5)
Run("on, still targeted", 4)
targetsMe = false
Run("on, stopped 5s", 5)
targetsMe = true
Run("on, again within 10s", 2)
targetsMe = false
Run("on, stopped 15s", 15)
targetsMe = true
Run("on, again after 15s", 2)
targetsMe = false
Run("on, stopped", 15)
secret = true
targetsMe = true
Run("secret answer", 3)
secret = false
targetsMe = false
Run("stopped", 15)
enemy = false
targetsMe = true
Run("own faction targets you", 3)
api.Cfg().targetWarn = nil
api.Cfg().enabled = nil
api.Apply()
