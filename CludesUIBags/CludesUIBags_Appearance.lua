if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
-------------------------------------------------------------------------------
--  CludesUIBags_Appearance.lua
--  Retail: a mark in the top-right corner of a bag or bank item whose look you
--  have not collected from any item (off by default).
-------------------------------------------------------------------------------
local mod = select(2, ...)
if not (mod and mod.GetSelection) or CludesUI.IS_FOREVER then return end

local CUI = CludesUI
local CLASS_WEAPON, CLASS_ARMOR = Enum.ItemClass.Weapon, Enum.ItemClass.Armor
local EVENTS = {
    "TRANSMOG_COLLECTION_UPDATED",
    "TRANSMOG_COLLECTION_SOURCE_ADDED",
    "TRANSMOG_COLLECTION_SOURCE_REMOVED",
}

local enabled, watcher, queued
local marks = {} -- button -> texture
local known = {} -- item link -> false (nothing to learn), "mine" or "other"

-- "mine": this character can learn the look; "other": only another of yours.
-- nil while the game has not loaded the item.
local function Check(link)
    local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(link)
    if classID ~= CLASS_WEAPON and classID ~= CLASS_ARMOR then return false end
    local appearance, source = C_TransmogCollection.GetItemInfo(link)
    if not source then return nil end
    for _, other in ipairs(C_TransmogCollection.GetAllAppearanceSources(appearance)) do
        if C_TransmogCollection.PlayerHasTransmogItemModifiedAppearance(other) then return false end
    end
    local loaded, account = C_TransmogCollection.AccountCanCollectSource(source)
    if not loaded then return nil end
    if not account then return false end
    local _, mine = C_TransmogCollection.PlayerCanCollectSource(source)
    return mine and "mine" or "other"
end

local function Uncollected(payload)
    local info = payload.info
    local link = info and (payload.itemLink or info.hyperlink)
    if not link then return false end
    local state = known[link]
    if state == nil then
        state = Check(link)
        known[link] = state
    end
    if state == "mine" then return true end
    if state ~= "other" then return false end
    -- Bound to this character: nobody else will ever get it.
    return not info.isBound
        or C_Bank.IsItemAllowedInBankType(
            Enum.BankType.Account,
            ItemLocation:CreateFromBagAndSlot(payload.bag, payload.slot)
        )
end

local function Paint(button, payload)
    local show = Uncollected(payload)
    local mark = marks[button]
    if not mark then
        if not show then return end
        mark = button._textOverlay:CreateTexture(nil, "OVERLAY", nil, 5)
        mark:SetAtlas("lootroll-icon-transmog")
        mark:SetSize(13, 13)
        mark:SetPoint("TOPRIGHT", button._textOverlay, "TOPRIGHT", -1, -1)
        marks[button] = mark
    end
    mark:SetShown(show)
end

local function Repaint()
    queued = nil
    local bags, reagents, bank = _G.CUI_Bags, _G.CUI_BagsReagent, _G.CUI_BankFrame
    if bags and bags:IsShown() then bags:RefreshInventory() end
    if reagents and reagents:IsShown() then reagents:RefreshInventory() end
    if bank and bank:IsShown() then bank:RefreshBank() end
end

-- Called by CUI_Bags:SyncHeaderIcons: follows the setting.
function mod.SyncAppearanceMark()
    local db = CUI._bagsDB
    local on = db ~= nil and db.profile.bagShowAppearanceMark == true
    if on == (enabled or false) then return end
    enabled = on or nil
    if on then
        if not watcher then
            watcher = CreateFrame("Frame")
            watcher:SetScript("OnEvent", function()
                wipe(known)
                if not queued then
                    queued = true
                    C_Timer.After(0.2, Repaint)
                end
            end)
        end
        for _, event in ipairs(EVENTS) do
            watcher:RegisterEvent(event)
        end
        CUI_Bags.RegisterItemOverlayIcon("CUI_Appearance", Paint)
    else
        watcher:UnregisterAllEvents()
        CUI_Bags.UnregisterItemOverlayIcon("CUI_Appearance")
        for _, mark in pairs(marks) do
            mark:Hide()
        end
        wipe(known)
    end
end
