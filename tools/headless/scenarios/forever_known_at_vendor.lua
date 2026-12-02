-- Known at Vendors (CludesUIForeverEssentials_KnownAtVendor.lua, Forever):
-- a vendor with three skinned rows; the second is a recipe you know. Only it
-- is tinted green; on the buyback tab nothing is; off, nothing is.
local CUI = rawget(_G, "CludesUI")
local KV = CUI._KnownAtVendor
if not KV then
    OUT:write("== no Known at Vendors on this client\n")
    return
end
ITEM_SPELL_KNOWN = "Already known"
MerchantFrame = MerchantFrame or CreateFrame("Frame")
MerchantFrame.selectedTab = 1
local tinted = {}
SetItemButtonTextureVertexColor = function(button, r, g, b) tinted[#tinted + 1] = button:GetID() .. "=" .. ("%.1f,%.1f,%.1f"):format(r, g, b) end
for i = 1, 3 do
    local row = CreateFrame("Frame", "CUI_MerchantItem" .. i, UIParent)
    row.ItemButton = CreateFrame("Button", nil, row)
    row.ItemButton:SetID(i)
    row:Show()
end
C_TooltipInfo = C_TooltipInfo or {}
C_TooltipInfo.GetMerchantItem = function(i)
    local lines = { { leftText = "Recipe: Thing " .. i } }
    if i == 2 then lines[2] = { leftText = "Already known" } end
    return { lines = lines }
end
local function Paint(label)
    wipe(tinted)
    KV.Paint()
    OUT:write(("== %s: %s\n"):format(label, #tinted > 0 and table.concat(tinted, ", ") or "nothing tinted"))
end
CludesUIDB.knownAtVendor = nil
KV.Apply()
Paint("vendor tab")
MerchantFrame.selectedTab = 2
Paint("buyback tab")
MerchantFrame.selectedTab = 1
KV.Cfg().enabled = false
Paint("switched off")
