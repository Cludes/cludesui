-- Bag window header with a reagent bag on WoW Forever: the backpack and four
-- 16-slot bags full, a 32-slot reagent bag (bag 5) empty. The header must not
-- add the empty reagent slots to the main bags, in each count format.
local ns = CludesUI._ModuleNS and CludesUI._ModuleNS["CludesUIBags"]
local bags = rawget(_G, "CUI_Bags")
if not (ns and bags) then
    OUT:write("== no bags module\n")
    return
end
local p = ns._bagsInternals and ns._bagsInternals.BP and ns._bagsInternals.BP()
if not p then
    OUT:write("== no bags profile\n")
    return
end
rawset(getmetatable(CreateFrame("Button")).__index, "SetNameText", false)
local createFrame = CreateFrame
CreateFrame = function(kind, ...)
    local frame = createFrame(kind, ...)
    if kind == "ItemButton" then
        frame.icon = frame.icon or frame:CreateTexture()
        frame.Count = frame.Count or frame:CreateFontString()
    end
    return frame
end

local SIZE = { [0] = 16, [1] = 16, [2] = 16, [3] = 16, [4] = 16, [5] = 32 }
local FILLED = { [0] = 16, [1] = 16, [2] = 16, [3] = 16, [4] = 16, [5] = 0 }
C_Container.GetContainerNumSlots = function(bag) return SIZE[bag] or 0 end
C_Container.GetContainerNumFreeSlots = function(bag) return (SIZE[bag] or 0) - (FILLED[bag] or 0), 0 end
C_Container.GetContainerItemInfo = function(bag, slot)
    if not (FILLED[bag] and slot <= FILLED[bag]) then return nil end
    return { iconFileID = 134400, stackCount = 1, itemID = 2589 + bag, quality = 1, isLocked = false, isBound = false, hyperlink = "item:" .. (2589 + bag) }
end
C_Container.GetContainerItemLink = function(bag, slot)
    if not (FILLED[bag] and slot <= FILLED[bag]) then return nil end
    return "|cffffffff|Hitem:" .. (2589 + bag) .. "::::::::1:::::::|h[Item " .. bag .. "]|h|r"
end

ns._bagsInternals.SetSelectedGroupName(nil)
ns._bagsInternals.SetSelectedCategoryIndex(0)

for _, format in ipairs({ "used_total", "free_total", "free" }) do
    p.bagSlotCountFormat = format
    if not bags:IsShown() then bags:Show() end
    bags:RefreshInventory()
    local label = bags.Header and bags.Header.itemCount and bags.Header.itemCount:GetText()
    OUT:write("== " .. format .. ": " .. tostring(label):gsub("\n", " | ") .. "\n")
end
p.bagSlotCountFormat = nil
