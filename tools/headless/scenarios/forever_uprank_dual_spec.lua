-- Spell uprank with dual spec (CludesUIForeverEssentials_Uprank.lua,
-- Forever): each spec has its own action bars. Flash of Light rank 2 is
-- known; spec 1's bars are upranked; swapping to spec 2 upranks spec 2's
-- bars too (before: they kept rank 1); learning rank 3 in spec 1 then
-- swapping to spec 2 upranks spec 2's bars to rank 3.
local CUI = rawget(_G, "CludesUI")
local UP = CUI._SpellUprank
if not UP then
    OUT:write("== no spell uprank on this client\n")
    return
end
local RANK = { [19750] = "Rank 1", [19939] = "Rank 2", [19940] = "Rank 3" }
local top = 19939
local spec = 1
local bars = { [1] = { [1] = 19750 }, [2] = { [1] = 19750, [7] = 19750 } }
local cursor
local PLAYER = Enum.SpellBookSpellBank.Player
C_SpellBook.GetNumSpellBookSkillLines = function() return 1 end
C_SpellBook.GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = 1 } end
C_SpellBook.GetSpellBookItemType = function() return Enum.SpellBookItemType.Spell end
C_SpellBook.IsSpellBookItemPassive = function() return false end
C_SpellBook.IsSpellBookItemLowRank = function() return false end
C_SpellBook.GetSpellBookItemInfo = function() return { spellID = top, name = "Flash of Light" } end
C_SpellBook.FindSpellBookSlotForSpell = function() return 1, PLAYER end
C_SpellBook.IsSpellKnown = function(id) return RANK[id] ~= nil and id <= top end
C_SpellBook.HasPetSpells = function() return 0 end
C_Spell.GetSpellName = function(id) return RANK[id] and "Flash of Light" or nil end
C_Spell.GetSpellSubtext = function(id) return RANK[id] end
C_Spell.GetSpellLink = function() return "Flash of Light" end
C_Spell.PickupSpell = function(id) cursor = id end
PlaceAction = function(slot) bars[spec][slot] = cursor end
ClearCursor = function() cursor = nil end
GetCursorInfo = function() return nil end
GetActionInfo = function(slot)
    local id = bars[spec][slot]
    if id then return "spell", id end
end
InCombatLockdown = function() return false end
C_SpecializationInfo.GetSpecialization = function() return spec end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Bars(label)
    local function Row(n)
        local out = {}
        for slot = 1, 8 do
            if bars[n][slot] then out[#out + 1] = slot .. "=" .. RANK[bars[n][slot]] end
        end
        return table.concat(out, " ")
    end
    OUT:write(("== %s: spec 1 [%s] spec 2 [%s]%s\n"):format(label, Row(1), Row(2), #said > 0 and (" | " .. table.concat(said, " / ")) or ""))
    wipe(said)
end
local function Frames(n)
    HARNESS_TICK(0.1, n)
end

CludesUIDB.spellUprank = { enabled = true }
UP.Apply()
Frames(3)
Bars("on in spec 1")
spec = 2
HARNESS_FIRE_EVENT("PLAYER_SPECIALIZATION_CHANGED", "player")
Frames(35)
Bars("swapped to spec 2")
spec = 1
HARNESS_FIRE_EVENT("PLAYER_SPECIALIZATION_CHANGED", "player")
Frames(35)
top = 19940
HARNESS_FIRE_EVENT("LEARNED_SPELL_IN_SKILL_LINE", 19940)
Frames(3)
Bars("rank 3 learned in spec 1")
spec = 2
HARNESS_FIRE_EVENT("PLAYER_SPECIALIZATION_CHANGED", "player")
Frames(35)
Bars("swapped to spec 2")
-- The user's case (2 Dec): spec 2's remembered ranks are already current,
-- but rank 1 sits on its bars (placed while away, or its bars loaded after
-- the check). Before: the swap changed nothing. Now every lower rank goes up.
spec = 1
HARNESS_FIRE_EVENT("PLAYER_SPECIALIZATION_CHANGED", "player")
Frames(35)
bars[2][3] = 19750
bars[2][5] = 19939
Bars("rank 1 and 2 put on spec 2's bars while in spec 1")
spec = 2
HARNESS_FIRE_EVENT("PLAYER_SPECIALIZATION_CHANGED", "player")
Frames(35)
Bars("swapped to spec 2 again")
CUI.Print = oldPrint
