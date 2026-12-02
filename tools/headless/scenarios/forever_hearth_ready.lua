-- Hearthstone Ready Note (CludesUIForeverEssentials_HearthReady.lua, Forever):
-- ready at turn-on, nothing; a global cooldown, nothing; a real cooldown
-- says once when it ends, with the bind place; repeated cooldown events
-- schedule one note; off, nothing.
local CUI = rawget(_G, "CludesUI")
local HR = CUI._HearthReady
if not HR then
    OUT:write("== no Hearthstone Ready Note on this client\n")
    return
end
local now = 1000
local cdStart, cdDur = 0, 0
GetTime = function() return now end
C_Container.GetItemCooldown = function() return cdStart, cdDur, 1 end
GetBindLocation = function() return "Goldshire" end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Step(seconds, label)
    for _ = 1, seconds * 10 do
        now = now + 0.1
        HARNESS_TICK(0.1, 1)
    end
    if cdStart > 0 and now >= cdStart + cdDur then cdStart, cdDur = 0, 0 end
    OUT:write(("== %s: %s\n"):format(label, #said > 0 and table.concat(said, " / ") or "(nothing)"))
    wipe(said)
end

OUT:write("== default on " .. tostring(HR.Get("enabled")) .. "\n")
HR.Cfg().enabled = true
HR.Apply()
Step(1, "turned on, Hearthstone ready")
cdStart, cdDur = now, 1.5
HARNESS_FIRE_EVENT("BAG_UPDATE_COOLDOWN")
Step(3, "a global cooldown")
cdStart, cdDur = now, 5
HARNESS_FIRE_EVENT("BAG_UPDATE_COOLDOWN")
HARNESS_FIRE_EVENT("BAG_UPDATE_COOLDOWN")
Step(3, "used, 3 s into a 5 s cooldown")
Step(3, "cooldown over")
Step(3, "later")
HR.Cfg().enabled = false
HR.Apply()
cdStart, cdDur = now, 2.5
HARNESS_FIRE_EVENT("BAG_UPDATE_COOLDOWN")
Step(4, "off, cooldown ran out")
HR.Cfg().enabled = nil
CUI.Print = oldPrint
