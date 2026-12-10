-- Bag Space (CludesUIForeverEssentials_BagSpace.lua, Forever): the counter
-- reads free/total for general bags only (a quiver is left out), and chat
-- warns, under its name, at two slots, one slot and full.
local CUI = rawget(_G, "CludesUI")
local BS = CUI._BagSpace
if not BS then
    OUT:write("== no Bag Space on this client\n")
    return
end
local free = { [0] = 10, [1] = 0, [2] = 0, [3] = 0, [4] = 20 }
local slots = { [0] = 16, [1] = 14, [2] = 14, [3] = 8, [4] = 20 }
C_Container.GetContainerNumFreeSlots = function(bag) return free[bag] or 0, bag == 4 and 1 or 0 end
C_Container.GetContainerNumSlots = function(bag) return slots[bag] or 0 end
local said = {}
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
BS.Cfg().enabled = true
BS.Apply()
local function Step(label, n)
    free[0] = n
    HARNESS_FIRE_EVENT("BAG_UPDATE_DELAYED")
    HARNESS_ADVANCE(0.3)
    HARNESS_ADVANCE(0.3)
    local text = _G.CludesUIBagSpace and _G.CludesUIBagSpace:GetRegions()
    local shown = text and text.GetText and text:GetText() or "?"
    OUT:write(("== %s: %s | %s\n"):format(label, (shown:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")), table.concat(said, " / ")))
    wipe(said)
end
Step("10 free", 10)
Step("2 free", 2)
Step("1 free", 1)
Step("full", 0)
Step("room again", 6)

-- Tooltip: the cheapest items in general bags (the arrows in the quiver are
-- left out) and how many slots selling gray items frees.
local items = {
    [0] = { { itemID = 1, hyperlink = "[Broken Fang]", stackCount = 1, quality = 0 }, { itemID = 2, hyperlink = "[Linen Cloth]", stackCount = 5, quality = 1 }, { itemID = 1, hyperlink = "[Broken Fang]", stackCount = 2, quality = 0 } },
    [4] = { { itemID = 3, hyperlink = "[Rough Arrow]", stackCount = 200, quality = 1 } },
}
local PRICE = { [1] = 7, [2] = 13, [3] = 1 }
-- The fake client has no item quality enum; the game's Poor is 0.
Enum.ItemQuality = { Poor = 0 }
C_Container.GetContainerNumSlots = function(bag) return items[bag] and #items[bag] or 0 end
C_Container.GetContainerItemInfo = function(bag, slot) return items[bag] and items[bag][slot] end
C_Item.GetItemInfo = function(id) return "x", nil, nil, nil, nil, nil, nil, nil, nil, nil, PRICE[id] end
GetCoinTextureString = function(c) return c .. "c" end
local tipLines = {}
local tip = GameTooltip
local saved = { tip.SetOwner, tip.AddLine, tip.AddDoubleLine, tip.Show }
tip.SetOwner = function() wipe(tipLines) end
tip.AddLine = function(_, t) tipLines[#tipLines + 1] = t end
tip.AddDoubleLine = function(_, l, r) tipLines[#tipLines + 1] = l .. " = " .. r end
tip.Show = function() end
local onEnter = _G.CludesUIBagSpace and _G.CludesUIBagSpace:GetScript("OnEnter")
if onEnter then onEnter(_G.CludesUIBagSpace) end
for _, l in ipairs(tipLines) do OUT:write("tip: " .. l .. "\n") end
tip.SetOwner, tip.AddLine, tip.AddDoubleLine, tip.Show = unpack(saved)
