-- Profession Cooldowns (CludesUIForeverEssentials_ProfessionCooldowns.lua,
-- Forever): casting a transmute with a 23 hour cooldown is remembered; the
-- Hearthstone (1 hour) is not; an alt's Mooncloth from four days ago shows
-- ready; /ccd lists ready ones first; logging in names the ready ones.
local CUI = rawget(_G, "CludesUI")
local PC = CUI._ProfessionCooldowns
if not PC then
    OUT:write("== no Profession Cooldowns on this client\n")
    return
end
local NAMES = { [17187] = "Transmute: Arcanite", [8690] = "Hearthstone", [18560] = "Mooncloth" }
local CDS = { [17187] = 23 * 3600, [8690] = 3600 }
UnitGUID = function() return "Player-1-ME" end
UnitName = function() return "Me" end
C_Spell.GetSpellName = function(id) return NAMES[id] end
C_Spell.GetSpellCooldown = function(id)
    if CDS[id] then return { startTime = GetTime(), duration = CDS[id] } end
    return { startTime = 0, duration = 0 }
end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
CludesUIDB.professionCooldowns = nil
PC.Apply()
HARNESS_FIRE_EVENT("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 17187)
HARNESS_FIRE_EVENT("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-2", 8690)
for _ = 1, 6 do HARNESS_ADVANCE(0.25) end
CludesUIDB.professionCooldowns["Player-1-ALT"] = { name = "Tailor", class = "PRIEST", spells = { [18560] = { name = "Mooncloth", readyAt = time() - 3600 } } }
PC.Show()
for _, line in ipairs(said) do OUT:write("== " .. line .. "\n") end
wipe(said)
PC.Remind()
OUT:write("== login: " .. table.concat(said, " / ") .. "\n")
-- While playing: the transmute is seen running, then comes ready once.
wipe(said)
PC.CheckReady()
OUT:write("== check while running: " .. (#said > 0 and table.concat(said, " / ") or "nothing") .. "\n")
CludesUIDB.professionCooldowns["Player-1-ME"].spells[17187].readyAt = time() - 1
PC.CheckReady()
OUT:write("== it comes ready: " .. (#said > 0 and table.concat(said, " / ") or "nothing") .. "\n")
wipe(said)
PC.CheckReady()
OUT:write("== next check: " .. (#said > 0 and table.concat(said, " / ") or "nothing") .. "\n")
CUI.Print = oldPrint
