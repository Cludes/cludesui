-- Consumable Bar (CludesUIForeverEssentials_ConsumableBar.lua, Forever): the
-- bar lists potions before food, and within each the highest required level
-- first, so with a small icon limit the best items stay on the bar; items
-- above your level are left off until you reach it.
local CUI = rawget(_G, "CludesUI")
local CB = CUI._ConsumableBar
if not CB then
    OUT:write("== no Consumable Bar on this client\n")
    return
end
local ITEMS = { -- id = { name, subclass, required level }
    [118] = { "Minor Healing Potion", 1, 1 },
    [929] = { "Healing Potion", 1, 12 },
    [3928] = { "Superior Healing Potion", 1, 35 },
    [4536] = { "Shiny Red Apple", 5, 1 },
    [8952] = { "Roasted Quail", 5, 45 },
}
local bag = { 118, 4536, 929, 8952, 3928 }
C_Container.GetContainerNumSlots = function(b) return b == 0 and #bag or 0 end
C_Container.GetContainerItemID = function(b, s) return b == 0 and bag[s] or nil end
C_Item.GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, Enum.ItemClass.Consumable, ITEMS[id][2] end
C_Item.GetItemInfo = function(id) local i = ITEMS[id]; return i[1], nil, 1, i[3], i[3] end
C_Item.GetItemCount = function() return 5 end
C_Item.GetItemIconByID = function() return 134400 end
InCombatLockdown = function() return false end
local cfg = CB.Cfg()
cfg.enabled, cfg.maxIcons = true, 3
CB.Apply()
local holder = _G.CludesUIConsumableBar
local shown = {}
for _, child in ipairs({ holder:GetChildren() }) do
    if child:IsShown() and child.itemID then shown[#shown + 1] = child end
end
table.sort(shown, function(a, b) return select(4, a:GetPoint(1)) < select(4, b:GetPoint(1)) end)
local names = {}
for _, b in ipairs(shown) do names[#names + 1] = ITEMS[b.itemID][1] end
OUT:write("== bar (3 icons): " .. table.concat(names, ", ") .. "\n")
cfg.maxIcons = 5
CB.Apply()
names = {}
shown = {}
for _, child in ipairs({ holder:GetChildren() }) do
    if child:IsShown() and child.itemID then shown[#shown + 1] = child end
end
table.sort(shown, function(a, b) return select(4, a:GetPoint(1)) < select(4, b:GetPoint(1)) end)
for _, b in ipairs(shown) do names[#names + 1] = ITEMS[b.itemID][1] end
OUT:write("== bar (5 icons): " .. table.concat(names, ", ") .. "\n")
-- At level 30 the Superior Healing Potion (35) and Roasted Quail (45) cannot
-- be used yet, so they stay off the bar; at 45 they come back.
UnitLevel = function() return 30 end
local function Bar(label)
    CB.Apply()
    local list = {}
    for _, child in ipairs({ holder:GetChildren() }) do
        if child:IsShown() and child.itemID then list[#list + 1] = child end
    end
    table.sort(list, function(a, b) return select(4, a:GetPoint(1)) < select(4, b:GetPoint(1)) end)
    local out = {}
    for _, b in ipairs(list) do out[#out + 1] = ITEMS[b.itemID][1] end
    OUT:write("== " .. label .. ": " .. table.concat(out, ", ") .. "\n")
end
Bar("level 30")
UnitLevel = function() return 45 end
Bar("level 45")
