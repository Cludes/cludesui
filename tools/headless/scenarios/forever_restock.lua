-- Reminders: Restock buys arrows at a vendor (200 carried, target 1000, sold
-- in stacks of 200) and prints what it bought; then the Talent Points banner
-- in Unlock Mode, which shows a stand-in count of 2.
local CUI = rawget(_G, "CludesUI")
local RM = CUI._Reminders
if not (RM and CUI.IS_FOREVER) then
    OUT:write("== no Reminders on this client\n")
    return
end
local carried = 200
GetInventoryItemID = function() return 2512 end
C_Item.GetItemInfoInstant = function() return nil end
C_Item.GetItemCount = function() return carried end
C_Item.GetItemNameByID = function(id) return id == 2512 and "Rough Arrow" or nil end
GetMoney = function() return 100000 end
GetMerchantNumItems = function() return 2 end
GetMerchantItemLink = function(i) return i == 1 and "|Hitem:2512::|h[Rough Arrow]|h" or "|Hitem:159::|h[Refreshing Spring Water]|h" end
GetMerchantItemMaxStack = function() return 200 end
C_MerchantFrame = C_MerchantFrame or {}
C_MerchantFrame.GetItemInfo = function()
    return { isPurchasable = true, hasExtendedCost = false, stackCount = 200, numAvailable = -1, price = 10 }
end
local buys = {}
BuyMerchantItem = function(index, quantity) buys[#buys + 1] = index .. "x" .. quantity end
C_CurrencyInfo = C_CurrencyInfo or {}
C_CurrencyInfo.GetCoinTextureString = function(c) return c .. "c" end
local said = {}
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local cfg = RM.restock.Cfg()
cfg.enabled, cfg.buy, cfg.ammo, cfg.reagents = true, true, true, false
local merchantFrames = {}
local methods = getmetatable(CreateFrame("Frame")).__index
local Register = methods.RegisterEvent
methods.RegisterEvent = function(f, e, ...)
    if e == "MERCHANT_SHOW" then merchantFrames[#merchantFrames + 1] = f end
    return Register(f, e, ...)
end
RM.restock.Apply()
methods.RegisterEvent = Register
for _, f in ipairs(merchantFrames) do
    local fn = f:GetScript("OnEvent")
    if fn then fn(f, "MERCHANT_SHOW") end
end
OUT:write("== buys: " .. table.concat(buys, ", ") .. "\n")
OUT:write("== chat: " .. table.concat(said, " | ") .. "\n")

local t = RM.talents.Cfg()
t.enabled = true
CUI._unlockActive = true
RM.talents.Apply()
local banner = _G.CludesUITalentPoints
OUT:write("== talent banner: " .. tostring(banner and banner.text:GetText()) .. "\n")
CUI._unlockActive = nil
