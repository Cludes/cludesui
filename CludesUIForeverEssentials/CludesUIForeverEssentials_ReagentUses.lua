if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_ReagentUses.lua  (WoW Forever only)
--  Reagent Uses on Tooltips: an item's tooltip names the recipes you know
--  that use it ("Used in your recipes: Linen Bandage, Heavy Linen Bandage and
--  2 more."), so you know what to keep. Your recipes are read each time one
--  of your profession windows opens (not someone else's linked one), and
--  kept per character and profession, outside the settings:
--    CludesUIDB.reagentUses[guid][profession][itemID] = { recipe names }
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("reagentUses", { enabled = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local SHOWN = 3 -- recipe names on the line before "and N more"

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local function Mine(create)
    local guid = Plain(UnitGUID("player"))
    if not guid then return nil end
    local all = CludesUIDB.reagentUses
    if type(all) ~= "table" then
        if not create then return nil end
        all = {}
        CludesUIDB.reagentUses = all
    end
    if not all[guid] and create then all[guid] = {} end
    return all[guid]
end

-- Reads the open profession's learned recipes and what each one uses.
local function Read()
    if not (C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs) then return end
    if (C_TradeSkillUI.IsTradeSkillLinked and C_TradeSkillUI.IsTradeSkillLinked())
        or (C_TradeSkillUI.IsTradeSkillGuild and C_TradeSkillUI.IsTradeSkillGuild()) then
        return
    end
    local base = C_TradeSkillUI.GetBaseProfessionInfo and C_TradeSkillUI.GetBaseProfessionInfo()
    local profession = base and base.professionName
    if type(profession) ~= "string" or profession == "" then return end
    local uses = {}
    for _, recipeID in ipairs(C_TradeSkillUI.GetAllRecipeIDs() or {}) do
        local info = C_TradeSkillUI.GetRecipeInfo(recipeID)
        if info and info.learned and info.name then
            local ok, schematic = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
            for _, slot in ipairs(ok and schematic and schematic.reagentSlotSchematics or {}) do
                local reagent = slot.reagents and slot.reagents[1]
                local itemID = reagent and reagent.itemID
                if itemID and slot.required ~= false then
                    uses[itemID] = uses[itemID] or {}
                    table.insert(uses[itemID], info.name)
                end
            end
        end
    end
    if next(uses) == nil then return end
    local mine = Mine(true)
    if mine then mine[profession] = uses end
end

-- Every recipe of yours that uses the item, sorted, each once.
local function RecipesFor(itemID)
    local mine = Mine(false)
    if not mine then return {} end
    local names, seen = {}, {}
    for _, uses in pairs(mine) do
        for _, name in ipairs(uses[itemID] or {}) do
            if not seen[name] then
                seen[name] = true
                names[#names + 1] = name
            end
        end
    end
    table.sort(names)
    return names
end

local function LineFor(itemID)
    local names = RecipesFor(itemID)
    if #names == 0 then return nil end
    if #names <= SHOWN then
        if #names == 1 then return CUI.Lf("Used in your recipe: %s.", names[1]) end
        local last = table.remove(names)
        return CUI.Lf("Used in your recipes: %1$s and %2$s.", table.concat(names, ", "), last)
    end
    local first = { unpack(names, 1, SHOWN) }
    return CUI.Lf("Used in your recipes: %1$s and %2$d more.", table.concat(first, ", "), #names - SHOWN)
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, payload)
        if not Enabled() or (tooltip.IsForbidden and tooltip:IsForbidden()) then return end
        if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
        local itemID = type(payload) == "table" and Plain(payload.id)
        if type(itemID) ~= "number" then return end
        local line = LineFor(itemID)
        if line then tooltip:AddLine(line, 0.55, 0.85, 0.55, true) end
    end)
end

-- The list fills in over a moment after the window opens: read once it settles.
local pending = false
local events = CreateFrame("Frame")
events:SetScript("OnEvent", function()
    if pending then return end
    pending = true
    C_Timer.After(0.5, function()
        pending = false
        if Enabled() then Read() end
    end)
end)

local function Apply()
    events:UnregisterAllEvents()
    if not Enabled() then return end
    events:RegisterEvent("TRADE_SKILL_SHOW")
    events:RegisterEvent("TRADE_SKILL_LIST_UPDATE")
end

CUI._ReagentUses = { Get = Get, Cfg = Cfg, Apply = Apply, Read = Read, LineFor = LineFor }

F.Start(Apply)
