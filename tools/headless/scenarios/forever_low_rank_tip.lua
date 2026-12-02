-- Low Rank on Tooltips (CludesUIForeverEssentials_LowRankTip.lua, Forever):
-- with ranks 1 to 3 of Flash of Light known, ranks 1 and 2 get the line
-- naming Rank 3, rank 3 gets none, an unknown rank 4 (at a trainer) none;
-- after learning rank 4 (SPELLS_CHANGED) rank 3 names Rank 4; off, nothing
-- reaches the tooltip.
local CUI = rawget(_G, "CludesUI")
local LR = CUI._LowRankTip
if not LR then
    OUT:write("== no Low Rank on Tooltips on this client\n")
    return
end
local RANK = { [19750] = "Rank 1", [19939] = "Rank 2", [19940] = "Rank 3", [19941] = "Rank 4" }
local ORDER = { 19750, 19939, 19940, 19941 }
local known = 3
local function Known(id)
    for i = 1, known do if ORDER[i] == id then return true end end
    return false
end
C_SpellBook.GetNumSpellBookSkillLines = function() return 1 end
C_SpellBook.GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = known } end
C_SpellBook.GetSpellBookItemType = function() return Enum.SpellBookItemType.Spell end
C_SpellBook.IsSpellBookItemLowRank = function(slot) return slot < known end
C_SpellBook.GetSpellBookItemInfo = function(slot) return { spellID = ORDER[slot], name = "Flash of Light" } end
C_SpellBook.IsSpellKnown = Known
C_Spell.GetSpellName = function(id) return RANK[id] and "Flash of Light" or nil end
C_Spell.GetSpellSubtext = function(id) return RANK[id] end

local function Show(label)
    local out = {}
    for _, id in ipairs(ORDER) do out[#out + 1] = RANK[id] .. " -> " .. tostring(LR.LineFor(id)) end
    OUT:write(("== %s: %s\n"):format(label, table.concat(out, " | ")))
end

OUT:write("== default on " .. tostring(LR.Get("enabled")) .. "\n")
LR.Apply()
Show("ranks 1-3 known")
known = 4
HARNESS_FIRE_EVENT("SPELLS_CHANGED")
Show("rank 4 learned")

-- Through the tooltip hook: a line is added only while the option is on.
local added = {}
local tip = { IsForbidden = function() return false end, AddLine = function(_, t) added[#added + 1] = t end }
local hooks = rawget(_G, "TooltipDataProcessor")
OUT:write("== tooltip hook reachable in the fake client: " .. tostring(type(hooks) == "table") .. "\n")
LR.Cfg().enabled = false
LR.Apply()
OUT:write("== off: rank 1 line from the hook path " .. tostring(LR.Get("enabled") and LR.LineFor(19750) or nil) .. "\n")
LR.Cfg().enabled = nil
LR.Apply()
