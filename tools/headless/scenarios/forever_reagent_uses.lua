-- Reagent Uses on Tooltips (CludesUIForeverEssentials_ReagentUses.lua,
-- Forever): opening First Aid and Tailoring remembers the learned recipes
-- that use each item; an item's line names one, a few, or the first three
-- and how many more; unlearned recipes and a linked window are left out; an
-- item no recipe uses gets nothing.
local CUI = rawget(_G, "CludesUI")
local RU = CUI._ReagentUses
if not RU then
    OUT:write("== no Reagent Uses on this client\n")
    return
end
local LINEN, SILK, WOOL, THREAD = 2589, 4306, 2592, 2320
local PROFS = {
    ["First Aid"] = {
        { id = 1, name = "Linen Bandage", learned = true, uses = { LINEN } },
        { id = 2, name = "Heavy Linen Bandage", learned = true, uses = { LINEN } },
        { id = 3, name = "Silk Bandage", learned = false, uses = { SILK } },
        { id = 4, name = "Wool Bandage", learned = true, uses = { WOOL } },
    },
    Tailoring = {
        { id = 11, name = "Bolt of Linen Cloth", learned = true, uses = { LINEN } },
        { id = 12, name = "Linen Belt", learned = true, uses = { LINEN, THREAD } },
        { id = 13, name = "Brown Linen Shirt", learned = true, uses = { LINEN, THREAD } },
    },
}
local open, linked = "First Aid", false
local byID = {}
for _, list in pairs(PROFS) do for _, r in ipairs(list) do byID[r.id] = r end end
UnitGUID = function() return "Player-1-0000ABCD" end
C_TradeSkillUI.IsTradeSkillLinked = function() return linked end
C_TradeSkillUI.IsTradeSkillGuild = function() return false end
C_TradeSkillUI.GetBaseProfessionInfo = function() return { professionName = open } end
C_TradeSkillUI.GetAllRecipeIDs = function()
    local ids = {}
    for _, r in ipairs(PROFS[open]) do ids[#ids + 1] = r.id end
    return ids
end
C_TradeSkillUI.GetRecipeInfo = function(id) local r = byID[id]; return r and { name = r.name, learned = r.learned } end
C_TradeSkillUI.GetRecipeSchematic = function(id)
    local slots = {}
    for _, item in ipairs(byID[id].uses) do slots[#slots + 1] = { reagents = { { itemID = item } }, required = true } end
    return { reagentSlotSchematics = slots }
end
local function Show(label)
    OUT:write(("== %s: linen [%s] | silk [%s] | wool [%s] | thread [%s]\n"):format(label,
        tostring(RU.LineFor(LINEN)), tostring(RU.LineFor(SILK)), tostring(RU.LineFor(WOOL)), tostring(RU.LineFor(THREAD))))
end

OUT:write("== default on " .. tostring(RU.Get("enabled")) .. "\n")
Show("nothing read yet")
HARNESS_FIRE_EVENT("TRADE_SKILL_SHOW")
HARNESS_TICK(0.1, 8)
Show("First Aid opened")
open = "Tailoring"
HARNESS_FIRE_EVENT("TRADE_SKILL_LIST_UPDATE")
HARNESS_TICK(0.1, 8)
Show("Tailoring opened too")
open, linked = "First Aid", true
PROFS["First Aid"][1].learned = false
HARNESS_FIRE_EVENT("TRADE_SKILL_SHOW")
HARNESS_TICK(0.1, 8)
Show("someone's linked First Aid (ignored)")
CludesUIDB.reagentUses = nil
