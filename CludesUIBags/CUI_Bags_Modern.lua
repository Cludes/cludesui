if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
-------------------------------------------------------------------------------
--  CUI_Bags_Modern.lua
--  The Modern bag display (bagDisplayMode = "modern"): the Grid display with
--  no sidebar. A strip of category chips under the header picks what the
--  grid shows (All, or one group or category that holds items), each chip
--  with its item count; chips that do not fit go in a More chip's menu. The
--  grid keeps its inline category headers, and the search box is wider.
--  Space Bar (opt-in, bagSpaceBar): the strip's right end shows how full the
--  bags are, as a bar and the free slots, whatever the chips show.
--  Everything else (slots, sorting, refresh) is the Grid display's own.
--  Reads the earlier Bags files through ns and ns._bagsInternals.
-------------------------------------------------------------------------------
local mod = select(2, ...)
local Inner = mod._bagsInternals
-- CludesUIBags.lua or an earlier CUI_Bags_*.lua file failed to load.
if not Inner or Inner.broken then return end
Inner.broken = true

local CUI = CludesUI
local GetAccentRGB, SetBagFont = Inner.GetAccentRGB, Inner.SetBagFont
local SetSelectedCategoryIndex = Inner.SetSelectedCategoryIndex
local SetSelectedGroupName = Inner.SetSelectedGroupName
local BP = Inner.BP

local selectedCategoryIndex = Inner.selectedCategoryIndex
Inner.categoryIndexSetters[#Inner.categoryIndexSetters + 1] = function(val) selectedCategoryIndex = val end
local selectedGroupName
Inner.groupNameSetters[#Inner.groupNameSetters + 1] = function(val) selectedGroupName = val end

local STRIP_H = 32 -- the chip strip under the header
local CHIP_H = 22
local CHIP_GAP = 6
local CHIP_PAD = 10 -- text inset each side of a chip
local SEARCH_W = 240 -- the search box, wider than the Grid display's
local SPACE_W = 150 -- the Space Bar's room at the strip's right end
local BAR_W, BAR_H = 64, 6
local COUNT_COLOR = "|cff8a94a0"

local function Modern() return CUI_Bags and CUI_Bags.IsModernMode and CUI_Bags.IsModernMode() == true end

--- Height the Modern strip adds under the header (0 in every other display).
function mod.ModernStripH() return Modern() and STRIP_H or 0 end

local strip
local chips = {}

local function ChipText(name, count, on)
    if not count then return name end
    if on then return name .. "  " .. count end
    return name .. "  " .. COUNT_COLOR .. count .. "|r"
end

local function PaintChip(chip, on)
    local red, green, blue = GetAccentRGB()
    chip._label:SetText(ChipText(chip._name or "", chip._count, on))
    if on then
        chip._fill:SetColorTexture(red, green, blue, 1)
        chip._label:SetTextColor(0.04, 0.05, 0.06, 1)
    elseif chip._hovered then
        chip._fill:SetColorTexture(1, 1, 1, 0.10)
        chip._label:SetTextColor(1, 1, 1, 1)
    else
        chip._fill:SetColorTexture(1, 1, 1, 0.05)
        chip._label:SetTextColor(0.78, 0.80, 0.84, 1)
    end
end

local function RecordSelected(record)
    if record.groupName then return selectedGroupName == record.groupName end
    return not selectedGroupName and selectedCategoryIndex == record.catIdx
end

local function ChipSelected(chip)
    if chip._overflow then
        for _, record in ipairs(chip._overflow) do
            if RecordSelected(record) then return true end
        end
        return false
    end
    return RecordSelected({ catIdx = chip._catIdx, groupName = chip._groupName })
end

local function Pick(record)
    SetSelectedGroupName(record.groupName)
    SetSelectedCategoryIndex(record.catIdx)
    if CUI_Bags._scrollFrame then CUI_Bags._scrollFrame:SetVerticalScroll(0) end
    CUI_Bags:RefreshInventory()
end

-- A chip shows its own group or category; the More chip opens a menu of the
-- ones that did not fit on the strip.
local function OnChipClick(chip)
    if not chip._overflow then return Pick({ catIdx = chip._catIdx, groupName = chip._groupName }) end
    CUI.Kit.ContextMenu(chip, function(_, root)
        for _, record in ipairs(chip._overflow) do
            root:CreateRadio(
                record.name .. "  " .. COUNT_COLOR .. record.count .. "|r",
                function() return RecordSelected(record) end,
                function() Pick(record) end
            )
        end
    end)
end

local function GetChip(i)
    local chip = chips[i]
    if chip then return chip end
    chip = CreateFrame("Button", nil, strip)
    chip:SetHeight(CHIP_H)
    chip._fill = chip:CreateTexture(nil, "BACKGROUND")
    chip._fill:SetAllPoints()
    if CUI.PanelPP then CUI.PanelPP.CreateBorder(chip, 1, 1, 1, 0.12, 1, "OVERLAY", 7) end
    chip._label = chip:CreateFontString(nil, "OVERLAY")
    SetBagFont(chip._label, 11)
    chip._label:SetPoint("CENTER", 0, 0)
    chip:SetScript("OnEnter", function(self)
        self._hovered = true
        PaintChip(self, ChipSelected(self))
    end)
    chip:SetScript("OnLeave", function(self)
        self._hovered = false
        PaintChip(self, ChipSelected(self))
    end)
    chip:SetScript("OnClick", OnChipClick)
    chips[i] = chip
    return chip
end

local function EnsureStrip()
    if strip or not CUI_Bags.Header then return strip end
    strip = CreateFrame("Frame", nil, CUI_Bags)
    strip:SetPoint("TOPLEFT", CUI_Bags.Header, "BOTTOMLEFT", 0, 0)
    strip:SetPoint("TOPRIGHT", CUI_Bags.Header, "BOTTOMRIGHT", 0, 0)
    strip:SetHeight(STRIP_H)
    strip:SetFrameLevel(CUI_Bags.Header:GetFrameLevel())
    local shade = strip:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints()
    shade:SetColorTexture(0, 0, 0, 0.25)
    local Pix = CUI.PP
    local px = (Pix and Pix.mult) or 1
    local rule = strip:CreateTexture(nil, "ARTWORK")
    rule:SetHeight(px)
    rule:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", 0, 0)
    rule:SetPoint("BOTTOMRIGHT", strip, "BOTTOMRIGHT", 0, 0)
    rule:SetColorTexture(0.15, 0.15, 0.15, 1)
    -- The wider search box: the header has room once the sidebar is gone
    if CUI_Bags._searchBox then CUI_Bags._searchBox:SetWidth(SEARCH_W) end
    return strip
end

-------------------------------------------------------------------------------
--  Space Bar: how full the bags are (the reagent bag and WoW Forever's
--  profession bags apart, as the game counts them), at the strip's right end.
--  The bar runs in the accent color, amber from 85% full and red at two free
--  slots or fewer; hover lists every bag.
-------------------------------------------------------------------------------
local space

-- The bags' free and total slots: { main = {free, total}, list = { {bag, free, total}, ... } }.
local function SpaceCounts()
    local special = mod.SpecialBags and mod.SpecialBags()
    local free, total, list = 0, 0, {}
    for bag = 0, 5 do
        local slots = C_Container.GetContainerNumSlots(bag) or 0
        if slots > 0 then
            local open = C_Container.GetContainerNumFreeSlots(bag) or 0
            list[#list + 1] = { bag = bag, free = open, total = slots }
            if bag ~= 5 and not (special and special[bag]) then
                free, total = free + open, total + slots
            end
        end
    end
    return free, total, list
end

local function SpaceEnter(self)
    local _, _, list = SpaceCounts()
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    GameTooltip:SetText(CUI.L("Bag Space"), 1, 1, 1)
    for _, entry in ipairs(list) do
        GameTooltip:AddDoubleLine(
            mod.BagDisplayName and mod.BagDisplayName(entry.bag) or tostring(entry.bag),
            CUI.Lf("%d of %d free", entry.free, entry.total),
            0.78,
            0.80,
            0.84,
            1,
            1,
            1
        )
    end
    GameTooltip:Show()
end

local function EnsureSpace()
    if space then return space end
    space = CreateFrame("Frame", nil, strip)
    space:SetSize(SPACE_W, STRIP_H)
    space:SetPoint("RIGHT", strip, "RIGHT", -CHIP_GAP, 0)
    space:EnableMouse(true)
    space:SetScript("OnEnter", SpaceEnter)
    space:SetScript("OnLeave", function() GameTooltip:Hide() end)
    space._text = space:CreateFontString(nil, "OVERLAY")
    SetBagFont(space._text, 12)
    space._text:SetPoint("RIGHT", space, "RIGHT", 0, 0)
    space._text:SetJustifyH("RIGHT")
    space._track = space:CreateTexture(nil, "ARTWORK")
    space._track:SetSize(BAR_W, BAR_H)
    space._track:SetPoint("RIGHT", space._text, "LEFT", -8, 0)
    space._track:SetColorTexture(1, 1, 1, 0.08)
    space._fill = space:CreateTexture(nil, "ARTWORK", nil, 1)
    space._fill:SetHeight(BAR_H)
    space._fill:SetPoint("LEFT", space._track, "LEFT", 0, 0)
    return space
end

-- Repaints the Space Bar; returns the width it takes from the chips (0 when off).
local function PaintSpace()
    if not (BP and BP().bagSpaceBar == true) then
        if space then space:Hide() end
        return 0
    end
    EnsureSpace()
    local free, total = SpaceCounts()
    if total <= 0 then
        space:Hide()
        return 0
    end
    local share = (total - free) / total
    local red, green, blue = GetAccentRGB()
    if free <= 2 then
        red, green, blue = 1, 0.3, 0.3
    elseif share >= 0.85 then
        red, green, blue = 1, 0.7, 0.2
    end
    space._fill:SetWidth(math.max(1, BAR_W * share))
    space._fill:SetColorTexture(red, green, blue, 1)
    space._text:SetText(CUI.Lf("%d free", free))
    if free <= 2 or share >= 0.85 then
        space._text:SetTextColor(red, green, blue, 1)
    else
        space._text:SetTextColor(0.78, 0.80, 0.84, 1)
    end
    space:Show()
    return SPACE_W
end

--- Repaints the chip strip: All, then each group or category holding items,
--- in the categories' own order (a group once, by its name). Chips that do
--- not fit on the strip's one row are left off; All always fits.
function mod.BuildModernChips(categoryCounts, totalCount)
    if not Modern() or not EnsureStrip() then return end
    local list = { { catIdx = 0, name = CUI.L("All Items"), count = totalCount or 0 } }
    local categories = CUI_CategoryManager and CUI_CategoryManager:GetCategories() or {}
    local seenGroups = {}
    for ci, category in ipairs(categories) do
        if category.groupName then
            if not seenGroups[category.groupName] then
                seenGroups[category.groupName] = true
                local total = 0
                for _, mi in ipairs(CUI_CategoryManager:GetGroupMembers(category.groupName)) do
                    total = total + (categoryCounts and categoryCounts[mi] or 0)
                end
                if total > 0 then
                    list[#list + 1] = {
                        catIdx = 0,
                        groupName = category.groupName,
                        name = category.groupName,
                        count = total,
                    }
                end
            end
        elseif not category.isEquipSet then
            local n = categoryCounts and categoryCounts[ci] or 0
            if n > 0 then list[#list + 1] = { catIdx = ci, name = category.name, count = n } end
        end
    end

    local room = strip:GetWidth() - 2 * CHIP_GAP - PaintSpace()
    -- Each chip's width with its count; All always shows.
    local widths = {}
    local measure = GetChip(1)
    for i, record in ipairs(list) do
        measure._label:SetText(ChipText(record.name, record.count, false))
        widths[i] = math.ceil(measure._label:GetStringWidth()) + 2 * CHIP_PAD
    end
    local shown, used = 0, 0
    for i = 1, #list do
        if i > 1 and used + widths[i] > room then break end
        used, shown = used + widths[i] + CHIP_GAP, i
    end
    -- What did not fit goes in a More chip, made room for by dropping chips from the end.
    local overflow
    if shown < #list then
        measure._label:SetText(ChipText(CUI.L("More"), #list - shown + 1, false))
        local moreW = math.ceil(measure._label:GetStringWidth()) + 2 * CHIP_PAD
        while shown > 1 and used + moreW > room do
            shown = shown - 1
            used = used - widths[shown + 1] - CHIP_GAP
        end
        overflow = {}
        for i = shown + 1, #list do
            overflow[#overflow + 1] = list[i]
        end
    end
    local x = CHIP_GAP
    for i = 1, shown do
        local record, chip = list[i], GetChip(i)
        chip._catIdx, chip._groupName, chip._overflow = record.catIdx, record.groupName, nil
        chip._name, chip._count = record.name, record.count
        chip:SetWidth(widths[i])
        chip:ClearAllPoints()
        chip:SetPoint("LEFT", strip, "LEFT", x, 0)
        PaintChip(chip, ChipSelected(chip))
        chip:Show()
        x = x + widths[i] + CHIP_GAP
    end
    local last = shown
    if overflow then
        last = shown + 1
        local chip = GetChip(last)
        chip._catIdx, chip._groupName, chip._overflow = nil, nil, overflow
        chip._name, chip._count = CUI.L("More"), #overflow
        PaintChip(chip, false)
        chip:SetWidth(math.ceil(chip._label:GetStringWidth()) + 2 * CHIP_PAD)
        chip:ClearAllPoints()
        chip:SetPoint("LEFT", strip, "LEFT", x, 0)
        PaintChip(chip, ChipSelected(chip))
        chip:Show()
    end
    for i = last + 1, #chips do
        chips[i]:Hide()
    end
    strip:Show()
end

Inner.broken = false
