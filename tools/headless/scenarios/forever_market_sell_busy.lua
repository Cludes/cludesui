-- Market Panel searches wait while the game's own Sell tab holds an item
-- (CludesUIForeverEssentials_MarketPanel.lua, Forever). User report 2 Dec:
-- the panel's search refreshed the game's Sell tab, whose deposit read nil
-- for a reagent bag item, and the game's frame errored. Now: no search while
-- the tab holds an item; once it is empty the waiting search goes out.
local CUI = rawget(_G, "CludesUI")
local MP = CUI._MarketPanel
if not MP then
    OUT:write("== no Market Panel on this client\n")
    return
end
local held = { bagID = 5, slotIndex = 7 }
local house = rawget(_G, "AuctionHouseFrame") or CreateFrame("Frame", "AuctionHouseFrame", UIParent)
house.CommoditiesSellFrame = { GetItem = function() return held end }
house.ItemSellFrame = { GetItem = function() return nil end }
local sent = 0
C_AuctionHouse.IsThrottledMessageSystemReady = function() return true end
C_AuctionHouse.MakeItemKey = function(id) return { itemID = id } end
C_AuctionHouse.SendSearchQuery = function() sent = sent + 1 end

MP.Listings.Want({ commodity = true, itemID = 2589 })
OUT:write(("== game Sell tab holds an item: searches sent %d, state %s\n"):format(sent, tostring(MP.Listings.state)))
HARNESS_TICK(0.1, 25)
OUT:write(("== 2.5 s later, still held: searches sent %d, state %s\n"):format(sent, tostring(MP.Listings.state)))
held = nil
HARNESS_TICK(0.1, 12)
OUT:write(("== item taken out of the game's Sell tab: searches sent %d, state %s\n"):format(sent, tostring(MP.Listings.state)))
MP.Listings.Want(nil)
house.CommoditiesSellFrame, house.ItemSellFrame = nil, nil
