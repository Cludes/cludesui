if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_KnownAtVendor.lua  (WoW Forever only)
--  Known at Vendors: on a vendor, recipes and anything else you already know
--  (the item's own tooltip says "Already known") are tinted green, so they are
--  never bought twice. Works on the stock vendor window and on CludesUI's
--  skinned one; the buyback tab is left alone.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("knownAtVendor", { enabled = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local MAX_ROWS = 200
-- merchant index -> true / false. Wiped when a vendor opens, when its list
-- changes (stock selling out moves the indexes) and when you learn something
-- (a recipe bought and used here turns green without reopening the vendor).
local cache = {}

local function Known(index)
    if cache[index] ~= nil then return cache[index] end
    local known = false
    local data = C_TooltipInfo and C_TooltipInfo.GetMerchantItem and C_TooltipInfo.GetMerchantItem(index)
    local want = ITEM_SPELL_KNOWN
    if data and data.lines and type(want) == "string" then
        for _, line in ipairs(data.lines) do
            local text = line.leftText
            if type(text) == "string" and not (issecretvalue and issecretvalue(text)) and text == want then
                known = true
                break
            end
        end
    end
    cache[index] = known
    return known
end

local function Tint(row)
    local button = row and row.ItemButton
    if not (button and button.GetID and row:IsShown()) then return end
    local index = button:GetID()
    if not index or index < 1 then return end
    if Known(index) then
        SetItemButtonTextureVertexColor(button, 0.3, 1, 0.3)
        if row.Name then row.Name:SetTextColor(0.3, 1, 0.3) end
    end
end

-- Every shown vendor row, stock (MerchantItemN) and skinned (CUI_MerchantItemN).
local function Paint()
    if not Enabled() or not MerchantFrame or MerchantFrame.selectedTab ~= 1 then return end
    for i = 1, MAX_ROWS do
        local stock, skinned = _G["MerchantItem" .. i], _G["CUI_MerchantItem" .. i]
        if not stock and not skinned then break end
        Tint(stock)
        Tint(skinned)
    end
end

local hooked = false
local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    wipe(cache)
    if event == "SPELLS_CHANGED" and not (MerchantFrame and MerchantFrame:IsShown()) then return end
    -- After the window (and the skin) has drawn its rows.
    C_Timer.After(0, Paint)
end)

local function Apply()
    events:UnregisterAllEvents()
    if not Enabled() then return end
    events:RegisterEvent("MERCHANT_SHOW")
    events:RegisterEvent("MERCHANT_UPDATE")
    events:RegisterEvent("SPELLS_CHANGED")
    if not hooked and type(MerchantFrame_Update) == "function" then
        hooked = true
        hooksecurefunc("MerchantFrame_Update", function() C_Timer.After(0, Paint) end)
    end
end

CUI._KnownAtVendor = { Get = Get, Cfg = Cfg, Apply = Apply, Paint = Paint, Known = Known }

F.Start(Apply)
