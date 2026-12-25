-- Sell Junk at a merchant: a gray with no sell price is left in the bags
-- without a "could not be sold" line on every visit.
local bags = rawget(_G, "CUI_Bags")
if not bags then OUT:write("== no bags module\n") return end
local items = { [1] = 111, [2] = 222 } -- 111 sells, 222 has no sell price
C_Container.GetContainerNumSlots = function(bag) return bag == 0 and 4 or 0 end
C_Container.GetContainerItemInfo = function(bag, slot)
    local id = bag == 0 and items[slot]
    if not id then return nil end
    return { itemID = id, quality = 0, stackCount = 1, isLocked = false, hasNoValue = id == 222, hyperlink = "item:" .. id }
end
C_Container.GetContainerItemID = function(bag, slot) return bag == 0 and items[slot] or nil end
C_Container.GetContainerItemPurchaseInfo = function() return nil end
C_Container.UseContainerItem = function(_, slot) items[slot] = nil end
GetItemInfoInstant = function(id) return id, "", "", "", 1, 15 end
CursorHasItem = function() return false end
local lines = {}
CludesUI.Print = function(m) lines[#lines + 1] = (m:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Visit(tag)
    wipe(lines)
    bags:SellJunk(true)
    HARNESS_ADVANCE(3)
    OUT:write(("== %s: %s\n"):format(tag, table.concat(lines, " / ")))
end
Visit("first visit")
Visit("second visit, only the worthless gray left")
