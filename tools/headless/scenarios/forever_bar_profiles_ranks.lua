-- Action Bar Profiles (CludesUIForeverEssentials_ActionBarProfiles.lua,
-- Forever): a profile saved on a higher-level character holds ranks this one
-- has not learned. Loading puts the highest known rank of each spell on the
-- slot; a spell with no known rank is skipped; a slot already holding the
-- right spell is left alone.
local CUI = rawget(_G, "CludesUI")
local AP = CUI._ActionBarProfiles
local mod = CUI._ModuleNS and CUI._ModuleNS.CludesUIForeverEssentials
if not (AP and mod) then
    OUT:write("== no Action Bar Profiles on this client\n")
    return
end
local NAMES = { [10181] = "Frostbolt", [8407] = "Frostbolt", [10199] = "Fire Blast", [12051] = "Evocation", [10187] = "Blizzard" }
local KNOWN = { [8407] = true, [10187] = true }
mod.PlayerTopRanks = function() return { Frostbolt = 8407, Blizzard = 10187 } end
C_Spell.GetSpellName = function(id) return NAMES[id] end
C_SpellBook.IsSpellKnown = function(id) return KNOWN[id] == true end
local bar, cursor = { [3] = { "spell", 10187 } }, nil
GetActionInfo = function(slot) local a = bar[slot]; if a then return a[1], a[2] end end
C_Spell.PickupSpell = function(id) cursor = { "spell", id } end
GetCursorInfo = function() return cursor and cursor[1] end
ClearCursor = function() cursor = nil end
PlaceAction = function(slot) bar[slot] = cursor; cursor = nil end
PickupAction = function(slot) cursor = bar[slot]; bar[slot] = nil end
InCombatLockdown = function() return false end
local said = {}
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local _, class = UnitClass("player")
local cfg = AP.Cfg()
cfg.profiles = { [class] = { Raid = { actions = {
    [1] = { kind = "spell", id = 10181 }, -- Frostbolt rank this character lacks
    [2] = { kind = "spell", id = 12051 }, -- Evocation, not learned at all
    [3] = { kind = "spell", id = 10187 }, -- already on the bar
} } } }
AP.Load("Raid")
local function Slot(i) local a = bar[i]; return a and (NAMES[a[2]] .. " " .. a[2]) or "empty" end
OUT:write(("== slot 1 %s | slot 2 %s | slot 3 %s\n"):format(Slot(1), Slot(2), Slot(3)))
OUT:write("== chat: " .. table.concat(said, " / ") .. "\n")
