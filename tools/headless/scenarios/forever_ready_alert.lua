-- Full Health and Mana Alert (CludesUIForeverEssentials_ReadyAlert.lua,
-- Forever): off, nothing; on, a drop below 60% arms it and the sound and
-- taskbar flash come once both are full; topping up from 90% does not; a
-- fight in between cancels; a character with no mana needs health only; the
-- chat line only with Also Say It in Chat.
local CUI = rawget(_G, "CludesUI")
local RA = CUI._ReadyAlert
if not RA then
    OUT:write("== no Full Health and Mana Alert on this client\n")
    return
end
local hp, hpMax, mp, mpMax, fighting = 1000, 1000, 800, 800, false
UnitHealth = function() return hp end
UnitHealthMax = function() return hpMax end
UnitPower = function() return mp end
UnitPowerMax = function() return mpMax end
UnitIsDeadOrGhost = function() return false end
InCombatLockdown = function() return fighting end
local sounds, flashes = 0, 0
PlaySound = function() sounds = sounds + 1 end
FlashClientIcon = function() flashes = flashes + 1 end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Set(h, m)
    hp, mp = h, m
    HARNESS_FIRE_EVENT("UNIT_HEALTH", "player")
    HARNESS_FIRE_EVENT("UNIT_POWER_UPDATE", "player", "MANA")
end
local function Report(label)
    OUT:write(("== %s: sounds %d, flashes %d, armed %s%s\n"):format(label, sounds, flashes, tostring(RA.Armed()),
        #said > 0 and (" | " .. table.concat(said, " / ")) or ""))
    wipe(said)
end

OUT:write("== default on " .. tostring(RA.Get("enabled")) .. "\n")
Set(300, 200)
Set(1000, 800)
Report("off, low then full")

RA.Cfg().enabled = true
RA.Apply()
Set(300, 200)
Report("on, health 30% and mana 25%")
Set(700, 600)
Report("halfway back")
Set(1000, 700)
Report("health full, mana not yet")
Set(1000, 800)
Report("both full")
Set(900, 720)
Set(1000, 800)
Report("topped up from 90%")

Set(400, 800)
fighting = true
HARNESS_FIRE_EVENT("PLAYER_REGEN_DISABLED")
Set(1000, 800)
Report("armed, then healed to full in a fight")
fighting = false

mp, mpMax = 0, 0
RA.Cfg().chat = true
Set(200, 0)
Set(1000, 0)
Report("no mana (warrior), chat on")

RA.Cfg().enabled, RA.Cfg().chat = nil, nil
RA.Apply()
CUI.Print = oldPrint
