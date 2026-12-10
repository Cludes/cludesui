if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_BagSpace.lua  (WoW Forever only)
--  Bag Space: free bag slots on screen ("Bags 28/52"), amber when under a
--  tenth are free and red when full, with a chat warning as they run out.
--  Its tooltip lists the cheapest items you carry by vendor value, so you
--  know what to sell or drop. Click it to open your bags.
--  Only general bags count: quivers, ammo pouches and soul bags hold
--  nothing else, so their free slots would mislead.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature(
    "bagSpace",
    { enabled = false, warn = true },
    { point = "BOTTOMRIGHT", relPoint = "BOTTOMRIGHT", x = -260, y = 60 }
)
local Get, Enabled = F.Get, F.Enabled

local CHEAPEST = 6
local widget, countText
local warnedAt


--- free, total for general bags.
local function Space()
    local free, sum = 0, 0
    for bag = 0, NUM_BAG_SLOTS or 4 do
        local num, family = C_Container.GetContainerNumFreeSlots(bag)
        if (family or 0) == 0 then
            free = free + (num or 0)
            sum = sum + (C_Container.GetContainerNumSlots(bag) or 0)
        end
    end
    return free, sum
end
module.BagSpace = Space

--- The vendor-sellable items in general bags, cheapest first, and the number
--- of slots gray items take with their total value. Quivers, ammo pouches
--- and soul bags are left out: ammo and soul shards are not for selling.
local function Cheapest()
    local entries, junkSlots, junkValue = {}, 0, 0
    for bag = 0, NUM_BAG_SLOTS or 4 do
        local _, family = C_Container.GetContainerNumFreeSlots(bag)
        if (family or 0) == 0 then
            for slot = 1, C_Container.GetContainerNumSlots(bag) do
                local details = C_Container.GetContainerItemInfo(bag, slot)
                if details and details.itemID and not details.hasNoValue then
                    local price = select(11, C_Item.GetItemInfo(details.itemID))
                    if price and price > 0 then
                        local value = price * (details.stackCount or 1)
                        entries[#entries + 1] = { link = details.hyperlink, value = value }
                        if details.quality == Enum.ItemQuality.Poor then
                            junkSlots, junkValue = junkSlots + 1, junkValue + value
                        end
                    end
                end
            end
        end
    end
    table.sort(entries, function(lhs, rhs) return lhs.value < rhs.value end)
    return entries, junkSlots, junkValue
end

local function Paint()
    if not widget then return end
    if not Enabled() then
        widget:Hide()
        return
    end
    local free, sum = Space()
    local color = free == 0 and "|cffff4040"
        or (free < sum / 10 and "|cffffb040" or CUI.Kit.AccentHex())
    countText:SetText(CUI.Lf("%sBags %d/%d|r", color, free, sum))
    widget:SetWidth(countText:GetStringWidth() + 8)
    widget:Show()
    if Get("warn") then
        if free <= 2 and warnedAt ~= free then
            warnedAt = free
            CUI.Print(
                "|cff4cc9f0" .. CUI.L("Bag Space:") .. "|r "
                    .. (free == 0 and ("|cffff4040" .. CUI.L("Your bags are full.") .. "|r")
                        or free == 1 and ("|cffffb040" .. CUI.L("Only 1 bag slot left.") .. "|r")
                        or ("|cffffb040" .. CUI.Lf("Only %d bag slots left.", free) .. "|r"))
            )
        elseif free > 2 then
            warnedAt = nil
        end
    end
end

local function Build()
    if widget then return widget end
    widget = CreateFrame("Button", "CludesUIBagSpace", UIParent)
    widget:SetSize(90, 20)
    countText = widget:CreateFontString(nil, "OVERLAY")
    CUI.Kit.Font(countText, 13, "essentials")
    countText:SetPoint("CENTER")
    widget:SetScript("OnClick", function()
        if ToggleAllBags then ToggleAllBags() end
    end)
    widget:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(CUI.L("Cheapest items you carry"), CUI.Kit.Accent())
        local entries, junkSlots, junkValue = Cheapest()
        if #entries == 0 then GameTooltip:AddLine(CUI.L("Nothing a vendor buys."), 0.6, 0.6, 0.6) end
        for index = 1, math.min(CHEAPEST, #entries) do
            GameTooltip:AddDoubleLine(
                entries[index].link,
                GetCoinTextureString(entries[index].value),
                1,
                1,
                1,
                1,
                1,
                1
            )
        end
        if junkSlots > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine(
                junkSlots == 1 and CUI.L("Selling your gray item frees 1 slot.")
                    or CUI.Lf("Selling your gray items frees %d slots.", junkSlots),
                GetCoinTextureString(junkValue),
                1,
                1,
                1,
                1,
                1,
                1
            )
        end
        GameTooltip:AddLine(CUI.L("Click to open your bags."), 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return widget
end

local eventFrame = CreateFrame("Frame")
local queued
eventFrame:SetScript("OnEvent", function()
    if queued then return end
    queued = true
    C_Timer.After(0.2, function()
        queued = nil
        Paint()
    end)
end)

local function Apply()
    if Enabled() then
        Build()
        eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
        eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
        if not CUI._unlockActive then F.Place(widget) end
    else
        eventFrame:UnregisterAllEvents()
    end
    Paint()
end

CUI._BagSpace = { Get = Get, Cfg = F.Cfg, Apply = Apply }

F.Start(Apply, {
    key = "CUI_BagSpace",
    label = "Bag Space",
    order = 745,
    frame = function(build)
        if build then
            Build()
            Paint()
        end
        return widget
    end,
    size = function() return 90, 20 end,
    noAnchorTarget = true,
    noSizeMatchTarget = true,
})
