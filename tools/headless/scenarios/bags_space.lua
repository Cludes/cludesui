-- Bag space in the Modern display: four 16-slot bags holding a few items,
-- with Space Bar and Free Space Slots off and then on. Prints the chip strip
-- (each chip's label, the More chip), the Space Bar's text and the Free Space
-- section (its header, each counted slot and its tooltip).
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
-- The fake client makes a stand-in for any Set* field; a real slot has no
-- SetNameText until the bags make one.
rawset(getmetatable(CreateFrame("Button")).__index, "SetNameText", false)
-- Nor does it give an item button the template's icon and count.
local createFrame = CreateFrame
CreateFrame = function(kind, ...)
    local frame = createFrame(kind, ...)
    if kind == "ItemButton" then
        frame.icon = frame.icon or frame:CreateTexture()
        frame.Count = frame.Count or frame:CreateFontString()
    end
    return frame
end

-- Bags 0-3 of 16 slots; items in the first slots of each (2, 16, 13 and 0 free).
local FILLED = { [0] = 14, [1] = 0, [2] = 3, [3] = 16 }
C_Container.GetContainerNumSlots = function(bag) return FILLED[bag] and 16 or 0 end
C_Container.GetContainerNumFreeSlots = function(bag) return FILLED[bag] and (16 - FILLED[bag]) or 0, 0 end
C_Container.GetContainerItemInfo = function(bag, slot)
    if not (FILLED[bag] and slot <= FILLED[bag]) then return nil end
    return { iconFileID = 134400, stackCount = 1, itemID = 2589 + bag, quality = 1, isLocked = false, isBound = false, hyperlink = "item:" .. (2589 + bag) }
end
C_Container.GetContainerItemLink = function(bag, slot)
    if not (FILLED[bag] and slot <= FILLED[bag]) then return nil end
    return "|cffffffff|Hitem:" .. (2589 + bag) .. "::::::::1:::::::|h[Item " .. bag .. "]|h|r"
end

p.bagDisplayMode = "modern"
p.bagDefaultBagType = "all"
local fn = bags.IsListMode
for i = 1, 20 do
    local name = debug.getupvalue(fn, i)
    if not name then break end
    if name == "_listMode" then debug.setupvalue(fn, i, nil) end
end

-- The All Items view (WoW Forever opens on MultiBag, which draws its empty slots).
ns._bagsInternals.SetSelectedGroupName(nil)
ns._bagsInternals.SetSelectedCategoryIndex(0)

local function Strip()
    for _, c in ipairs({ bags:GetChildren() }) do
        local labels, spaceText = {}, nil
        for _, b in ipairs(c["\0children"] or {}) do
            if b:IsShown() and b._label and (rawget(b, "_catIdx") ~= nil or rawget(b, "_overflow") ~= nil) then
                labels[#labels + 1] = (b._label:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            end
            if b:IsShown() and rawget(b, "_track") then spaceText = b._text:GetText() end
        end
        if #labels > 0 then return table.concat(labels, " | "), spaceText end
    end
end

local function FreeSlots()
    local out = {}
    for _, button in pairs(ns.itemSlots or {}) do
        if button:GetParent():IsShown() and rawget(button, "_freeKind") then
            local lines = {}
            local keepSet, keepAdd = GameTooltip.SetText, GameTooltip.AddLine
            GameTooltip.SetText = function(_, t) lines[#lines + 1] = tostring(t) end
            GameTooltip.AddLine = function(_, t) lines[#lines + 1] = tostring(t) end
            for _, fnEnter in ipairs({ button:GetScript("OnEnter") }) do
                pcall(fnEnter, button)
            end
            GameTooltip.SetText, GameTooltip.AddLine = keepSet, keepAdd
            out[#out + 1] = ("%s: shows %s, bag %d slot %d | %s"):format(tostring(button._freeKind), tostring(button._freeCount:GetText()),
                button:GetParent():GetID(), button:GetID(), table.concat(lines, " / "))
        end
    end
    table.sort(out)
    return out
end

local function Open(label)
    local ok, err = pcall(function()
        if not bags:IsShown() then bags:Show() end
        bags:RefreshInventory()
    end)
    HARNESS_ADVANCE(0.5)
    local chips, spaceText = Strip()
    OUT:write(("== %s: refresh %s\n"):format(label, ok and "ok" or ("ERR " .. tostring(err))))
    OUT:write("   chips: " .. tostring(chips) .. "\n")
    OUT:write("   space bar: " .. tostring(spaceText) .. "\n")
    local free = FreeSlots()
    OUT:write("   free space slots: " .. #free .. "\n")
    for _, line in ipairs(free) do
        OUT:write("     " .. line .. "\n")
    end
end

Open("options off")
p.bagSpaceBar, p.bagFreeSpaceSlots = true, true
Open("options on")
