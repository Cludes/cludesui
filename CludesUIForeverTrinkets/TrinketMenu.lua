if CUI_TRINKETS_SKIP then return end -- CludesUI: see CludesUIForeverTrinkets_Guard.lua
local QUALITY_COLOR = {
    [0] = "|cFF9D9D9D", -- Poor
    [1] = "|cFFFFFFFF", -- Common
    [2] = "|cFF1EFF00", -- Uncommon
    [3] = "|cFF0070DD", -- Rare
    [4] = "|cFFA335EE", -- Epic
    [5] = "|cFFFF8000", -- Legendary
}
local addonName = ...

-- Localization: uses TrinketMenuDB.language (auto/en/es); in 'auto' it follows the client locale.
local function L(key, ...)
    local lang = TrinketMenuDB and TrinketMenuDB.language
    if not lang or lang == "auto" or not TrinketMenuLocales[lang] then
        lang = (GetLocale() or "enUS"):sub(1, 2) == "es" and "es" or "en"
    end
    local text = TrinketMenuLocales[lang][key] or TrinketMenuLocales.en[key] or key
    if select("#", ...) > 0 then return text:format(...) end
    return text
end

local EQUIPMENT_SLOTS = {
    { id = 13, labelKey = "TRINKET1", dbKey = "showSlot13" },
    { id = 14, labelKey = "TRINKET2", dbKey = "showSlot14" },
}

-- Usable gear bar (optional, off by default): the other equipment slots, in character-sheet order.
local GEAR_SLOTS = { 1, 2, 3, 15, 5, 4, 19, 9, 10, 6, 7, 8, 11, 12, 16, 17, 18 }

-- Slots each kind of item can be equipped in.
local EQUIP_LOC_SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_BODY = { 4 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 },
    INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 },
    INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 },
    INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 },
    INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 },
    INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 }, INVTYPE_TABARD = { 19 },
}

local function IsTrinketSlot(slotID)
    return slotID == 13 or slotID == 14
end

local function SlotLabel(slotID)
    if slotID == 13 then return L("TRINKET1") end
    if slotID == 14 then return L("TRINKET2") end
    return L("SLOT_" .. slotID)
end

local function ItemFitsSlot(equipLocation, slotID)
    for _, fitSlot in ipairs(EQUIP_LOC_SLOTS[equipLocation] or {}) do
        if fitSlot == slotID then
            -- One-hand weapons only go in the off hand for classes that can dual wield.
            if equipLocation == "INVTYPE_WEAPON" and slotID == 17 and CanDualWield and not CanDualWield() then
                return false
            end
            return true
        end
    end
    return false
end

local function GetItemInfo(itemID)
    if not itemID then return nil end
    if C_Item and C_Item.GetItemInfo then
        return C_Item.GetItemInfo(itemID)
    elseif _G.GetItemInfo then
        return _G.GetItemInfo(itemID)
    end
end

-- Asks the game to load an item it has not sent yet, once per item: every load fires GET_ITEM_INFO_RECEIVED, and
-- asking again on each refresh kept the lists rebuilding over and over (lag with many items in the bags).
local RequestItemData
do
    local asked = {}
    RequestItemData = function(itemID)
        if not itemID or asked[itemID] or not (C_Item and C_Item.RequestLoadItemDataByID) then return end
        asked[itemID] = true
        C_Item.RequestLoadItemDataByID(itemID)
    end
end

local function GetItemInfoInstant(itemID)
    if not itemID then return nil end
    if C_Item and C_Item.GetItemInfoInstant then
        return C_Item.GetItemInfoInstant(itemID)
    elseif _G.GetItemInfoInstant then
        return _G.GetItemInfoInstant(itemID)
    end
end

local function GetBagSlotCount(bag)
    if C_Container and C_Container.GetContainerNumSlots then
        return C_Container.GetContainerNumSlots(bag) or 0
    end
    return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end

local function GetBagItemID(bag, slot)
    if C_Container and C_Container.GetContainerItemID then
        return C_Container.GetContainerItemID(bag, slot)
    end
    return GetContainerItemID and GetContainerItemID(bag, slot)
end

-- Where this item is in your bags now.
local function FindItemInBags(itemID)
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, GetBagSlotCount(bag) do
            if GetBagItemID(bag, slot) == itemID then return bag, slot end
        end
    end
end

local function BagItemIsLocked(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        return type(info) == "table" and info.isLocked == true
    end
    if GetContainerItemInfo then
        local _, _, locked = GetContainerItemInfo(bag, slot)
        return locked and true or false
    end
    return false
end

local function GetBagItemLink(bag, slot)
    if C_Container and C_Container.GetContainerItemLink then
        return C_Container.GetContainerItemLink(bag, slot)
    end
    return GetContainerItemLink and GetContainerItemLink(bag, slot)
end

local function GetBagItemIcon(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        return type(info) == "table" and info.iconFileID or nil
    end
    if GetContainerItemInfo then
        return (GetContainerItemInfo(bag, slot))
    end
end

local function PickupBagItem(bag, slot)
    if C_Container and C_Container.PickupContainerItem then
        C_Container.PickupContainerItem(bag, slot)
    elseif PickupContainerItem then
        PickupContainerItem(bag, slot)
    else
        error(L("ERR_BAG_API"))
    end
end

local function GetItemEquipLocation(itemID)
    if not itemID then return nil end
    local _, _, _, equipLocation = GetItemInfoInstant(itemID)
    if equipLocation then return equipLocation end

    local _, _, _, _, _, _, _, _, equipLocation = GetItemInfo(itemID)
    return equipLocation
end

-- Messages in chat. With "Hide chat messages" on, only the replies to a /trinketmenu command you typed still show
-- (and the ones that say so); swaps, queue, ready and auto-rotation messages stay quiet.
local chatReply = false
local function Print(message, always)
    if TrinketMenuDB and TrinketMenuDB.hideChat and not always and not chatReply then
        return
    end
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cFFFFD100[TrinketMenu]|r " .. tostring(message))
    end
end

local function GetItemName(itemID)
    if not itemID then return L("SLOT_EMPTY", "") end
    local name = GetItemInfo(itemID)
    if name then return name end
    -- not loaded yet ("Item 11122" in the options): asked for, and shown when it arrives (GET_ITEM_INFO_RECEIVED)
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
    return L("ITEM_N", itemID)
end

-- True when the item has a "Use:" effect.
local function ItemHasUse(itemID)
    if not itemID then return false end
    local getItemSpell = (C_Item and C_Item.GetItemSpell) or _G.GetItemSpell
    if getItemSpell ~= nil and getItemSpell(itemID) ~= nil then return true end
    -- Right after logging in the item may not be loaded yet: ask for it (GET_ITEM_INFO_RECEIVED checks again).
    if not GetItemInfo(itemID) then RequestItemData(itemID) end
    return false
end

-- Bag items whose equip location passes fits(equipLocation).
local function GetBagItems(fits)
    local items = {}
    local seen = {}
    local numBags = NUM_BAG_SLOTS or 4

    for bag = 0, numBags do
        local slots = GetBagSlotCount(bag)
        for slot = 1, slots do
            local itemID = GetBagItemID(bag, slot)
            -- Where it is worn comes without loading the item: only the ones that fit are read (and loaded).
            if itemID and fits(GetItemEquipLocation(itemID)) then
                local name, link, quality, _, _, _, _, _, _, icon = GetItemInfo(itemID)
                if not name then RequestItemData(itemID) end
                do
                    local key = tostring(itemID) .. ":" .. tostring(bag) .. ":" .. tostring(slot)
                    if not seen[key] then
                        seen[key] = true
                        local bagIcon = GetBagItemIcon(bag, slot)
                        items[#items + 1] = {
                            id = itemID,
                            name = name or L("ITEM_N", itemID),
                            link = link or GetBagItemLink(bag, slot),
                            icon = icon or bagIcon or "Interface\\Icons\\INV_Misc_QuestionMark",
                            quality = quality,
                            bag = bag,
                            bagSlot = slot,
                            equippedSlot = nil,
                            isTargetSlot = false,
                        }
                    end
                end
            end
        end
    end

    table.sort(items, function(a, b)
        local aName = a.name or ""
        local bName = b.name or ""
        if aName ~= bName then
            return aName < bName
        end
        return (a.id or 0) < (b.id or 0)
    end)

    return items
end

local function GetBagTrinkets()
    return GetBagItems(function(equipLocation) return equipLocation == "INVTYPE_TRINKET" end)
end

-- List entry for the item equipped in slotID.
local function EquippedEntry(itemID, slotID, targetSlotID)
    local name, link, quality, _, _, _, _, _, _, icon = GetItemInfo(itemID)
    if not name then RequestItemData(itemID) end
    return {
        id = itemID,
        name = name or L("ITEM_N", itemID),
        link = link or GetInventoryItemLink("player", slotID),
        icon = icon or GetInventoryItemTexture("player", slotID)
            or "Interface\\Icons\\INV_Misc_QuestionMark",
        quality = quality,
        equippedSlot = slotID,
        equippedSlotLabel = SlotLabel(slotID),
        isTargetSlot = (slotID == targetSlotID),
    }
end

-- The item already in the slot first, then by name.
local function SortForSlot(items)
    table.sort(items, function(a, b)
        local aTarget = (a.isTargetSlot == true)
        local bTarget = (b.isTargetSlot == true)
        if aTarget ~= bTarget then
            return aTarget
        end
        local aName = a.name or ""
        local bName = b.name or ""
        if aName ~= bName then
            return aName < bName
        end
        return (a.id or 0) < (b.id or 0)
    end)
    return items
end

-- "Keep places" order (TrinketMenuDB.listOrder == "keep"): each list remembers where its items sit
-- (TrinketMenuDB.listPlaces[key] = { itemID, ... }). New items go at the end, and a swap puts the item you take
-- off where the one you put on was (like the classic TrinketMenu), so the icons do not move under the mouse
-- between two quick swaps.
local LIST_PLACES_MAX = 120

local function KeepsPlaces()
    return TrinketMenuDB ~= nil and TrinketMenuDB.listOrder == "keep"
end

local function ListKey(slotID)
    if IsTrinketSlot(slotID) then return "trinket" end
    return "gear" .. tostring(slotID)
end

local function PlaceItems(items, key)
    if not KeepsPlaces() then return items end
    TrinketMenuDB.listPlaces = TrinketMenuDB.listPlaces or {}
    local places = TrinketMenuDB.listPlaces[key] or {}
    local present = {}
    for _, item in ipairs(items) do present[item.id] = true end
    -- Items you no longer carry are forgotten only once the list grows long (one away in the bank keeps its place).
    if #places > LIST_PLACES_MAX then
        local kept = {}
        for _, id in ipairs(places) do
            if present[id] then kept[#kept + 1] = id end
        end
        places = kept
    end
    TrinketMenuDB.listPlaces[key] = places
    local index = {}
    for position, id in ipairs(places) do
        if index[id] == nil then index[id] = position end
    end
    for order, item in ipairs(items) do
        item.listPlace = order
        if index[item.id] == nil then
            places[#places + 1] = item.id -- new: at the end, in the order it came (by name)
            index[item.id] = #places
        end
    end
    table.sort(items, function(a, b)
        local placeA, placeB = index[a.id], index[b.id]
        if placeA ~= placeB then return placeA < placeB end
        return a.listPlace < b.listPlace -- two of the same item
    end)
    return items
end

local function GetAvailableTrinkets(targetSlotID)
    local items = GetBagTrinkets()
    local seen = {}
    for _, item in ipairs(items) do
        seen[item.id] = true
    end

    for _, slotInfo in ipairs(EQUIPMENT_SLOTS) do
        local itemID = GetInventoryItemID("player", slotInfo.id)
        if itemID and not seen[itemID] then
            items[#items + 1] = EquippedEntry(itemID, slotInfo.id, targetSlotID)
            seen[itemID] = true
        end
    end
    return SortForSlot(items)
end

-- What a slot's list offers: what fits there, plus two-handed weapons in the off hand's list (a two-hander
-- takes both hands, so picking one there is how you swap weapon and shield for it).
local function ItemListedForSlot(equipLocation, slotID)
    return ItemFitsSlot(equipLocation, slotID) or (slotID == 17 and equipLocation == "INVTYPE_2HWEAPON")
end

-- The slot an item really goes in when picked from slotID's list: two-handers always go in the main hand.
local function EquipSlotFor(item, slotID)
    if slotID == 17 and item and GetItemEquipLocation(item.id) == "INVTYPE_2HWEAPON" then
        return 16
    end
    return slotID
end

-- Items for a usable-gear slot: every bag item that fits it (with or without a Use: effect, so you can
-- swap back to your normal piece), the item in that slot, and the one in its pair slot (rings, weapons).
local function GetAvailableGear(targetSlotID)
    local items = GetBagItems(function(equipLocation) return ItemListedForSlot(equipLocation, targetSlotID) end)
    for _, slotID in ipairs(GEAR_SLOTS) do
        local itemID = GetInventoryItemID("player", slotID)
        if itemID and (slotID == targetSlotID or ItemListedForSlot(GetItemEquipLocation(itemID), targetSlotID)) then
            items[#items + 1] = EquippedEntry(itemID, slotID, targetSlotID)
        end
    end
    if targetSlotID == 17 then
        for _, item in ipairs(items) do
            item.twoHanded = GetItemEquipLocation(item.id) == "INVTYPE_2HWEAPON"
        end
    end
    return SortForSlot(items)
end

-- Gear slots worth a button: the equipped item, or an item in the bags that fits there, has a Use: effect.
-- Slots marked "Always" (TrinketMenuDB.gearAlways) get one even with no such item, to swap things like two helmets.
-- Slots turned off in the options (TrinketMenuDB.gearHidden) are left out unless includeHidden.
local function GetUsableGearSlots(includeHidden)
    local usable = {}
    local always = (TrinketMenuDB and TrinketMenuDB.gearAlways) or {}
    for _, slotID in ipairs(GEAR_SLOTS) do
        if always[slotID] or ItemHasUse(GetInventoryItemID("player", slotID)) then usable[slotID] = true end
    end
    local bagItems = GetBagItems(function(equipLocation) return EQUIP_LOC_SLOTS[equipLocation] ~= nil end)
    for _, item in ipairs(bagItems) do
        if ItemHasUse(item.id) then
            local equipLocation = GetItemEquipLocation(item.id)
            for _, slotID in ipairs(GEAR_SLOTS) do
                if ItemFitsSlot(equipLocation, slotID) then usable[slotID] = true end
            end
        end
    end
    -- Weapons come as a pair: with either hand on the bar, both are, so any weapon set can be put on.
    if usable[16] or usable[17] then
        usable[16], usable[17] = true, true
    end
    local hidden = (not includeHidden and TrinketMenuDB and TrinketMenuDB.gearHidden) or {}
    local slots = {}
    for _, slotID in ipairs(GEAR_SLOTS) do
        if usable[slotID] and not hidden[slotID] then slots[#slots + 1] = slotID end
    end
    return slots
end

local function GetItemCooldownInfo(itemID)
    if C_Item and C_Item.GetItemCooldown then
        return C_Item.GetItemCooldown(itemID)
    elseif GetItemCooldown then
        return GetItemCooldown(itemID)
    end
end

-- WoW Forever runs Midnight's addon restrictions: some combat APIs can return "secret" values that
-- addon code may store but not compare or do math with (that raises a Lua error). Item cooldowns are
-- plain values on the launch client; if one ever arrives secret it is treated as unknown instead.
local issecretvalue = _G.issecretvalue
local function IsSecret(value)
    return issecretvalue ~= nil and issecretvalue(value) == true
end

-- Seconds left on a cooldown (0 when ready or only on the global cooldown), nil when it is secret.
-- Shortest cooldown that gets the "ready" alert (seconds). Shots and wands lock items for about as long as the shot.
local READY_MIN_COOLDOWN = 5
-- Seconds the rotation waits after the game refuses a swap (stunned, for example).
local SWAP_REFUSED_WAIT = 3
-- Weapons, shields and ranged weapons can change in combat, but only through a secure macro (see the combat lists).
local COMBAT_SWAP_SLOTS = { [16] = true, [17] = true, [18] = true }
-- Items in a slot's combat list.
local COMBAT_LIST_SIZE = 8
-- Checks (twice a second) a waiting swap is tried before giving up.
local QUEUED_SWAP_TRIES = 20
-- Seconds a slot keeps showing the item on its way if the game never confirms the swap.
local SWAP_SENT_WAIT = 3

local function GetCooldownRemaining(start, duration)
    if IsSecret(start) or IsSecret(duration) then return nil end
    if start and duration and duration > 1.5 and start > 0 then
        return start + duration - GetTime()
    end
    return 0
end

local addon = CreateFrame("Frame", "ForeverTrinketMenuEventFrame", UIParent)

-- 1.9.2: the rotation also runs for the two rings (quiet_harbor84: rings with a Use: effect, like Mark of the
-- Dragon Lord, swapped once their buff is over). Same rules as the trinkets, each pair on its own.
-- (Addon fields and methods: the main chunk is at Lua's 200 locals limit.)
addon.ROTATION_PAIRS = { { 13, 14 }, { 11, 12 } }
addon.ROTATION_SLOTS = { 13, 14, 11, 12 }

function addon:IsRotationSlot(slotID)
    return slotID == 13 or slotID == 14 or slotID == 11 or slotID == 12
end

function addon:IsRingSlot(slotID)
    return slotID == 11 or slotID == 12
end

-- The rings' rotation is switched on with its own box in the Auto-queue tab (off by default): until then only the
-- trinkets have one, and the tab shows only their two buttons, as before.
function addon:RingRotationOn()
    return TrinketMenuDB ~= nil and TrinketMenuDB.ringRotation == true
end

function addon:SetRingRotation(on, quiet)
    TrinketMenuDB.ringRotation = on and true or nil
    if not quiet then Print(L(on and "RING_ROTATION_ON" or "RING_ROTATION_OFF"), true) end
    local o = self.options
    if o and not on and self:IsRingSlot(o.selectedQueueSlot) then o.selectedQueueSlot = 13 end
    self:UpdateOptionsText()
    self:RefreshQueuePanel()
    if on then self:CheckAutoQueue(true) end
end

-- The slot buttons at the top of the Auto-queue tab: Trinket 1 and 2, and Ring 1 and 2 when the rings are on.
function addon:LayoutQueueSlotButtons()
    local o = self.options
    if not (o and o.queueSlotButtons) then return end
    local rings = self:RingRotationOn()
    local count = rings and 4 or 2
    local gap = rings and 6 or 14
    local width = math.floor(((tonumber(o:GetWidth()) or 500) - 36 - (count - 1) * gap) / count)
    local previous
    for _, slotID in ipairs(self.ROTATION_SLOTS) do
        local button = o.queueSlotButtons[slotID]
        if self:IsRingSlot(slotID) and not rings then
            button:Hide()
        else
            button:ClearAllPoints()
            button:SetSize(width, 24)
            if previous then
                button:SetPoint("LEFT", previous, "RIGHT", gap, 0)
            else
                button:SetPoint("TOPLEFT", o.panelQueue, "TOPLEFT", 18, -4)
            end
            button:Show()
            previous = button
        end
    end
end

function addon:RotationPartner(slotID)
    if slotID == 13 then return 14 elseif slotID == 14 then return 13 end
    if slotID == 11 then return 12 elseif slotID == 12 then return 11 end
end

-- The bag items the rotation of this slot can put on.
function addon:BagItemsForRotation(slotID)
    if self:IsRingSlot(slotID) then
        return GetBagItems(function(equipLocation) return equipLocation == "INVTYPE_FINGER" end)
    end
    return GetBagTrinkets()
end

-- What the Auto-queue tab lists for a slot: the bag items and what the pair of slots wears.
function addon:QueueCandidates(slotID)
    if not self:IsRingSlot(slotID) then return GetAvailableTrinkets(slotID) end
    local items = self:BagItemsForRotation(slotID)
    local seen = {}
    for _, item in ipairs(items) do seen[item.id] = true end
    for _, worn in ipairs({ 11, 12 }) do
        local itemID = GetInventoryItemID("player", worn)
        if itemID and not seen[itemID] then
            items[#items + 1] = EquippedEntry(itemID, worn, slotID)
            seen[itemID] = true
        end
    end
    return SortForSlot(items)
end

addon:RegisterEvent("PLAYER_LOGIN")
addon:RegisterEvent("BAG_UPDATE")
addon:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
addon:RegisterEvent("PLAYER_REGEN_DISABLED")
addon:RegisterEvent("GET_ITEM_INFO_RECEIVED")
addon:RegisterEvent("PLAYER_REGEN_ENABLED")
addon:RegisterEvent("SPELL_UPDATE_COOLDOWN")
addon:RegisterEvent("BAG_UPDATE_COOLDOWN")
addon:RegisterEvent("UPDATE_BINDINGS")
addon:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
addon:RegisterEvent("ACTIONBAR_PAGE_CHANGED")
addon:RegisterEvent("UPDATE_MACROS")
addon:RegisterEvent("MODIFIER_STATE_CHANGED")
addon:RegisterEvent("WORLD_CURSOR_TOOLTIP_UPDATE")
pcall(addon.RegisterEvent, addon, "PLAYER_SOFT_INTERACT_CHANGED") -- the node next to you (gathering gear "when close")
addon:RegisterEvent("TRADE_SKILL_SHOW")
addon:RegisterEvent("TRADE_SKILL_CLOSE")
-- (1.9.4) riding into or out of a desert: the biome mount trinkets are looked at again
addon:RegisterEvent("ZONE_CHANGED_NEW_AREA")
addon:RegisterEvent("ZONE_CHANGED")
-- The game's equipment manager: a set put on brings its own trinket queues.
pcall(addon.RegisterEvent, addon, "EQUIPMENT_SWAP_FINISHED")
pcall(addon.RegisterEvent, addon, "EQUIPMENT_SETS_CHANGED")
-- The end of your cast: a swap waiting for it goes on right away.
for _, castEvent in ipairs({ "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTED" }) do
    if addon.RegisterUnitEvent then
        addon:RegisterUnitEvent(castEvent, "player")
    else
        addon:RegisterEvent(castEvent)
    end
end

function addon:FillTooltip(tooltip)
    tooltip:AddLine("|cFFFFD100Forever " .. L("NAME") .. "|r")
    tooltip:AddLine(L("MINIMAP_LEFT"), 0.85, 0.85, 0.85, true)
    tooltip:AddLine(L("MINIMAP_RIGHT"), 0.85, 0.85, 0.85, true)
    tooltip:AddLine(L("MINIMAP_SHIFT"), 0.85, 0.85, 0.85, true)
end

function addon:MinimapClick(mouseButton)
    if IsShiftKeyDown() then
        TrinketMenuDB.locked = not (TrinketMenuDB.locked and true or false)
        Print(TrinketMenuDB.locked and L("LOCKED") or L("UNLOCKED"))
        self:UpdateLockAppearance()
        self:UpdateOptionsText()
        return
    end
    if mouseButton == "RightButton" then
        self:ToggleOptions()
    else
        self:Toggle()
    end
end

-- (1.9.4) The minimap button has a name of its own: with the old "TrinketMenu" another addon using that name (the
-- original TrinketMenu) took the button over and showed it again whatever the option said (AppleTomato). The saved
-- place (TrinketMenuDB.minimap) is the same.
addon.MINIMAP_NAME = "ForeverTrinketMenu"

-- Whoever shows the button (a minimap button collector, another addon): with "Hide the minimap button" ticked it
-- goes away again at once.
function addon:GuardMinimapButton(button)
    if type(button) ~= "table" or button.ftmGuarded or not button.HookScript then return end
    button.ftmGuarded = true
    button:HookScript("OnShow", function(shown)
        if TrinketMenuDB and TrinketMenuDB.hideMinimapButton then shown:Hide() end
    end)
end

function addon:CreateMinimapButton()
    if self.minimapButton then return end
    local NAME = self.MINIMAP_NAME

    local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
    local LDBIcon = LibStub and LibStub("LibDBIcon-1.0", true)
    if LDB and LDBIcon then
        TrinketMenuDB.minimap = TrinketMenuDB.minimap or {}
        local object = LDB:GetDataObjectByName(NAME) or LDB:NewDataObject(NAME, {
            type = "launcher",
            text = "Trinket Menu",
            icon = "Interface\\Icons\\INV_Jewelry_Talisman_01",
            OnClick = function(_, mouseButton) addon:MinimapClick(mouseButton) end,
            OnTooltipShow = function(tooltip) addon:FillTooltip(tooltip) end,
        })
        if not LDBIcon:IsRegistered(NAME) then
            LDBIcon:Register(NAME, object, TrinketMenuDB.minimap)
        end
        self.minimapButton = LDBIcon:GetMinimapButton(NAME) or true
        self:GuardMinimapButton(self.minimapButton)
        return
    end

    local button = CreateFrame("Button", "LibDBIcon10_" .. NAME, Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("HIGH")
    button:SetFrameLevel(21)
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local overlay = button:CreateTexture(nil, "OVERLAY")
    overlay:SetSize(53, 53)
    overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    overlay:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)

    local icon = button:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", button, "CENTER", 0, 1)
    icon:SetTexture("Interface\\Icons\\INV_Jewelry_Talisman_01")

    -- Free 360-degree positioning and dragging
    local function UpdateMinimapPosition()
        local angle = TrinketMenuDB.minimapPos or 220
        local radius = (math.min(Minimap:GetWidth(), Minimap:GetHeight()) / 2) + 5
        local rad = math.rad(angle)
        local x = math.cos(rad) * radius
        local y = math.sin(rad) * radius
        button:ClearAllPoints()
        button:SetPoint("CENTER", Minimap, "CENTER", x, y)
    end

    local isDragging = false
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function(self)
        isDragging = true
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = UIParent:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            local angle = math.deg(math.atan2(cy - my, cx - mx))
            if angle < 0 then angle = angle + 360 end
            TrinketMenuDB.minimapPos = angle
            UpdateMinimapPosition()
        end)
    end)
    button:SetScript("OnDragStop", function(self)
        isDragging = false
        self:SetScript("OnUpdate", nil)
    end)

    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnClick", function(_, mouseButton)
        if isDragging then return end
        addon:MinimapClick(mouseButton)
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        addon:FillTooltip(GameTooltip)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)

    UpdateMinimapPosition()
    if Minimap.HookScript then
        Minimap:HookScript("OnSizeChanged", UpdateMinimapPosition)
    end
    button:Show()
    self.minimapButton = button
    self:GuardMinimapButton(button)
end

-- Show or hide the minimap button according to the saved option.
function addon:ApplyMinimapVisibility()
    pcall(function()
        local hide = TrinketMenuDB and TrinketMenuDB.hideMinimapButton and true or false
        local LDBIcon = LibStub and LibStub("LibDBIcon-1.0", true)
        if LDBIcon and LDBIcon.IsRegistered and LDBIcon:IsRegistered(addon.MINIMAP_NAME) then
            TrinketMenuDB.minimap = TrinketMenuDB.minimap or {}
            TrinketMenuDB.minimap.hide = hide
            if hide then LDBIcon:Hide(addon.MINIMAP_NAME) else LDBIcon:Show(addon.MINIMAP_NAME) end
        elseif type(self.minimapButton) == "table" then
            if hide then self.minimapButton:Hide() else self.minimapButton:Show() end
        end
    end)
end

local TOOLTIP_BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}
-- Thin border for the lists: the same tooltip border at half the size.
local THIN_BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 8, edgeSize = 8,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
}
local function ClearFrameBackdrop(f)
    if not f then return end
    f:SetBackdrop(nil)
    if f.SetBackdropColor then f:SetBackdropColor(0, 0, 0, 0) end
    if f.SetBackdropBorderColor then f:SetBackdropBorderColor(0, 0, 0, 0) end
    if f.TopEdge then f.TopEdge:Hide() end
    if f.BottomEdge then f.BottomEdge:Hide() end
    if f.LeftEdge then f.LeftEdge:Hide() end
    if f.RightEdge then f.RightEdge:Hide() end
    if f.TopLeftCorner then f.TopLeftCorner:Hide() end
    if f.TopRightCorner then f.TopRightCorner:Hide() end
    if f.BottomLeftCorner then f.BottomLeftCorner:Hide() end
    if f.BottomRightCorner then f.BottomRightCorner:Hide() end
    if f.Center then f.Center:Hide() end
end

-- "Flat" skin: thin 1px borders and cropped icons, in the style of ElvUI-like interfaces.
local FLAT_TEXTURE = "Interface\\Buttons\\WHITE8x8"
local FLAT_BACKDROP = {
    bgFile = FLAT_TEXTURE,
    edgeFile = FLAT_TEXTURE,
    edgeSize = 1,
    insets = { left = 0, right = 0, top = 0, bottom = 0 },
}
local SKINS = { "classic", "flat", "dark", "game" }
local VALID_SKIN = { classic = true, flat = true, dark = true, game = true }

-- "game" = "Blizzard" skin (1.9.6, mad_ritchie41): the frame of the game's own action buttons (rounded icon, the game's
-- border and pressed/hover art), so the bars match the default action bars. Off unless chosen. (No new locals here:
-- the main chunk is at Lua's limit of 200; the code is inside SkinItemButton.)

local function IsFlatSkin()
    return TrinketMenuDB ~= nil and TrinketMenuDB.skin == "flat"
end

-- "Dark" skin: the classic look with its borders darkened, to match dark interface addons.
local DARK_TINT = 0.25
local function IsDarkSkin()
    return TrinketMenuDB ~= nil and TrinketMenuDB.skin == "dark"
end

-- Item tooltips (bar and list) can be turned off; holding Shift while hovering still shows them.
local function TooltipsHidden()
    return TrinketMenuDB ~= nil and TrinketMenuDB.hideTooltips == true
        and not (IsShiftKeyDown and IsShiftKeyDown())
end

-- The lists' border: "normal", "thin" or "none" (hideMenuBorder, kept from older versions).
local MENU_BORDERS = { "normal", "thin", "none" }
local VALID_MENU_BORDER = { normal = true, thin = true, none = true }
local function MenuBorder()
    if not TrinketMenuDB then return "normal" end
    if TrinketMenuDB.hideMenuBorder then return "none" end
    return TrinketMenuDB.menuBorder == "thin" and "thin" or "normal"
end

-- The same for the bars (trinket bar and usable gear bar): hideFrameBorder is "none".
local function BarBorder()
    if not TrinketMenuDB then return "normal" end
    if TrinketMenuDB.hideFrameBorder then return "none" end
    return TrinketMenuDB.barBorder == "thin" and "thin" or "normal"
end

local function ApplyTooltipBackdrop(f, thin)
    if not f then return end
    if IsFlatSkin() then
        f:SetBackdrop(FLAT_BACKDROP)
        f:SetBackdropColor(0.062, 0.070, 0.082, 0.95) -- CludesUI: the house panel fill
        f:SetBackdropBorderColor(0, 0, 0, 1)
    else
        local tint = IsDarkSkin() and DARK_TINT or 1
        f:SetBackdrop(thin and THIN_BACKDROP or TOOLTIP_BACKDROP)
        f:SetBackdropColor(0, 0, 0, 0.9)
        f:SetBackdropBorderColor(tint, tint, tint, 1)
    end
    if f.TopEdge then f.TopEdge:Show() end
    if f.BottomEdge then f.BottomEdge:Show() end
    if f.LeftEdge then f.LeftEdge:Show() end
    if f.RightEdge then f.RightEdge:Show() end
    if f.TopLeftCorner then f.TopLeftCorner:Show() end
    if f.TopRightCorner then f.TopRightCorner:Show() end
    if f.BottomLeftCorner then f.BottomLeftCorner:Show() end
    if f.BottomRightCorner then f.BottomRightCorner:Show() end
    if f.Center then f.Center:Show() end
end

local EMPTY_ICON = "Interface\\Icons\\INV_Jewelry_Talisman_01"
local BUTTON_SIZE = 36

local function FormatTime(seconds)
    if seconds >= 600 then
        return math.ceil(seconds / 60) .. "m"
    elseif seconds >= 60 then
        return string.format("%d:%02d", math.floor(seconds / 60), math.floor(seconds % 60))
    end
    return tostring(math.ceil(seconds))
end

-- Switches a button between the classic look (action-button frame), the flat one (1px black border) and the game's.
local function SkinItemButton(button)
    local isGame = TrinketMenuDB ~= nil and TrinketMenuDB.skin == "game"
    -- The frame art: the old action-button frame (classic, dark, flat) or the game's current one. Redone on change only.
    if (button.ftmGameArt or false) ~= isGame then
        button.ftmGameArt = isGame
        if isGame and button.SetNormalAtlas then
            button:SetNormalAtlas("UI-HUD-ActionBar-IconFrame")
            button:SetPushedAtlas("UI-HUD-ActionBar-IconFrame-Down")
            button:SetHighlightAtlas("UI-HUD-ActionBar-IconFrame-Mouseover", "ADD")
            -- the game's art is 46 x 45 on a 45 x 45 button
            for _, texture in ipairs({ button:GetNormalTexture(), button:GetPushedTexture(), button:GetHighlightTexture() }) do
                texture:ClearAllPoints()
                texture:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
                texture:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 1, 0)
            end
            -- The mask that rounds the icon's corners. Its picture has a transparent margin: the game puts it at its
            -- own size, centred on a 45 px icon (stretched over the icon it shrank the icon, seen in game 30-11), so
            -- here it gets that size scaled to this button. Without a size from the game, no mask (the frame
            -- covers the corners anyway).
            if button.CreateMaskTexture and button.icon.AddMaskTexture then
                if not button.gameMask then
                    local mask = button:CreateMaskTexture()
                    mask:SetAtlas("UI-HUD-ActionBar-IconFrame-Mask", true)
                    local w, h = mask:GetSize()
                    if type(w) == "number" and type(h) == "number" and w >= 40 and h >= 40 then
                        local k = BUTTON_SIZE / 45
                        mask:ClearAllPoints()
                        mask:SetPoint("CENTER", button.icon, "CENTER", 0, 0)
                        mask:SetSize(w * k, h * k)
                        button.gameMask = mask
                    else
                        mask:Hide()
                        button.gameMask = false
                    end
                end
                if button.gameMask then button.icon:AddMaskTexture(button.gameMask) end
            end
            -- the swipe stays inside the rounded frame, as on the game's buttons
            button.cooldown:ClearAllPoints()
            button.cooldown:SetPoint("TOPLEFT", button, "TOPLEFT", 3, -3)
            button.cooldown:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -3, 3)
        else
            button.ftmGameArt = false
            button:SetNormalTexture("Interface\\Buttons\\UI-Quickslot2")
            local art = button:GetNormalTexture()
            art:ClearAllPoints()
            art:SetPoint("TOPLEFT", button, "TOPLEFT", -15, 15)
            art:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 15, -15)
            button:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
            button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
            for _, texture in ipairs({ button:GetPushedTexture(), button:GetHighlightTexture() }) do
                texture:ClearAllPoints()
                texture:SetAllPoints(button)
            end
            if button.gameMask and button.icon.RemoveMaskTexture then button.icon:RemoveMaskTexture(button.gameMask) end
            button.cooldown:ClearAllPoints()
            button.cooldown:SetAllPoints(button)
        end
    end
    local normal = button:GetNormalTexture()
    if IsFlatSkin() then
        button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        if normal then normal:SetAlpha(0) end
        button.flatBorder:Show()
    elseif isGame then
        button.icon:SetTexCoord(0, 1, 0, 1)
        if normal then
            normal:SetAlpha(1)
            normal:SetVertexColor(1, 1, 1)
        end
        local pushed = button.GetPushedTexture and button:GetPushedTexture()
        if pushed then pushed:SetVertexColor(1, 1, 1) end
        button.flatBorder:Hide()
    else
        button.icon:SetTexCoord(0, 1, 0, 1)
        local tint = IsDarkSkin() and DARK_TINT or 1
        if normal then
            normal:SetAlpha(1)
            normal:SetVertexColor(tint, tint, tint)
        end
        local pushed = button.GetPushedTexture and button:GetPushedTexture()
        if pushed then pushed:SetVertexColor(tint, tint, tint) end
        button.flatBorder:Hide()
    end
    addon:StyleButtonText(button)
end

local function CreateItemButton(name, parent, template)
    local button = CreateFrame("Button", name, parent, template)
    button:SetSize(BUTTON_SIZE, BUTTON_SIZE)

    -- Flat skin border: a black square 1px larger than the icon, drawn behind it.
    button.flatBorder = button:CreateTexture(nil, "BACKGROUND", nil, -8)
    button.flatBorder:SetPoint("TOPLEFT", button, "TOPLEFT", -1, 1)
    button.flatBorder:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 1, -1)
    button.flatBorder:SetColorTexture(0, 0, 0, 1)

    button.icon = button:CreateTexture(nil, "BACKGROUND")
    button.icon:SetAllPoints(button)
    button.icon:SetTexture(EMPTY_ICON)

    button:SetNormalTexture("Interface\\Buttons\\UI-Quickslot2")
    local normal = button:GetNormalTexture()
    normal:ClearAllPoints()
    normal:SetPoint("TOPLEFT", button, "TOPLEFT", -15, 15)
    normal:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 15, -15)
    button:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

    button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    button.cooldown:SetAllPoints(button)
    if button.cooldown.SetHideCountdownNumbers then
        button.cooldown:SetHideCountdownNumbers(true)
    end

    local overlay = CreateFrame("Frame", nil, button)
    overlay:SetAllPoints(button)
    overlay:SetFrameLevel(button.cooldown:GetFrameLevel() + 1)
    button.timeText = overlay:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    button.timeText:SetPoint("CENTER", button, "CENTER", 0, 0)
    button.timeText:SetTextColor(1, 0.9, 0.2)

    -- Waiting swap: the item that will go on, small in the top left corner, until it is really on.
    local badgeSize = math.floor(BUTTON_SIZE * 0.45)
    local badgeFrame = overlay:CreateTexture(nil, "OVERLAY", nil, 1)
    badgeFrame:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
    badgeFrame:SetSize(badgeSize + 2, badgeSize + 2)
    badgeFrame:SetColorTexture(1, 0.75, 0, 1)
    badgeFrame:Hide()
    local badgeIcon = overlay:CreateTexture(nil, "OVERLAY", nil, 2)
    badgeIcon:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
    badgeIcon:SetSize(badgeSize, badgeSize)
    badgeIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    badgeIcon:Hide()
    button.queueBorder = {
        SetIcon = function(_, icon) badgeIcon:SetTexture(icon) end,
        Show = function() badgeFrame:Show(); badgeIcon:Show() end,
        Hide = function() badgeFrame:Hide(); badgeIcon:Hide() end,
        IsShown = function() return badgeIcon:IsShown() end,
    }

    -- Ready cooldown flash effect
    button.flashTex = overlay:CreateTexture(nil, "OVERLAY")
    button.flashTex:SetAllPoints(button)
    button.flashTex:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    button.flashTex:SetBlendMode("ADD")
    button.flashTex:Hide()

    -- Auto-queue rank indicator badge (1, 2, 3...)
    button.rankText = overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.rankText:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -2)
    button.rankText:SetTextColor(1.0, 0.85, 0.0)
    button.rankText:Hide()

    SkinItemButton(button)
    return button
end

local function UpdateButtonCooldown(button, start, duration)
    if IsSecret(start) or IsSecret(duration) then
        -- Addon code can't read or draw a secret cooldown: leave the button without a timer.
        button.cooldown:SetCooldown(0, 0)
        button.timeText:SetText("")
        return
    end
    if start and duration and duration > 1.5 and start > 0 then
        button.cooldown:SetCooldown(start, duration)
        local remaining = start + duration - GetTime()
        if remaining > 0 and not (TrinketMenuDB and TrinketMenuDB.hideCooldownText) then
            button.timeText:SetText(FormatTime(remaining))
            button.timeText:SetTextColor(addon:TextColorFor(remaining))
            return
        end
    else
        button.cooldown:SetCooldown(0, 0)
    end
    button.timeText:SetText("")
end

-- The lists (the one that opens from the bar, the pinned one and the weapon lists in combat) can have a size of
-- their own; without one they follow the bar.
function addon:ListScale()
    return (TrinketMenuDB and (TrinketMenuDB.listScale or TrinketMenuDB.scale)) or 1.0
end

function addon:SetListScale(value)
    if value ~= nil then value = math.floor(math.min(2.0, math.max(0.5, value)) * 10 + 0.5) / 10 end
    TrinketMenuDB.listScale = value
    self:ApplyScale()
    self:UpdateOptionsText()
end

function addon:ApplyScale()
    local scale = TrinketMenuDB and TrinketMenuDB.scale or 1.0
    local listScale = self:ListScale()
    if self.itemMenu then self.itemMenu:SetScale(listScale) end
    if self.pinned then self.pinned:SetScale(listScale) end
    -- The weapon lists sit on the gear bar's buttons, so their own scale is relative to the bar. They are secure:
    -- only out of combat (they are set up again before every fight).
    if not (InCombatLockdown and InCombatLockdown()) then
        for _, list in pairs(self.combatLists or {}) do list:SetScale(listScale / scale) end
    end
    for _, frame in ipairs({ self.window, self.gearFrame }) do
        if frame:GetScale() ~= scale then
            -- The bars hold secure buttons: the client blocks SetScale on them in combat.
            if InCombatLockdown and InCombatLockdown() then
                if not self.layoutPending then Print(L("ERR_COMBAT_LAYOUT")) end
                self.layoutPending = true
            else
                frame:SetScale(scale)
            end
        end
    end
end

-- Calls fn(slotID, button) for every slot button: the trinkets and, once created, the usable gear bar.
function addon:ForEachSlotButton(fn)
    for slotID, button in pairs(self.slotButtons or {}) do fn(slotID, button) end
    if self.gearFrame then
        for slotID, button in pairs(self.gearFrame.buttons) do fn(slotID, button) end
    end
end

function addon:UpdateLockAppearance()
    if not self.window then return end

    local isLocked = TrinketMenuDB and TrinketMenuDB.locked and true or false
    local hideFrame = TrinketMenuDB and TrinketMenuDB.hideFrameBorder and true or false
    local hideMenuBorder = TrinketMenuDB and TrinketMenuDB.hideMenuBorder and true or false

    for _, frame in ipairs({ self.window, self.gearFrame }) do
        if hideFrame then
            ClearFrameBackdrop(frame)
        else
            ApplyTooltipBackdrop(frame, BarBorder() == "thin")
        end
        frame:EnableMouse(not isLocked)
    end

    local menu = self.itemMenu
    if menu and menu:IsShown() then
        if hideMenuBorder then
            ClearFrameBackdrop(menu)
        else
            ApplyTooltipBackdrop(menu, MenuBorder() == "thin")
        end
    end
end

function addon:UpdateQueueIndicators()
    self:ForEachSlotButton(function(slotID, slotButton)
        slotButton.icon:SetTexture(self:ShownSlotTexture(slotID))
        local waitingIcon = self:WaitingSlotIcon(slotID)
        if waitingIcon then
            slotButton.queueBorder:SetIcon(waitingIcon)
            slotButton.queueBorder:Show()
        else
            slotButton.queueBorder:Hide()
        end
    end)
end

-- ============================================================
-- AUTO-QUEUE (Automatic rotation queue)
-- ============================================================
function addon:GetAutoQueueRank(slotID, itemID)
    if not TrinketMenuDB or not TrinketMenuDB.autoQueue then return nil end
    local list = TrinketMenuDB.autoQueue[slotID]
    if not list then return nil end
    for rank, id in ipairs(list) do
        if id == itemID then return rank end
    end
    return nil
end

function addon:ToggleAutoQueueItem(slotID, item)
    TrinketMenuDB.autoQueue = TrinketMenuDB.autoQueue or {}
    TrinketMenuDB.autoQueue[slotID] = TrinketMenuDB.autoQueue[slotID] or {}
    local list = TrinketMenuDB.autoQueue[slotID]

    local existingRank = self:GetAutoQueueRank(slotID, item.id)
    if existingRank then
        table.remove(list, existingRank)
        Print(L("QUEUE_REMOVED", item.name))
    else
        table.insert(list, item.id)
        Print(L("QUEUE_ADDED", item.name, #list))
    end
    self:RefreshItemMenu()
end

-- ============================================================
-- MOUNT TRINKET (optional, off by default)
-- ============================================================
-- Trinkets that make you ride faster, used without having to pick them: Carrot on a Stick, Riding Crop.
local KNOWN_MOUNT_TRINKETS = { 11122, 25653 }
local MOUNT_SLOTS = { 13, 14 }

-- Before 1.8.5 there was one mount trinket ({ id, slot }) and one remembered slot ({ slot, id, mount }); now each
-- trinket slot can have its own: mountTrinkets = { [13] = id, [14] = id }, mountRestore = { [slot] = { id, mount } }.
local function UpgradeMountData()
    local db = TrinketMenuDB
    if not db then return end
    local old = db.mountTrinket
    if old ~= nil then
        db.mountTrinket = nil
        if type(old) == "table" and old.id and not db.mountTrinkets then
            db.mountTrinkets = { [old.slot == 13 and 13 or 14] = old.id }
        end
    end
    local restore = db.mountRestore
    if type(restore) == "table" and restore.slot then
        db.mountRestore = { [restore.slot == 13 and 13 or 14] = { id = restore.id, mount = restore.mount } }
    end
end

-- The mount trinket of each slot, { [13] = id, [14] = id }: the ones picked with Ctrl+click, or else a known one
-- you own (in Trinket 2).
function addon:GetMountTrinkets()
    UpgradeMountData()
    local chosen = TrinketMenuDB and TrinketMenuDB.mountTrinkets
    if chosen and (chosen[13] or chosen[14]) then
        return { [13] = chosen[13], [14] = chosen[14] }
    end
    local owned = {}
    for _, item in ipairs(GetBagTrinkets()) do owned[item.id] = true end
    for _, slotInfo in ipairs(EQUIPMENT_SLOTS) do
        local itemID = GetInventoryItemID("player", slotInfo.id)
        if itemID then owned[itemID] = true end
    end
    local found = {}
    for _, itemID in ipairs(KNOWN_MOUNT_TRINKETS) do
        if owned[itemID] then
            found[14] = itemID
            break
        end
    end
    -- (1.9.4) with "Also biome trinkets": a biome one you own too (The Desert Rose), in the other slot, so both go
    -- on where it works
    for itemID in pairs(TrinketMenuDB and TrinketMenuDB.mountBiome and addon.BIOME_ITEMS or {}) do
        if owned[itemID] then
            if found[14] then found[13] = itemID else found[14] = itemID end
            break
        end
    end
    return found
end

-- ---------- biome trinkets (1.9.4)
-- WoW Forever's area types: The Desert Rose makes you ride faster only in desert areas. As a mount trinket it goes
-- on only there, next to the Carrot, and your own trinket comes back when you ride out (HACKradio, and a player who
-- wanted it on with the Carrot). The zones of each type are the game's own lists (build 1.60.1): open-world zones by
-- their map number (the same in every language), dungeons and raids by their instance number.
addon.BIOME_ITEMS = { [274648] = "desert" } -- The Desert Rose (Zul'Farrak)
addon.BIOMES = {
    desert = {
        -- Durotar, The Barrens, Badlands, Blasted Lands, Thousand Needles, Desolace, Tanaris, Silithus, Orgrimmar
        maps = { [1411] = true, [1413] = true, [1418] = true, [1419] = true, [1441] = true, [1443] = true,
                 [1446] = true, [1451] = true, [1454] = true },
        -- Zul'Farrak, Uldaman, Ruins and Temple of Ahn'Qiraj
        instances = { [209] = true, [70] = true, [509] = true, [531] = true },
    },
}

-- True in an area of that type (the map you are on, or the zone it belongs to).
function addon:InBiome(biome)
    local area = self.BIOMES[biome]
    if not area then return true end
    if GetInstanceInfo then
        local ok, _, instanceType, _, _, _, _, _, instanceID = pcall(GetInstanceInfo)
        -- in a dungeon, raid, battleground or arena: by the instance (in the open world the type is "none")
        local inside = { party = true, raid = true, pvp = true, arena = true, scenario = true }
        if ok and not IsSecret(instanceType) and inside[instanceType] then
            return not IsSecret(instanceID) and area.instances[instanceID] == true
        end
    end
    if not (C_Map and C_Map.GetBestMapForUnit) then return false end
    local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
    if not ok then return false end
    for _ = 1, 8 do
        if IsSecret(mapID) or type(mapID) ~= "number" or mapID <= 0 then return false end
        if area.maps[mapID] then return true end
        local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
        mapID = type(info) == "table" and info.parentMapID or nil
    end
    return false
end

-- A mount trinket that does its job here: one of a biome only in that biome.
function addon:MountTrinketWorksHere(itemID)
    local biome = itemID and self.BIOME_ITEMS[itemID]
    return not biome or self:InBiome(biome)
end

-- The slot this trinket is the mount trinket of, or nil.
function addon:MountSlotOf(itemID, mounts)
    if not itemID then return nil end
    mounts = mounts or self:GetMountTrinkets()
    for _, slotID in ipairs(MOUNT_SLOTS) do
        if mounts[slotID] == itemID then return slotID end
    end
end

-- One mount trinket and its slot (Trinket 2's first), or nil: for code that only needs to know there is one.
function addon:GetMountTrinket()
    local mounts = self:GetMountTrinkets()
    if mounts[14] then return mounts[14], 14 end
    if mounts[13] then return mounts[13], 13 end
end

-- Ctrl+click in a list: this trinket becomes the mount trinket for that slot (again: that slot has none). Each slot
-- has its own, so Carrot on a Stick and a second one can both go on when you mount.
function addon:SetMountTrinket(item, slotID)
    slotID = slotID == 13 and 13 or 14
    UpgradeMountData()
    -- The first pick starts from the one found by itself, so the Carrot stays when you add one in the other slot.
    local chosen = TrinketMenuDB.mountTrinkets or self:GetMountTrinkets()
    TrinketMenuDB.mountTrinkets = chosen
    if chosen[slotID] == item.id then
        chosen[slotID] = nil
        if not (chosen[13] or chosen[14]) then TrinketMenuDB.mountTrinkets = nil end
        Print(L("MOUNT_UNSET", item.name))
    else
        local otherSlot = slotID == 13 and 14 or 13
        if chosen[otherSlot] == item.id then chosen[otherSlot] = nil end -- one trinket can only be in one slot
        chosen[slotID] = item.id
        Print(L("MOUNT_SET", item.name, SlotLabel(slotID)))
        local biome = self.BIOME_ITEMS[item.id]
        if biome then Print(L("MOUNT_BIOME_ONLY", item.name, L("BIOME_" .. biome))) end
        if not TrinketMenuDB.mountSwap then
            TrinketMenuDB.mountSwap = true
            Print(L("MOUNT_ON"))
            self.lastMounted = nil -- already riding: put it on now
        end
    end
    self:RefreshItemMenu()
    self:RefreshQueuePanel()
    self:UpdateOptionsText()
end

function addon:SetMountSwap(enabled)
    TrinketMenuDB.mountSwap = enabled and true or false
    Print(TrinketMenuDB.mountSwap and L("MOUNT_ON") or L("MOUNT_OFF"))
    if TrinketMenuDB.mountSwap then
        self.lastMounted = nil -- already riding: put it on now
        if not self:GetMountTrinket() then Print(L("MOUNT_NONE_HINT")) end
    end
    self:UpdateOptionsText()
end

local function FindBagTrinket(itemID)
    for _, item in ipairs(GetBagTrinkets()) do
        if item.id == itemID then return item end
    end
end

-- Really dead: Feign Death also counts as dead for the game's check, and hunters can swap items during it.
local function PlayerIsDead()
    if not (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then return false end
    return not (UnitIsFeignDeath and UnitIsFeignDeath("player"))
end

-- An item on the cursor or a spell waiting for its target: picking up an item now would get in the way.
local function HandsAreBusy()
    return (CursorHasItem and CursorHasItem()) or (SpellIsTargeting and SpellIsTargeting()) or false
end

-- Casting or channeling anything (mining and fishing too): a swap now would be refused or interrupt it.
local function PlayerIsCasting()
    for _, castInfo in ipairs({ _G.UnitCastingInfo or false, _G.UnitChannelInfo or false }) do
        if castInfo then
            local ok, name = pcall(castInfo, "player")
            if ok and (IsSecret(name) or name ~= nil) then return true end
        end
    end
    return false
end

-- A bag item that binds when equipped and is not bound to you yet. Equipping it makes the game ask first ("will bind
-- it to you"): the swap does not happen until you answer, and the addon used to take that for a refusal and try again
-- for hours. Unknown (old client, data not loaded): false.
local BIND_ON_EQUIP = (_G.LE_ITEM_BIND_ON_EQUIP) or 2
local function WouldBind(item)
    if not item or item.equippedSlot or item.bag == nil or item.bagSlot == nil then return false end
    local bindType = select(14, GetItemInfo(item.id))
    if IsSecret(bindType) or bindType ~= BIND_ON_EQUIP then return false end
    if not (C_Item and C_Item.IsBound and ItemLocation and ItemLocation.CreateFromBagAndSlot) then return false end
    local ok, bound = pcall(function()
        return C_Item.IsBound(ItemLocation:CreateFromBagAndSlot(item.bag, item.bagSlot))
    end)
    return ok and bound == false
end

-- The item you tried to equip is still on the cursor: the game refused the swap. (The one taken off is not a refusal.)
local function CursorHolds(itemID)
    if not GetCursorInfo then return true end
    local kind, cursorID = GetCursorInfo()
    if IsSecret(kind) or IsSecret(cursorID) then return true end
    return kind == "item" and cursorID == itemID
end

-- How many times a mount swap is tried before giving up. Waiting for a cast does not count, and after a refusal
-- the next try waits SWAP_REFUSED_WAIT seconds.
local MOUNT_SWAP_TRIES = 6

-- A swap on this slot is still on its way to the server.
local function SlotIsBusy(slotID)
    return IsInventoryItemLocked ~= nil and IsInventoryItemLocked(slotID) and true or false
end

-- A mount trinket still on after you got off, that you did not put on yourself: the rotation may replace it even
-- though it is not in the queue. (Carrot on a Stick has no "Use:", so it would otherwise stay on for good.)
function addon:IsLeftoverMountTrinket(slotID, itemID)
    if not itemID or not TrinketMenuDB.mountSwap or (IsMounted and IsMounted()) then return false end
    if self.handWorn and self.handWorn[slotID] == itemID then return false end
    for _, knownID in ipairs(KNOWN_MOUNT_TRINKETS) do
        if knownID == itemID then return true end
    end
    return self:MountSlotOf(itemID) ~= nil
end

-- Mounted: each slot's mount trinket goes in that slot, and what was there is remembered (also across /reload
-- and logout).
-- In a battleground or an arena (IsInInstance says "pvp" or "arena").
local function InPvPInstance()
    if not IsInInstance then return false end
    local ok, inInstance, instanceType = pcall(IsInInstance)
    if not ok or IsSecret(inInstance) or IsSecret(instanceType) or not inInstance then return false end
    return instanceType == "pvp" or instanceType == "arena"
end

-- Optional: no mount trinket in battlegrounds and arenas, where you want your combat trinkets on when the fight starts
-- (they cannot be swapped back in combat).
function addon:SetMountNoPvP(enabled)
    TrinketMenuDB.mountNoPvP = enabled and true or false
    Print(TrinketMenuDB.mountNoPvP and L("MOUNT_NO_PVP_ON") or L("MOUNT_NO_PVP_OFF"))
    self:UpdateOptionsText()
end

-- Optional: no mount trinket in dungeons and raids either (IsInInstance says "party", "raid" or "scenario").
function addon:InDungeonOrRaid()
    if not IsInInstance then return false end
    local ok, inInstance, instanceType = pcall(IsInInstance)
    if not ok or IsSecret(inInstance) or IsSecret(instanceType) or not inInstance then return false end
    return instanceType == "party" or instanceType == "raid" or instanceType == "scenario"
end

function addon:SetMountNoInstance(enabled)
    TrinketMenuDB.mountNoInstance = enabled and true or false
    Print(TrinketMenuDB.mountNoInstance and L("MOUNT_NO_INSTANCE_ON") or L("MOUNT_NO_INSTANCE_OFF"))
    self:UpdateOptionsText()
end

-- The first seconds after logging in the game may not have told the addon your gear and bags yet: a remembered
-- trinket that is "not there" then is only not known yet, and is waited for instead of forgotten.
function addon:JustLoggedIn()
    return self.loginAt ~= nil and GetTime() - self.loginAt < 30
end

-- What the mount, gathering and Argent Dawn swaps remember is each character's own (TrinketMenuDB is shared by the
-- whole account: before 1.8.20 another character could find, and drop, what this one had to put back).
function addon:LoadCharacterRestores()
    local db = TrinketMenuDB
    local name, realm = UnitName and UnitName("player"), GetRealmName and GetRealmName()
    if IsSecret(name) or IsSecret(realm) or type(name) ~= "string" then return end
    local me = name .. "-" .. tostring(realm or "")
    db.restoresByCharacter = db.restoresByCharacter or {}
    local owner = db.restoreOwner
    if owner and owner ~= me then
        if db.mountRestore or db.gatherRestore or db.dawnRestore or db.rideRestore then
            db.restoresByCharacter[owner] = { mount = db.mountRestore, gather = db.gatherRestore, dawn = db.dawnRestore,
                ride = db.rideRestore }
        end
        local mine = db.restoresByCharacter[me] or {}
        db.mountRestore, db.gatherRestore, db.dawnRestore, db.rideRestore = mine.mount, mine.gather, mine.dawn, mine.ride
    end
    db.restoresByCharacter[me] = nil
    if not next(db.restoresByCharacter) then db.restoresByCharacter = nil end
    db.restoreOwner = me
end

-- "Bar positions per character" (negashion): the bars and pinned lists stay where each character left them. The
-- usual places in TrinketMenuDB always belong to the character playing; logging in with another one puts the last
-- one's places aside and brings this one's back (a character with no places of its own yet starts where the last
-- one left them). Off: every character shares the same places, as before.
local POSITION_KEYS = { "windowPosition", "gearPosition", "pinnedPosition", "pinnedGearPosition" }
local function CharacterKey()
    local name, realm = UnitName and UnitName("player"), GetRealmName and GetRealmName()
    if IsSecret(name) or IsSecret(realm) or type(name) ~= "string" then return nil end
    return name .. "-" .. tostring(realm or "")
end

function addon:LoadCharacterPositions()
    local db = TrinketMenuDB
    local me = CharacterKey()
    if not me then return end
    local owner = db.positionOwner
    if db.positionsPerCharacter and owner and owner ~= me then
        db.positionsByCharacter = db.positionsByCharacter or {}
        local theirs = {}
        for _, key in ipairs(POSITION_KEYS) do theirs[key] = db[key] end
        db.positionsByCharacter[owner] = theirs
        local mine = db.positionsByCharacter[me]
        if mine then
            for _, key in ipairs(POSITION_KEYS) do db[key] = mine[key] end
        end
        db.positionsByCharacter[me] = nil
    end
    db.positionOwner = me
end

function addon:SetPositionsPerCharacter(enabled)
    TrinketMenuDB.positionsPerCharacter = enabled and true or false
    TrinketMenuDB.positionOwner = CharacterKey() or TrinketMenuDB.positionOwner
    Print(L(TrinketMenuDB.positionsPerCharacter and "CHAR_POSITIONS_ON" or "CHAR_POSITIONS_OFF"))
    self:UpdateOptionsText()
end

function addon:MountOn()
    if not TrinketMenuDB.mountSwap then return end
    if TrinketMenuDB.mountNoPvP and InPvPInstance() then return end -- your own trinkets stay on
    if TrinketMenuDB.mountNoInstance and self:InDungeonOrRaid() then return end
    -- Gathering trinkets still on: they go back first (CheckGather does it as soon as you mount), so the trinket
    -- remembered for the ride is yours and not the gathering one.
    local gathering = TrinketMenuDB.gatherRestore
    if (InCombatLockdown and InCombatLockdown()) or PlayerIsDead() or HandsAreBusy() or PlayerIsCasting()
        or (gathering and (gathering[13] or gathering[14])) or self:DawnLeaving() then
        self.mountRetry = true
        return
    end
    local mounts = self:GetMountTrinkets()
    -- What you wear before anything moves: a mount trinket already on stays where it is, and a slot holding one
    -- is not swapped.
    local worn, isMount = {}, {}
    for _, slotID in ipairs(MOUNT_SLOTS) do
        local itemID = GetInventoryItemID("player", slotID)
        if itemID then worn[itemID] = slotID end
        if mounts[slotID] then isMount[mounts[slotID]] = true end
    end
    local restore = TrinketMenuDB.mountRestore or {}
    self.mountTries = self.mountTries or {}
    for _, slotID in ipairs(MOUNT_SLOTS) do
        local mountID = mounts[slotID]
        local current = GetInventoryItemID("player", slotID)
        local saved = restore[slotID]
        -- The trinket you had is on (you got back on quickly, or the swap did not go through): start again.
        if saved and current == saved.id then
            if SlotIsBusy(slotID) then
                self.mountRetry = true -- the swap is still on its way
            else
                restore[slotID], saved = nil, nil
            end
        end
        -- (1.9.4) a biome trinket out of its biome is not put on; on already (you rode out of the desert): yours back
        if mountID and not self:MountTrinketWorksHere(mountID) then
            if saved and saved.mount == mountID and current == mountID and saved.id then
                local entry = FindBagTrinket(saved.id)
                if entry and SlotIsBusy(slotID) then
                    self.mountRetry = true
                elseif entry then
                    self:Equip(entry, slotID)
                    restore[slotID], saved = nil, nil
                    Print(L("MOUNT_RESTORED", entry.name))
                end
            end
            mountID = nil
        end
        if mountID and not saved and not worn[mountID] and not (current and isMount[current]) then
            local entry = FindBagTrinket(mountID)
            if entry and SlotIsBusy(slotID) then
                self.mountRetry = true
            elseif entry and (self.mountTries[slotID] or 0) < MOUNT_SWAP_TRIES then
                local first = not self.mountTries[slotID]
                self.mountTries[slotID] = (self.mountTries[slotID] or 0) + 1
                restore[slotID] = { id = current, mount = mountID }
                self:Equip(entry, slotID)
                self.mountRetry = true -- checked again until it is really on
                if first then Print(L("MOUNT_EQUIPPED", entry.name)) end
            end
        end
    end
    TrinketMenuDB.mountRestore = next(restore) and restore or nil
end

-- Dismounted: the trinkets you had go back on (in combat they wait in the combat queue). Each slot is remembered
-- until the swap has really happened, and tried again if the game refused it. A slot you changed yourself
-- meanwhile is left as it is; if the old trinket is gone, the rotation fills the slot (see PickQueueTrinket).
function addon:MountOff()
    UpgradeMountData()
    local restore = TrinketMenuDB.mountRestore
    if not restore then return end
    if PlayerIsDead() or HandsAreBusy() then
        self.mountRetry = true
        return
    end
    local inCombat = InCombatLockdown and InCombatLockdown()
    -- Mining, casting or just refused: the swap waits, and the wait does not use up a try.
    if not inCombat and (PlayerIsCasting() or (self.swapRefusedUntil and GetTime() < self.swapRefusedUntil)) then
        self.mountRetry = true
        return
    end
    self.mountTries = self.mountTries or {}
    for _, slotID in ipairs(MOUNT_SLOTS) do
        local saved = restore[slotID]
        if saved then
            local current = GetInventoryItemID("player", slotID)
            local entry = saved.id and current == saved.mount and FindBagTrinket(saved.id)
            local queued = self.queuedSwaps and self.queuedSwaps[slotID]
            if not entry and saved.id and (current == nil or current == saved.mount) and self:JustLoggedIn() then
                self.mountRetry = true -- just logged in: your gear or your bags are not known yet
            elseif not entry then
                restore[slotID] = nil
            elseif inCombat then
                if saved.queued and not queued then
                    restore[slotID] = nil -- you cancelled the queued swap (right click on the slot)
                else
                    if not saved.queued then self:Equip(entry, slotID) end
                    saved.queued = true
                    self.mountRetry = true
                end
            elseif SlotIsBusy(slotID) then
                self.mountRetry = true
            elseif (self.mountTries[slotID] or 0) >= MOUNT_SWAP_TRIES then
                restore[slotID] = nil
            else
                local first = not self.mountTries[slotID]
                self.mountTries[slotID] = (self.mountTries[slotID] or 0) + 1
                saved.queued = nil
                self:Equip(entry, slotID)
                self.mountRetry = true
                if first then Print(L("MOUNT_RESTORED", entry.name)) end
            end
        end
    end
    if not next(restore) then TrinketMenuDB.mountRestore = nil end
end

-- Checked twice a second; only acts when you mount or dismount (or a swap had to wait).
function addon:CheckMount()
    if not TrinketMenuDB then return end
    local mounted = (IsMounted and IsMounted()) and true or false
    if mounted == self.lastMounted and not self.mountRetry then return end
    if mounted ~= self.lastMounted then self.mountTries = nil end
    self.lastMounted = mounted
    self.mountRetry = nil
    if mounted then
        self:MountOn()
        self:RideOn()
    else
        self:MountOff()
        self:RideOff()
    end
end

-- ============================================================
-- RIDING GEAR (optional, off by default)
-- ============================================================
-- Gear that only matters on a mount (gloves with the riding enchant, boots with Mithril Spurs...): pick it with Ctrl+click
-- in the gear list of its slot; when you mount it goes on, when you get off what you had comes back. Each slot
-- remembers what to put back (also across /reload and logout), like the mount trinket.
-- TrinketMenuDB.rideSwap, TrinketMenuDB.rideGear = { [slot] = itemID }, TrinketMenuDB.rideRestore = { [slot] = { id, ride } }.
addon.RIDE_SLOTS = { 1, 2, 3, 15, 5, 4, 19, 9, 10, 6, 7, 8, 11, 12 }

function addon:IsRideSlot(slotID)
    for _, id in ipairs(self.RIDE_SLOTS) do
        if id == slotID then return true end
    end
    return false
end

-- The bag item (not a worn one) with this ID that fits the slot.
function addon:FindRideItem(slotID, itemID)
    for _, item in ipairs(GetAvailableGear(slotID)) do
        if item.id == itemID and not item.equippedSlot then return item end
    end
end

-- (1.9.4) "Also biome trinkets" (off by default): The Desert Rose goes on with the mount trinket, in deserts only.
function addon:SetMountBiome(enabled)
    TrinketMenuDB.mountBiome = enabled and true or nil
    Print(L(enabled and "MOUNT_BIOME_ON" or "MOUNT_BIOME_OFF"))
    if enabled then self.lastMounted = nil end -- already riding: looked at again now
    self:UpdateOptionsText()
end

function addon:SetRideSwap(enabled)
    TrinketMenuDB.rideSwap = enabled and true or false
    Print(TrinketMenuDB.rideSwap and L("RIDE_ON") or L("RIDE_OFF"))
    if TrinketMenuDB.rideSwap then
        self.lastMounted = nil -- already riding: put it on now
        if not (TrinketMenuDB.rideGear and next(TrinketMenuDB.rideGear)) then Print(L("RIDE_NONE_HINT")) end
    end
    self:UpdateOptionsText()
end

-- Ctrl+click on an item in a gear list: it is the riding gear of that slot (again: that slot has none).
function addon:SetRideGear(item, slotID)
    if not item or not self:IsRideSlot(slotID) then
        Print(L("RIDE_BAD_SLOT"))
        return
    end
    local chosen = TrinketMenuDB.rideGear or {}
    TrinketMenuDB.rideGear = chosen
    if chosen[slotID] == item.id then
        chosen[slotID] = nil
        if not next(chosen) then TrinketMenuDB.rideGear = nil end
        Print(L("RIDE_UNSET", item.name or L("ITEM_N", item.id), SlotLabel(slotID)))
    else
        chosen[slotID] = item.id
        Print(L("RIDE_SET", item.name or L("ITEM_N", item.id), SlotLabel(slotID)))
        if not TrinketMenuDB.rideSwap then
            TrinketMenuDB.rideSwap = true
            Print(L("RIDE_ON"))
        end
        self.lastMounted = nil -- already riding: put it on now
    end
    self:UpdateOptionsText()
    self:RefreshItemMenu()
end

function addon:RideSummary()
    local lines = {}
    for _, slotID in ipairs(self.RIDE_SLOTS) do
        local itemID = TrinketMenuDB.rideGear and TrinketMenuDB.rideGear[slotID]
        if itemID then
            local name = GetItemInfo(itemID)
            lines[#lines + 1] = SlotLabel(slotID) .. ": " .. (name or L("ITEM_N", itemID))
        end
    end
    return #lines > 0 and table.concat(lines, "\n") or L("RIDE_NONE")
end

-- Mounted: each slot's riding gear goes on (what was there is remembered), unless the mount rules say no.
function addon:RideOn()
    local db = TrinketMenuDB
    if not db.rideSwap or not db.rideGear or not next(db.rideGear) then return end
    if db.mountNoPvP and InPvPInstance() then return end
    if db.mountNoInstance and self:InDungeonOrRaid() then return end
    if (InCombatLockdown and InCombatLockdown()) or PlayerIsDead() or HandsAreBusy() or PlayerIsCasting()
        or (self.swapRefusedUntil and GetTime() < self.swapRefusedUntil) then
        self.mountRetry = true
        return
    end
    local restore = db.rideRestore or {}
    self.mountTries = self.mountTries or {}
    for _, slotID in ipairs(self.RIDE_SLOTS) do
        local rideID = db.rideGear[slotID]
        if rideID then
            local current = GetInventoryItemID("player", slotID)
            local saved = restore[slotID]
            -- What you had is on (you got back on quickly, or the swap did not go through): start again.
            if saved and current == saved.id then
                if SlotIsBusy(slotID) then
                    self.mountRetry = true
                else
                    restore[slotID], saved = nil, nil
                end
            end
            if db.gatherRestore and db.gatherRestore[slotID] then
                self.mountRetry = true -- gathering gear is on this slot: it goes back first, then the riding gear
            elseif not saved and current ~= rideID then
                local entry = self:FindRideItem(slotID, rideID)
                if entry and SlotIsBusy(slotID) then
                    self.mountRetry = true
                elseif entry and (self.mountTries[slotID] or 0) < MOUNT_SWAP_TRIES then
                    local first = not self.mountTries[slotID]
                    self.mountTries[slotID] = (self.mountTries[slotID] or 0) + 1
                    restore[slotID] = { id = current, ride = rideID }
                    self:Equip(entry, slotID)
                    self.mountRetry = true -- checked again until it is really on
                    if first then Print(L("RIDE_EQUIPPED", entry.name or L("ITEM_N", rideID))) end
                end
            end
        end
    end
    db.rideRestore = next(restore) and restore or nil
end

-- Dismounted: what you had goes back (in combat it waits in the combat queue); a slot you changed yourself meanwhile
-- is left as it is.
function addon:RideOff()
    local restore = TrinketMenuDB.rideRestore
    if not restore then return end
    if PlayerIsDead() or HandsAreBusy() then
        self.mountRetry = true
        return
    end
    local inCombat = InCombatLockdown and InCombatLockdown()
    if not inCombat and (PlayerIsCasting() or (self.swapRefusedUntil and GetTime() < self.swapRefusedUntil)) then
        self.mountRetry = true
        return
    end
    self.mountTries = self.mountTries or {}
    for _, slotID in ipairs(self.RIDE_SLOTS) do
        local saved = restore[slotID]
        if saved and SlotIsBusy(slotID) then
            self.mountRetry = true -- the riding gear is still on its way (slow server): decide when it has arrived
        elseif saved then
            local current = GetInventoryItemID("player", slotID)
            local entry = saved.id and current == saved.ride and self:FindRideItem(slotID, saved.id)
            local queued = self.queuedSwaps and self.queuedSwaps[slotID]
            if not entry and saved.id and (current == nil or current == saved.ride) and self:JustLoggedIn() then
                self.mountRetry = true -- just logged in: your gear or your bags are not known yet
            elseif not entry then
                restore[slotID] = nil
            elseif inCombat then
                if saved.queued and not queued then
                    restore[slotID] = nil -- you cancelled the queued swap
                else
                    if not saved.queued then self:Equip(entry, slotID) end
                    saved.queued = true
                    self.mountRetry = true
                end
            elseif SlotIsBusy(slotID) then
                self.mountRetry = true
            elseif (self.mountTries[slotID] or 0) >= MOUNT_SWAP_TRIES then
                restore[slotID] = nil
            else
                local first = not self.mountTries[slotID]
                self.mountTries[slotID] = (self.mountTries[slotID] or 0) + 1
                saved.queued = nil
                self:Equip(entry, slotID)
                self.mountRetry = true
                if first then Print(L("RIDE_RESTORED", entry.name or L("ITEM_N", saved.id))) end
            end
        end
    end
    if not next(restore) then TrinketMenuDB.rideRestore = nil end
end

-- ============================================================
-- ARGENT DAWN TRINKET (optional, off by default)
-- ============================================================
-- Inside Stratholme and Scholomance your Argent Dawn trinket goes on out of combat (you need one on to collect
-- Scourgestones); when you leave, the trinket it replaced comes back. Like the mount trinket, that slot is
-- remembered across /reload and logout, and the rotation leaves it alone meanwhile.
local DAWN_SEAL, DAWN_RUNE, DAWN_COMMISSION = 13209, 19812, 12846
local DAWN_INSTANCES = { [329] = true, [289] = true } -- Stratholme, Scholomance (GetInstanceInfo's instance ID)
local DAWN_ZONE_NAMES = { stratholme = true, scholomance = true }
local DAWN_CASTERS = { MAGE = true, WARLOCK = true, PRIEST = true } -- the Rune (spell damage) before the Seal
local DAWN_SWAP_TRIES = 6

local function IsDawnTrinket(itemID)
    return itemID == DAWN_SEAL or itemID == DAWN_RUNE or itemID == DAWN_COMMISSION
end

local function DawnOrder()
    local class
    if UnitClass then
        local _, token = UnitClass("player")
        if not IsSecret(token) then class = token end
    end
    local order = (class and DAWN_CASTERS[class]) and { DAWN_RUNE, DAWN_SEAL, DAWN_COMMISSION }
        or { DAWN_SEAL, DAWN_RUNE, DAWN_COMMISSION }
    local chosen = addon.DAWN_IDS[addon:DawnChoice()]
    if chosen then
        for index, itemID in ipairs(order) do
            if itemID == chosen then table.remove(order, index) break end
        end
        table.insert(order, 1, chosen)
    end
    return order
end

-- Which one goes on (1.9.8, alluneve): Auto (by class: the Rune for casters, the Seal for the rest) or the one you
-- choose, kept per specialization (Forever has two). TrinketMenuDB.dawnChoice = { [1] = "rune", [2] = "seal" }.
addon.DAWN_CHOICES = { "auto", "seal", "rune", "commission" }
addon.DAWN_IDS = { seal = 13209, rune = 19812, commission = 12846 }

function addon:DawnSpecGroup()
    local api = C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup
    if api then
        local ok, group = pcall(api)
        if ok and not IsSecret(group) and (group == 1 or group == 2) then return group end
    end
    return 1
end

function addon:DawnChoice()
    local chosen = type(TrinketMenuDB) == "table" and type(TrinketMenuDB.dawnChoice) == "table"
        and TrinketMenuDB.dawnChoice[self:DawnSpecGroup()]
    return self.DAWN_IDS[chosen] and chosen or "auto"
end

function addon:SetDawnChoice(choice)
    if choice ~= "auto" and not self.DAWN_IDS[choice] then
        Print(L("DAWN_USAGE"))
        return
    end
    if type(TrinketMenuDB.dawnChoice) ~= "table" then TrinketMenuDB.dawnChoice = {} end
    TrinketMenuDB.dawnChoice[self:DawnSpecGroup()] = choice ~= "auto" and choice or nil
    Print(L("DAWN_CHOICE_SET", self:DawnSpecGroup(), L("DAWN_CHOICE_" .. choice:upper())))
    -- inside with another Dawn trinket on: the chosen one goes on at the next look
    self.dawnDone, self.dawnTries, self.dawnNextLook = nil, nil, nil
    self:UpdateOptionsText()
end

-- The button in the options goes round the four.
function addon:NextDawnChoice()
    local current = self:DawnChoice()
    for index, choice in ipairs(self.DAWN_CHOICES) do
        if choice == current then
            self:SetDawnChoice(self.DAWN_CHOICES[index % #self.DAWN_CHOICES + 1])
            return
        end
    end
end

local function PlayerIsMounted()
    if not IsMounted then return false end
    local mounted = IsMounted()
    return IsSecret(mounted) or (mounted and true) or false
end

function addon:InDawnZone()
    if not GetInstanceInfo then return false end
    local ok, name, _, _, _, _, _, _, instanceID = pcall(GetInstanceInfo)
    if not ok then return false end
    if not IsSecret(instanceID) and DAWN_INSTANCES[instanceID] then return true end
    return not IsSecret(name) and type(name) == "string" and DAWN_ZONE_NAMES[name:lower()] == true
end

function addon:DawnSlot()
    return TrinketMenuDB.dawnSlot == 13 and 13 or 14
end

-- The slot is the Argent Dawn trinket's for now: the rotation leaves it alone.
function addon:DawnHoldsSlot(slotID)
    local restore = TrinketMenuDB.dawnRestore
    if restore and restore.slot == slotID then return true end
    return (TrinketMenuDB.dawnSwap and self.lastInDawn and IsDawnTrinket(GetInventoryItemID("player", slotID))) and true
        or false
end

-- You left with the Argent Dawn trinket on: your own trinket goes back before the mount trinket takes the slot.
function addon:DawnLeaving()
    return TrinketMenuDB.dawnRestore ~= nil and not self.lastInDawn
end

function addon:SetDawnSwap(enabled)
    TrinketMenuDB.dawnSwap = enabled and true or false
    Print(TrinketMenuDB.dawnSwap and L("DAWN_ON", SlotLabel(self:DawnSlot())) or L("DAWN_OFF"))
    self:UpdateOptionsText()
end

function addon:SetDawnSlot(slotID)
    TrinketMenuDB.dawnSlot = slotID == 13 and 13 or 14
    Print(L("DAWN_SLOT_SET", SlotLabel(self:DawnSlot())))
    self:UpdateOptionsText()
end

-- For the option's tooltip: which Argent Dawn trinkets you carry.
function addon:DawnSummary()
    local names = {}
    for _, itemID in ipairs(DawnOrder()) do
        local worn = GetInventoryItemID("player", 13) == itemID or GetInventoryItemID("player", 14) == itemID
        if worn or FindBagTrinket(itemID) then names[#names + 1] = GetItemName(itemID) end
    end
    if #names == 0 then return L("DAWN_NONE") end
    return L("DAWN_FOUND", table.concat(names, ", "))
end

function addon:DawnOn()
    local restore = TrinketMenuDB.dawnRestore
    -- Riding with the mount trinket: it has the slot until you get off (and then gives the Dawn trinket back).
    if TrinketMenuDB.mountSwap and (PlayerIsMounted() or TrinketMenuDB.mountRestore) then return end
    if self.dawnDone then
        -- You took it off yourself: the slot is yours (and the rotation's) again until you come back.
        if restore and not SlotIsBusy(restore.slot) and not IsDawnTrinket(GetInventoryItemID("player", restore.slot)) then
            TrinketMenuDB.dawnRestore = nil
        end
        return
    end
    local chosen = self.DAWN_IDS[self:DawnChoice()]
    local wornSlot
    for _, slotID in ipairs(MOUNT_SLOTS) do
        local worn = GetInventoryItemID("player", slotID)
        if IsDawnTrinket(worn) then
            if not chosen or worn == chosen or not FindBagTrinket(chosen) then
                self.dawnDone = true
                return
            end
            wornSlot = slotID -- the wrong one: the chosen one takes its place
        end
    end
    local slotID = wornSlot or (restore and restore.slot) or self:DawnSlot()
    if SlotIsBusy(slotID) then return end
    if self.dawnNextLook and GetTime() < self.dawnNextLook then return end
    local entry
    for _, itemID in ipairs(DawnOrder()) do
        entry = FindBagTrinket(itemID)
        if entry then break end
    end
    if not entry then
        self.dawnNextLook = GetTime() + 5 -- none in your bags: looked for again now and then
        return
    end
    self.dawnTries = (self.dawnTries or 0) + 1
    if self.dawnTries > DAWN_SWAP_TRIES then
        self.dawnDone = true
        return
    end
    if not restore and not wornSlot then
        TrinketMenuDB.dawnRestore = { slot = slotID, id = GetInventoryItemID("player", slotID) }
    end
    if self.dawnTries == 1 then Print(L("DAWN_EQUIPPED", entry.name)) end
    self:Equip(entry, slotID)
end

function addon:DawnOff()
    local restore = TrinketMenuDB.dawnRestore
    if not restore then return end
    local slotID = restore.slot
    -- The mount trinket has the slot: it gives the Argent Dawn trinket back first.
    if TrinketMenuDB.mountRestore and TrinketMenuDB.mountRestore[slotID] then return end
    if SlotIsBusy(slotID) then return end
    -- Just logged in: your gear or bags may not be known yet (waited for, not forgotten).
    local current = GetInventoryItemID("player", slotID)
    if self:JustLoggedIn() and restore.id and (current == nil or not FindBagTrinket(restore.id)) then return end
    -- Done, changed by you, or your trinket is gone (then the rotation fills the slot): forgotten.
    local entry = IsDawnTrinket(current) and restore.id and FindBagTrinket(restore.id)
    self.dawnTries = (self.dawnTries or 0) + 1
    if not entry or self.dawnTries > DAWN_SWAP_TRIES then
        TrinketMenuDB.dawnRestore = nil
        self.dawnTries = nil
        return
    end
    if self.dawnTries == 1 then Print(L("DAWN_RESTORED", entry.name)) end
    self:Equip(entry, slotID)
end

-- Checked twice a second by the watcher, before the mount trinket.
function addon:CheckDawn()
    if not TrinketMenuDB then return end
    local inside = (TrinketMenuDB.dawnSwap and self:InDawnZone()) and true or false
    if inside ~= self.lastInDawn then
        self.lastInDawn = inside
        self.dawnTries, self.dawnDone, self.dawnNextLook = nil, nil, nil
    end
    if not inside and not TrinketMenuDB.dawnRestore then return end
    if (InCombatLockdown and InCombatLockdown()) or PlayerIsDead() or HandsAreBusy() or PlayerIsCasting() then return end
    if self.swapRefusedUntil and GetTime() < self.swapRefusedUntil then return end
    -- Gathering gear on a trinket slot: it gives back what it took first.
    local gathering = TrinketMenuDB.gatherRestore
    if gathering and (gathering[13] or gathering[14]) then return end
    if inside then self:DawnOn() else self:DawnOff() end
end

-- ============================================================
-- GATHERING GEAR (optional, off by default)
-- ============================================================
-- With the mouse over an ore vein, an herb or a skinnable corpse, the best gear you carry for that profession goes
-- on (any slot: trinkets, helmet, gloves, weapons...). What it replaced comes back when you are done: a few seconds
-- with no node under the mouse, no cast and no loot window. Like the mount trinket, the slots are remembered until the
-- swap back has really happened (also across /reload). Nothing happens in combat, dead or mounted, and an item that
-- would bind to you when equipped is never put on.
local GATHER_PROFESSIONS = { "mining", "herbalism", "skinning" }
local GATHER_LINGER = 2      -- seconds after the last sign of gathering (or crafting) before your gear comes back
local GATHER_SWAP_TRIES = 6
local ALL_GEAR_SLOTS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }

-- Words that name each profession in a node's tooltip ("Mining", "Requires Mining (75)") and on gear
-- ("Equip: Mining +5", "Increases your mining speed"). English and Spanish; the client's own spell names are added.
local GATHER_WORDS = {
    mining = { "mining", "miner\195\173a", "minar", "mineral", "minerales" },
    herbalism = { "herbalism", "herb", "herbs", "herborister\195\173a", "hierba", "hierbas" },
    skinning = { "skinning", "desuello", "desollar", "despellejar" },
}
-- The profession's own name: a node's line must be this name, start with it, or be "Requires <name>".
local GATHER_NAMES = {
    mining = { "mining", "miner\195\173a" },
    herbalism = { "herbalism", "herborister\195\173a" },
    skinning = { "skinning", "desuello" },
}
local GATHER_SPELLS = { mining = 2575, skinning = 8613 }

-- CRAFTING GEAR (optional, off by default): near a forge, an anvil or a campfire (or with that profession's window
-- open), the gear that makes it faster or better goes on. Keyed by Enum.Profession. Mining is smelting at the forge, so
-- its words are the smelting ones ("Mining +5" is gathering gear, not smelting gear).
local CRAFT_WORDS = {
    [0] = { "first aid", "primeros auxilios" },
    [1] = { "blacksmithing", "herrer\195\173a" },
    [2] = { "leatherworking", "peleter\195\173a" },
    [3] = { "alchemy", "alquimia" },
    [5] = { "cooking", "cocina", "cocinar" },
    [6] = { "smelt", "smelting", "fundir", "fundici\195\179n", "fundicion" },
    [7] = { "tailoring", "sastrer\195\173a" },
    [8] = { "engineering", "ingenier\195\173a" },
    [9] = { "enchanting", "encantamiento" },
}

-- Classic ore veins and herbs by name (English and Spanish), from GatherMate2's node list: the game's own tooltip
-- may only show the name, without the profession.
local GATHER_NODES = {
    -- mining
    ["tin vein"] = "mining", ["fil\195\179n de esta\195\177o"] = "mining", ["iron deposit"] = "mining",
    ["dep\195\179sito de hierro"] = "mining", ["silver vein"] = "mining", ["fil\195\179n de plata"] = "mining",
    ["gold vein"] = "mining", ["fil\195\179n de oro"] = "mining", ["mithril deposit"] = "mining",
    ["dep\195\179sito de mitril"] = "mining", ["ooze covered mithril deposit"] = "mining",
    ["fil\195\179n de mitril cubierto de moco"] = "mining", ["truesilver deposit"] = "mining",
    ["dep\195\179sito de veraplata"] = "mining", ["ooze covered silver vein"] = "mining",
    ["fil\195\179n de plata cubierto de moco"] = "mining", ["ooze covered gold vein"] = "mining",
    ["fil\195\179n de oro cubierto de moco"] = "mining", ["ooze covered truesilver deposit"] = "mining",
    ["fil\195\179n de veraplata cubierta de moco"] = "mining", ["ooze covered rich thorium vein"] = "mining",
    ["fil\195\179n de torio enriquecido cubierto de moco"] = "mining", ["ooze covered thorium vein"] = "mining",
    ["fil\195\179n de torio cubierto de moco"] = "mining", ["small thorium vein"] = "mining",
    ["fil\195\179n peque\195\177o de torio"] = "mining", ["rich thorium vein"] = "mining",
    ["fil\195\179n de torio enriquecido"] = "mining", ["dark iron deposit"] = "mining",
    ["dep\195\179sito de hierro negro"] = "mining", ["lesser bloodstone deposit"] = "mining",
    ["dep\195\179sito de sangrita inferior"] = "mining", ["incendicite mineral vein"] = "mining",
    ["fil\195\179n de mineral de incendicita"] = "mining", ["indurium mineral vein"] = "mining",
    ["fil\195\179n de mineral de indurio"] = "mining", ["heavy thorium vein"] = "mining", ["copper vein"] = "mining",
    ["fil\195\179n de cobre"] = "mining", ["poor copper vein"] = "mining",
    -- herbalism
    ["earthroot"] = "herbalism", ["ra\195\173z de tierra"] = "herbalism", ["mageroyal"] = "herbalism",
    ["marregal"] = "herbalism", ["briarthorn"] = "herbalism", ["brezospina"] = "herbalism",
    ["stranglekelp"] = "herbalism", ["alga estranguladora"] = "herbalism", ["bruiseweed"] = "herbalism",
    ["hierba cardenal"] = "herbalism", ["wild steelbloom"] = "herbalism", ["ac\195\169rita salvaje"] = "herbalism",
    ["grave moss"] = "herbalism", ["musgo de tumba"] = "herbalism", ["kingsblood"] = "herbalism",
    ["sangrerregia"] = "herbalism", ["liferoot"] = "herbalism", ["vidarra\195\173z"] = "herbalism",
    ["fadeleaf"] = "herbalism", ["p\195\161lida"] = "herbalism", ["goldthorn"] = "herbalism",
    ["espina de oro"] = "herbalism", ["khadgar's whisker"] = "herbalism", ["vibrisa de khadgar"] = "herbalism",
    ["mostacho de khadgar"] = "herbalism", ["wintersbite"] = "herbalism", ["ivernalia"] = "herbalism",
    ["firebloom"] = "herbalism", ["flor de fuego"] = "herbalism", ["purple lotus"] = "herbalism",
    ["loto c\195\161rdeno"] = "herbalism", ["arthas' tears"] = "herbalism",
    ["l\195\161grimas de arthas"] = "herbalism", ["sungrass"] = "herbalism", ["solea"] = "herbalism",
    ["blindweed"] = "herbalism", ["carolina"] = "herbalism", ["ghost mushroom"] = "herbalism",
    ["champi\195\177\195\179n fantasma"] = "herbalism", ["gromsblood"] = "herbalism", ["gromsanguina"] = "herbalism",
    ["golden sansam"] = "herbalism", ["sansam dorado"] = "herbalism", ["dreamfoil"] = "herbalism",
    ["hojasue\195\177o"] = "herbalism", ["mountain silversage"] = "herbalism",
    ["salviargenta de monta\195\177a"] = "herbalism", ["plaguebloom"] = "herbalism", ["flor de plaga"] = "herbalism",
    ["flor de peste"] = "herbalism", ["icecap"] = "herbalism", ["setelo"] = "herbalism",
    ["black lotus"] = "herbalism", ["loto negro"] = "herbalism", ["demonsage"] = "herbalism",
    ["marefoil"] = "herbalism", ["peacebloom"] = "herbalism", ["flor de paz"] = "herbalism",
    ["wilted peacebloom"] = "herbalism", ["silverleaf"] = "herbalism", ["hojaplata"] = "herbalism",
    ["stunted silverleaf"] = "herbalism",
}

-- Texts are compared in lower case and without accents, so "Mineria", "Mineria" with an accent and "MINERIA" are the
-- same word, and "Filon"/"Filon" with an accent or "estano"/"estano" with a tilde too.
local ACCENT_FOLD = {
    ["\195\161"] = "a", ["\195\169"] = "e", ["\195\173"] = "i", ["\195\179"] = "o", ["\195\186"] = "u", ["\195\188"] = "u",
    ["\195\177"] = "n", ["\195\129"] = "a", ["\195\137"] = "e", ["\195\141"] = "i", ["\195\147"] = "o", ["\195\154"] = "u",
    ["\195\156"] = "u", ["\195\145"] = "n",
}
local function Fold(text)
    return (text:lower():gsub("\195[\128-\191]", ACCENT_FOLD))
end

local gatherWordsReady = false
local FOLDED_NODES = {}
local function PrepareGatherWords()
    if gatherWordsReady then return end
    gatherWordsReady = true
    local getName = (C_Spell and C_Spell.GetSpellName) or function(id) return (_G.GetSpellInfo and _G.GetSpellInfo(id)) end
    for prof, spellID in pairs(GATHER_SPELLS) do
        local ok, name = pcall(getName, spellID)
        if ok and type(name) == "string" and not IsSecret(name) and name ~= "" then
            table.insert(GATHER_WORDS[prof], name)
            table.insert(GATHER_NAMES[prof], name)
        end
    end
    for _, list in pairs(GATHER_WORDS) do for i, word in ipairs(list) do list[i] = Fold(word) end end
    for _, list in pairs(GATHER_NAMES) do for i, word in ipairs(list) do list[i] = Fold(word) end end
    for _, list in pairs(CRAFT_WORDS) do for i, word in ipairs(list) do list[i] = Fold(word) end end
    for name, prof in pairs(GATHER_NODES) do FOLDED_NODES[Fold(name)] = prof end
end

-- "Requires %s (%d)" -> "requires ": the start of a requirement line, in the client's language.
local function RequiresPrefix()
    local text = _G.ITEM_MIN_SKILL or _G.ITEM_REQ_SKILL or "Requires %s"
    local prefix = text:match("^(.-)%%")
    return prefix and prefix ~= "" and Fold(prefix) or "requires "
end

local function ReadableText(text)
    return type(text) == "string" and not IsSecret(text) and text ~= "" and text or nil
end

local function HasWord(text, word)
    return text:find("%f[%w\128-\255]" .. word:gsub("%p", "%%%0") .. "%f[^%w\128-\255]") ~= nil
end

-- Which profession a node is for, from its name: the list above, or an ore by the way ores are named (also new ones:
-- "... Vein" / "... Deposit", "Filon ..." / "Deposito ...").
local function NodeNameProfession(name)
    name = Fold(name):gsub("^%s+", ""):gsub("%s+$", "")
    if FOLDED_NODES[name] then return FOLDED_NODES[name] end
    if name:find(" vein$") or name:find(" deposit$") or name:find("^filon ") or name:find("^deposito ") then
        return "mining"
    end
end

-- Which profession a tooltip line of a node or a corpse is about, or nil.
local function NodeLineProfession(text)
    text = Fold(text):gsub("^%s+", ""):gsub("%s+$", "")
    local prefix = RequiresPrefix()
    if text:sub(1, #prefix) == prefix then text = text:sub(#prefix + 1) end
    for _, prof in ipairs(GATHER_PROFESSIONS) do
        for _, name in ipairs(GATHER_NAMES[prof]) do
            if text == name or (text:sub(1, #name) == name and not text:sub(#name + 1, #name + 1):match("[%a\128-\255]")) then
                return prof
            end
        end
    end
    -- Corpses say "Skinnable" (or "Requires Herbalism" / "Requires Mining").
    for global, prof in pairs({ UNIT_SKINNABLE_LEATHER = "skinning", UNIT_SKINNABLE_HERBS = "herbalism",
        UNIT_SKINNABLE_ROCK = "mining" }) do
        local word = ReadableText(_G[global])
        if word and text == Fold(word) then return prof end
    end
    if text == "skinnable" then return "skinning" end
end

local TOOLTIP_TYPE = (Enum and Enum.TooltipDataType) or {}
local TYPE_UNIT, TYPE_CORPSE, TYPE_OBJECT = TOOLTIP_TYPE.Unit or 2, TOOLTIP_TYPE.Corpse or 3, TOOLTIP_TYPE.Object or 4

-- The profession of what is under the mouse in the world (an ore vein, an herb, a corpse to skin), or nil.
function addon:GatherTargetUnderMouse()
    if not (C_TooltipInfo and C_TooltipInfo.GetWorldCursor) then return nil end
    local ok, data = pcall(C_TooltipInfo.GetWorldCursor)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
    local kind = data.type
    if IsSecret(kind) then return nil end
    if kind == TYPE_UNIT or kind == TYPE_CORPSE then
        -- Only a dead creature: a living vendor "<Mining Supplies>" is not a node. (A secret answer is not tested:
        -- that would be a Lua error.)
        local exists = UnitExists and UnitExists("mouseover")
        if IsSecret(exists) or not exists then return nil end
        local dead = UnitIsDead and UnitIsDead("mouseover")
        if IsSecret(dead) or not dead then return nil end
    elseif kind ~= TYPE_OBJECT then
        return nil
    end
    PrepareGatherWords()
    -- A node is known by its name (the tooltip may show nothing else), or by a line naming the profession
    -- ("Requires Mining (75)"); a corpse by its "Skinnable" line.
    if kind == TYPE_OBJECT then
        local first = data.lines[1] and ReadableText(data.lines[1].leftText)
        local prof = first and NodeNameProfession(first)
        if prof then return prof end
    end
    for index, line in ipairs(data.lines) do
        local text = index > 1 and ReadableText(line.leftText)
        if text then
            local prof = NodeLineProfession(text)
            if prof then return prof end
        end
    end
end

-- Lotus Claw (1.9.7, user_lp9mpd9g7vt8120x): a WoW Forever glove enchant (Enchant Gloves - Lotus Claw, spell
-- 1294054) that gives a small chance of Death Lotus from herbs gathered in Mount Hyjal. Its tooltip line is just its
-- name (no "Herbalism", no number), so it is known by name: the client's own spell name (the part after " - ") and the
-- English one. It counts as herbalism gear only in Hyjal, where it does something, and there it goes before gloves
-- with a herbalism bonus (LOTUS_CLAW_BONUS).
addon.LOTUS_CLAW_SPELL = 1294054
addon.LOTUS_CLAW_ENCHANT = 8695 -- the enchantment itself: in the item link (item:<id>:8695:...), in any language
addon.LOTUS_CLAW_BONUS = 100
function addon:LotusClawNames()
    if self.lotusClawNames then return self.lotusClawNames end
    local names = { "lotus claw" }
    local full = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(self.LOTUS_CLAW_SPELL)
        or (GetSpellInfo and GetSpellInfo(self.LOTUS_CLAW_SPELL))
    if type(full) == "string" and not IsSecret(full) and full ~= "" then
        local short = full:match("^.+%s%-%s(.+)$") or full
        names[#names + 1] = Fold(short)
        self.lotusClawNames = names -- only kept once the game knows the name
    end
    return names
end

-- True in Mount Hyjal (the map you are on or one it belongs to; "Hyjal" is in its name in every language).
function addon:InHyjal()
    local function named(text)
        return type(text) == "string" and not IsSecret(text) and Fold(text):find("hyjal", 1, true) ~= nil
    end
    if C_Map and C_Map.GetBestMapForUnit then
        local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
        for _ = 1, 8 do
            if not ok or IsSecret(mapID) or type(mapID) ~= "number" or mapID <= 0 then break end
            local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
            if type(info) ~= "table" then break end
            if named(info.name) then return true end
            mapID = info.parentMapID
        end
    end
    return named(GetRealZoneText and GetRealZoneText()) or named(GetZoneText and GetZoneText())
end

-- What an item's tooltip says about gathering: { bonus = { mining = 5 }, boe = true, unusable = true }.
-- Kept per item link (an enchant changes the link, so enchanted gloves are read on their own).
local gatherInfoCache = {}
local function ReadGatherInfo(link, getTooltip)
    if not link then return nil end
    local cached = gatherInfoCache[link]
    if cached then return cached end
    local ok, data = pcall(getTooltip)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
    -- Not loaded yet ("Retrieving item information"): read it again next time instead of keeping an empty answer.
    local first = data.lines[1] and ReadableText(data.lines[1].leftText)
    local complete = #data.lines >= 2 and first and first ~= _G.RETRIEVING_ITEM_INFO
    PrepareGatherWords()
    local info = { bonus = {} }
    if type(link) == "string" and not IsSecret(link)
        and tonumber(link:match("item:%-?%d+:(%d+)")) == addon.LOTUS_CLAW_ENCHANT then
        info.lotusClaw = true
    end
    local prefix = RequiresPrefix()
    local boeText = ReadableText(_G.ITEM_BIND_ON_EQUIP)
    for index, line in ipairs(data.lines) do
        local text = index > 1 and ReadableText(line.leftText)
        if text then
            local color = line.leftColor
            local r, g, b = type(color) == "table" and color.r, type(color) == "table" and color.g, type(color) == "table" and color.b
            -- A requirement you do not meet (class, level, skill) is shown in red.
            if not (IsSecret(r) or IsSecret(g) or IsSecret(b)) and tonumber(r) and r > 0.9
                and (tonumber(g) or 1) < 0.25 and (tonumber(b) or 1) < 0.25 then
                info.unusable = true
            end
            if boeText and text == boeText then info.boe = true end
            local lower = Fold(text)
            for _, name in ipairs(addon:LotusClawNames()) do
                if lower:find(name, 1, true) then info.lotusClaw = true break end
            end
            -- Requirement lines ("Requires Mining (75)") and flavor text in quotes ("Smells of herbs") do not count.
            if lower:sub(1, #prefix) ~= prefix and lower:sub(1, 1) ~= "\"" then
                -- A real bonus always has a number ("Mining +5", "Increased Skinning +10", "25% faster"). A line
                -- without one is not a bonus: Rockslicer's "Use: ... gather from a ... Vein (does not require Mining)".
                local bonus = tonumber(text:match("(%d+)"))
                for _, prof in ipairs(bonus and GATHER_PROFESSIONS or {}) do
                    for _, word in ipairs(GATHER_WORDS[prof]) do
                        if HasWord(lower, word) then
                            info.bonus[prof] = math.max(info.bonus[prof] or 0, bonus)
                            break
                        end
                    end
                end
                -- Crafting gear ("Reduces the crafting time of Smelt Copper ... by 25%", "Increases Cooking speed by
                -- 25%"), kept by profession (Enum.Profession numbers).
                if bonus then
                    for profession, words in pairs(CRAFT_WORDS) do
                        for _, word in ipairs(words) do
                            if HasWord(lower, word) then
                                info.bonus[profession] = math.max(info.bonus[profession] or 0, bonus)
                                break
                            end
                        end
                    end
                end
            end
        end
    end
    if complete then gatherInfoCache[link] = info end
    return info
end

-- An item's data arrived from the server: read the tooltips again.
function addon:ClearGatherCache()
    gatherInfoCache = {}
end

local function BagGatherInfo(bag, slot)
    if not (C_TooltipInfo and C_TooltipInfo.GetBagItem) then return nil end
    return ReadGatherInfo(GetBagItemLink(bag, slot), function() return C_TooltipInfo.GetBagItem(bag, slot) end)
end

local function WornGatherInfo(slotID)
    if not (C_TooltipInfo and C_TooltipInfo.GetInventoryItem) then return nil end
    return ReadGatherInfo(GetInventoryItemLink("player", slotID),
        function() return C_TooltipInfo.GetInventoryItem("player", slotID) end)
end

-- Every gathering item you carry for this profession, best first: { entry, bonus, slots }. Equipped ones are
-- included with entry.equippedSlot set.
-- The slots an item can go in (EQUIP_LOC_SLOTS is the gear bar's table, without trinkets).
local function GatherSlotsFor(equipLocation)
    if equipLocation == "INVTYPE_TRINKET" then return { 13, 14 } end
    local slots = {}
    for _, slotID in ipairs(EQUIP_LOC_SLOTS[equipLocation] or {}) do
        if ItemFitsSlot(equipLocation, slotID) then slots[#slots + 1] = slotID end
    end
    return slots
end

function addon:GatherItems(prof)
    local found = {}
    local lotus = prof == "herbalism" and self:InHyjal()
    local function bonusOf(info)
        local bonus = info.bonus[prof]
        if lotus and info.lotusClaw then bonus = math.max(bonus or 0, self.LOTUS_CLAW_BONUS) end
        return bonus
    end
    local fits = function(equipLocation)
        return equipLocation == "INVTYPE_TRINKET" or EQUIP_LOC_SLOTS[equipLocation] ~= nil
    end
    for _, item in ipairs(GetBagItems(fits)) do
        local info = BagGatherInfo(item.bag, item.bagSlot)
        local bonus = info and bonusOf(info)
        if bonus and not info.boe and not info.unusable then
            local equipLocation = GetItemEquipLocation(item.id)
            local slots = GatherSlotsFor(equipLocation)
            -- A two-hander would push your off-hand item into the bags; it is left out when you hold one. The other
            -- way round, an off-hand item would push your two-hander off: the off hand is skipped then.
            if equipLocation == "INVTYPE_2HWEAPON" and GetInventoryItemID("player", 17) then slots = {} end
            local mainHand = GetInventoryItemID("player", 16)
            if mainHand and GetItemEquipLocation(mainHand) == "INVTYPE_2HWEAPON" then
                for index = #slots, 1, -1 do
                    if slots[index] == 17 then table.remove(slots, index) end
                end
            end
            if #slots > 0 then found[#found + 1] = { entry = item, bonus = bonus, slots = slots } end
        end
    end
    for _, slotID in ipairs(ALL_GEAR_SLOTS) do
        local itemID = GetInventoryItemID("player", slotID)
        local info = itemID and WornGatherInfo(slotID)
        if info and bonusOf(info) then
            found[#found + 1] = { entry = EquippedEntry(itemID, slotID, slotID), bonus = bonusOf(info), slots = { slotID } }
        end
    end
    table.sort(found, function(a, b)
        if a.bonus ~= b.bonus then return a.bonus > b.bonus end
        return (a.entry.name or "") < (b.entry.name or "")
    end)
    return found
end

-- Which bag item goes in which slot for this profession: { [slotID] = entry }. A slot already holding a gathering
-- item for it is left alone, and pairs (rings, trinkets) are filled one slot each.
function addon:PlanGatherGear(prof)
    local plan, taken = {}, {}
    local items = self:GatherItems(prof)
    for _, found in ipairs(items) do
        if found.entry.equippedSlot then taken[found.entry.equippedSlot] = true end
    end
    -- A slot still holding the mount trinket (you just got off) is used first: the gathering trinket replaces the Carrot
    -- in one swap and your other trinket is left alone.
    local mountSaved = TrinketMenuDB.mountRestore or {}
    local function mountOn(slotID)
        local saved = mountSaved[slotID]
        return saved and saved.mount and GetInventoryItemID("player", slotID) == saved.mount
    end
    for _, found in ipairs(items) do
        if not found.entry.equippedSlot then
            local order = {}
            for _, slotID in ipairs(found.slots) do if mountOn(slotID) then order[#order + 1] = slotID end end
            for _, slotID in ipairs(found.slots) do if not mountOn(slotID) then order[#order + 1] = slotID end end
            for _, slotID in ipairs(order) do
                local queued = self.queuedSwaps and self.queuedSwaps[slotID]
                if not taken[slotID] and not queued then
                    taken[slotID] = true
                    plan[slotID] = found.entry
                    break
                end
            end
        end
    end
    return plan
end

-- Something is being gathered: nothing goes back yet.
local function GatheringBusy()
    if PlayerIsCasting() then return true end
    if LootFrame and LootFrame.IsShown and LootFrame:IsShown() then return true end
    return (GetNumLootItems and (GetNumLootItems() or 0) > 0) or false
end

-- The name shown in chat for a gathering profession ("mining") or a crafting one (Enum.Profession number).
local function GearLabel(key)
    if type(key) == "number" then return L("CRAFT_" .. key) end
    return L("PROF_" .. key:upper())
end

-- The mouse is over a node (or you are at a forge, anvil or campfire: crafting = true): the gear for it goes on.
-- keepSlots: slots left alone for now (the node's gear has them); they keep this from counting as all on.
function addon:GatherOn(prof, crafting, keepSlots)
    if not prof then return end
    if not (crafting and TrinketMenuDB.craftSwap or not crafting and TrinketMenuDB.gatherSwap) then return end
    local mounted = (IsMounted and IsMounted()) and true or false
    if (InCombatLockdown and InCombatLockdown()) or PlayerIsDead() or HandsAreBusy() or PlayerIsCasting()
        or (crafting and mounted) or (self.swapRefusedUntil and GetTime() < self.swapRefusedUntil) then
        return
    end
    -- Riding over a node: the gathering gear goes on too (you get off to gather, and it is already on), but a slot
    -- that holds the mount trinket keeps it until you get off (then your own trinket comes back, and this one).
    if mounted and (TrinketMenuDB.mountRestore or TrinketMenuDB.rideRestore) then
        local keep = {}
        for slotID in pairs(keepSlots or {}) do keep[slotID] = true end
        for slotID in pairs(TrinketMenuDB.mountRestore or {}) do keep[slotID] = true end
        for slotID in pairs(TrinketMenuDB.rideRestore or {}) do keep[slotID] = true end -- riding gear stays on while you ride
        keepSlots = keep
    end
    local plan = self:PlanGatherGear(prof)
    local restore = TrinketMenuDB.gatherRestore or {}
    local triesKey = crafting and "craftTries" or "gatherTries"
    self[triesKey] = self[triesKey] or {}
    local names, waiting = {}, false
    for slotID, entry in pairs(plan) do
        local current = GetInventoryItemID("player", slotID)
        local tries = self[triesKey][slotID] or 0
        local sentSaved = restore[slotID]
        if keepSlots and keepSlots[slotID] then
            waiting = waiting or current ~= entry.id
        elseif current ~= entry.id and sentSaved and sentSaved.gather == entry.id and sentSaved.sentAt
            and GetTime() - sentSaved.sentAt < SWAP_SENT_WAIT then
            waiting = true -- already on its way: not asked for twice
        elseif current ~= entry.id and SlotIsBusy(slotID) then
            waiting = true
        elseif current ~= entry.id and tries < GATHER_SWAP_TRIES then
            waiting = true
            self[triesKey][slotID] = tries + 1
            -- Each slot remembers why it changed: it comes back when that reason is over (the ore under the mouse, or
            -- the campfire you were at), whatever the other one is doing.
            local reason = crafting and "craft" or "gather"
            local saved = restore[slotID]
            if saved then
                saved.gather = entry.id -- another profession's item was on: the first one you wore still comes back
                saved.reason = reason
            else
                -- The mount trinket is still on (you just got off): what comes back afterwards is the trinket the mount
                -- swap was keeping for you, not the Carrot. The mount swap hands that slot over and forgets it.
                local original = current
                local mountRestore = TrinketMenuDB.mountRestore
                local mountSaved = mountRestore and mountRestore[slotID]
                if mountSaved and mountSaved.mount and current == mountSaved.mount then
                    original = mountSaved.id
                    mountRestore[slotID] = nil
                    if not next(mountRestore) then TrinketMenuDB.mountRestore = nil end
                end
                -- The same for riding gear still on after you got off: what comes back is what it replaced.
                local rideRestore = TrinketMenuDB.rideRestore
                local rideSaved = rideRestore and rideRestore[slotID]
                if rideSaved and rideSaved.ride and current == rideSaved.ride then
                    original = rideSaved.id
                    rideRestore[slotID] = nil
                    if not next(rideRestore) then TrinketMenuDB.rideRestore = nil end
                end
                saved = { id = original, gather = entry.id, reason = reason }
                restore[slotID] = saved
            end
            -- On its way: not mistaken for a swap you made yourself while it travels.
            saved.sentAt, saved.backAt = GetTime(), nil
            if not crafting then self.craftSatisfied = nil end -- the node took a slot: crafting gear looks again later
            if self:Equip(entry, slotID) then names[#names + 1] = entry.name end
        end
    end
    TrinketMenuDB.gatherRestore = next(restore) and restore or nil
    -- Everything is on (or cannot be): no need to look through the bags again while the mouse stays on this node.
    if not waiting then
        if crafting then self.craftSatisfied = prof else self.gatherSatisfied = prof end
    end
    if #names > 0 then Print(L("GATHER_EQUIPPED", GearLabel(prof), table.concat(names, ", "))) end
end

-- Professions you carry crafting gear for (in the bags): only those are checked for a forge, anvil or campfire nearby.
-- Worked out again when your bags or gear change.
function addon:CraftGearProfessions()
    if self.craftOwned then return self.craftOwned end
    local has = {}
    local fits = function(equipLocation)
        return equipLocation == "INVTYPE_TRINKET" or EQUIP_LOC_SLOTS[equipLocation] ~= nil
    end
    for _, item in ipairs(GetBagItems(fits)) do -- one look through the bags for every profession
        local info = BagGatherInfo(item.bag, item.bagSlot)
        if info and not info.boe and not info.unusable then
            for profession in pairs(CRAFT_WORDS) do
                if info.bonus[profession] then has[profession] = true end
            end
        end
    end
    -- What you are wearing counts too: once the Smelting Pants are on they are no longer in the bags, and the forge
    -- must still be watched or they would come off while you smelt.
    for _, slotID in ipairs(ALL_GEAR_SLOTS) do
        local info = GetInventoryItemID("player", slotID) and WornGatherInfo(slotID)
        if info then
            for profession in pairs(CRAFT_WORDS) do
                if info.bonus[profession] then has[profession] = true end
            end
        end
    end
    local owned = {}
    for profession in pairs(has) do owned[#owned + 1] = profession end
    table.sort(owned)
    self.craftOwned = owned
    return owned
end

local function SafeCall(func, ...)
    if not func then return nil end
    local ok, value = pcall(func, ...)
    if not ok or IsSecret(value) then return nil end
    return value
end

-- Recipes that need a forge or a campfire (their spell IDs), to ask the game whether you are standing at one: the
-- same check that lets you craft them. Smelt Copper, Tin, Bronze, Silver, Iron, Gold, Mithril, Truesilver, Thorium,
-- Dark Iron; Charred Wolf Meat, Roasted Boar Meat, Spiced Wolf Meat. More are learned from each profession's window
-- (TrinketMenuDB.focusRecipes).
local FOCUS_RECIPES = {
    [6] = { 2657, 3304, 2659, 2658, 3307, 3308, 10097, 10098, 16153, 14891 },
    [5] = { 2538, 2540, 2539 },
}
local REQUIREMENT_SPELL_FOCUS = (Enum and Enum.RecipeRequirementType and Enum.RecipeRequirementType.SpellFocus) or 0

-- The forge/anvil/campfire requirement of a recipe: true (you are at one), false (you are not), nil (it has none,
-- or the game does not say).
local function FocusRequirementMet(recipeID)
    local requirements = C_TradeSkillUI.GetRecipeRequirements and SafeCall(C_TradeSkillUI.GetRecipeRequirements, recipeID)
    if type(requirements) ~= "table" then return nil end
    for _, requirement in ipairs(requirements) do
        if type(requirement) == "table" and not IsSecret(requirement.type) and requirement.type == REQUIREMENT_SPELL_FOCUS
            and not IsSecret(requirement.met) then
            return requirement.met == true
        end
    end
end

-- With a profession window open: remember a few of its recipes that need a forge, anvil or campfire.
function addon:LearnFocusRecipes(profession)
    if not (C_TradeSkillUI.GetFilteredRecipeIDs and type(profession) == "number") then return end
    local ids = SafeCall(C_TradeSkillUI.GetFilteredRecipeIDs)
    if type(ids) ~= "table" then return end
    local learned = {}
    for index, recipeID in ipairs(ids) do
        if index > 300 or #learned >= 5 then break end
        if type(recipeID) == "number" and not IsSecret(recipeID) and FocusRequirementMet(recipeID) ~= nil then
            learned[#learned + 1] = recipeID
        end
    end
    if #learned > 0 then
        TrinketMenuDB.focusRecipes = TrinketMenuDB.focusRecipes or {}
        TrinketMenuDB.focusRecipes[profession] = learned
    end
end

-- Are you at this profession's forge / anvil / campfire? true, false, or nil when the game gives no answer.
function addon:AtCraftFocus(profession)
    -- (Two separate lists, not { learned, builtIn }: with nothing learned yet, ipairs would stop at the empty first
    -- one and never look at the built-in recipes.)
    local learned = TrinketMenuDB.focusRecipes and TrinketMenuDB.focusRecipes[profession]
    for _, list in pairs({ learned = learned or {}, builtIn = FOCUS_RECIPES[profession] or {} }) do
        for _, recipeID in ipairs(list) do
            local met = FocusRequirementMet(recipeID)
            if met ~= nil then return met end -- the recipe's own requirement: the most reliable answer
        end
    end
    local near = SafeCall(C_TradeSkillUI.IsNearProfessionSpellFocus, profession)
    if near == true then return true end
    return nil
end

-- The profession whose crafting gear should be on now, or nil: a forge, an anvil or a campfire you are standing at
-- (for a profession you carry gear for), or the profession window you have open (unless its recipes say you walked
-- away from the forge).
function addon:CraftTarget()
    if not (TrinketMenuDB and TrinketMenuDB.craftSwap and C_TradeSkillUI) then return nil end
    for _, profession in ipairs(self:CraftGearProfessions()) do
        if self:AtCraftFocus(profession) == true then return profession end
    end
    if self.tradeSkillOpen then
        local info = SafeCall(C_TradeSkillUI.GetBaseProfessionInfo)
        local profession = type(info) == "table" and info.profession
        if type(profession) == "number" and not IsSecret(profession) and CRAFT_WORDS[profession] then
            -- The recipe list can take a moment to load: tried a few times while the window is open.
            local learned = TrinketMenuDB.focusRecipes and TrinketMenuDB.focusRecipes[profession]
            if not learned and (self.focusLearnTries or 0) < 10 then
                self.focusLearnTries = (self.focusLearnTries or 0) + 1
                self:LearnFocusRecipes(profession)
            end
            if self:AtCraftFocus(profession) ~= false then return profession end
        end
    end
end

function addon:SetCraftSwap(enabled)
    TrinketMenuDB.craftSwap = enabled and true or false
    Print(TrinketMenuDB.craftSwap and L("CRAFT_ON") or L("CRAFT_OFF"))
    if TrinketMenuDB.craftSwap then
        gatherInfoCache = {}
        self.craftOwned = nil
        if #self:CraftGearProfessions() == 0 then Print(L("CRAFT_NONE")) end
    end
    self:UpdateOptionsText()
end

function addon:CraftSummary()
    gatherInfoCache = {}
    self.craftOwned = nil
    local lines = {}
    for profession = 0, 9 do
        if CRAFT_WORDS[profession] then
            local names = {}
            for _, found in ipairs(self:GatherItems(profession)) do
                names[#names + 1] = (found.entry.name or L("ITEM_N", found.entry.id)) .. " (" .. found.bonus .. ")"
            end
            if #names > 0 then lines[#lines + 1] = L("GATHER_LIST", L("CRAFT_" .. profession), table.concat(names, ", ")) end
        end
    end
    return lines
end

function addon:ListCraftItems()
    local lines = self:CraftSummary()
    if #lines == 0 then
        Print(L("CRAFT_NONE"))
    else
        for _, line in ipairs(lines) do Print(line) end
    end
end

-- Done gathering (or crafting): what you wore before goes back on, in the slots isDone(saved) says are done (all when
-- it is nil). A slot you changed yourself meanwhile is left as it is.
function addon:GatherOff(isDone)
    local restore = TrinketMenuDB.gatherRestore
    if not restore then return end
    if (InCombatLockdown and InCombatLockdown()) or PlayerIsDead() or HandsAreBusy() or PlayerIsCasting()
        or (self.swapRefusedUntil and GetTime() < self.swapRefusedUntil) then
        return
    end
    self.gatherBackTries = self.gatherBackTries or {}
    local names = {}
    for slotID, saved in pairs(restore) do
        local current = GetInventoryItemID("player", slotID)
        local now = GetTime()
        if (saved.sentAt and now - saved.sentAt < SWAP_SENT_WAIT and current ~= saved.gather)
            or (saved.backAt and now - saved.backAt < SWAP_SENT_WAIT and current ~= saved.id) then
            -- a swap for this slot was just sent and the server has not answered yet: what the slot shows now is not
            -- the final word (it may still show your own item), so nothing is decided until it arrives
        elseif isDone and not isDone(saved) and current == saved.gather then
            -- still in use (you are still at the campfire, or the mouse is still on the node): left on
        elseif current == saved.id then
            restore[slotID] = nil -- already back
        elseif current == nil and self:JustLoggedIn() then
            -- just logged in: your gear is not known yet
        elseif current ~= saved.gather or not saved.id then
            restore[slotID] = nil -- you changed it yourself, or the slot was empty before
        elseif not SlotIsBusy(slotID) then
            local bag, bagSlot = FindItemInBags(saved.id)
            local worn
            for _, otherSlot in ipairs(ALL_GEAR_SLOTS) do
                if otherSlot ~= slotID and GetInventoryItemID("player", otherSlot) == saved.id then worn = otherSlot end
            end
            local tries = self.gatherBackTries[slotID] or 0
            if (not bag and not worn) or tries >= GATHER_SWAP_TRIES then
                restore[slotID] = nil -- that item is gone
            else
                self.gatherBackTries[slotID] = tries + 1
                local name, link, quality, _, _, _, _, _, _, icon = GetItemInfo(saved.id)
                local entry = worn and EquippedEntry(saved.id, worn, slotID) or {
                    id = saved.id, name = name or L("ITEM_N", saved.id), link = link, quality = quality,
                    icon = icon or GetBagItemIcon(bag, bagSlot), bag = bag, bagSlot = bagSlot,
                }
                local sent = self:Equip(entry, slotID)
                if sent then saved.backAt, saved.sentAt = now, nil end -- now travelling the other way
                if sent and tries == 0 then names[#names + 1] = entry.name end
            end
        end
    end
    if not next(restore) then
        TrinketMenuDB.gatherRestore = nil
        self.gatherBackTries = nil
    end
    if #names > 0 then
        Print(L("GATHER_RESTORED", table.concat(names, ", ")))
        self.craftSatisfied, self.gatherSatisfied = nil, nil -- a slot is free again: still-active gear may want it
    end
end

-- Optional ("when you are close"): the node next to you, without the mouse. The game itself picks the closest thing
-- you could interact with ("softinteract": an ore vein, an herb, a corpse to skin), from about the distance you can
-- gather from, with its soft interact targeting on (the SoftTargetInteract setting, turned on with the option).
function addon:GatherTargetNearby()
    if not (TrinketMenuDB and TrinketMenuDB.gatherNearby) then return nil end
    local token = "softinteract"
    local okObject, isObject = pcall(UnitIsGameObject or function() return false end, token)
    if not okObject or IsSecret(isObject) then return nil end
    if not isObject then
        -- a creature: only a dead one (a living vendor "<Mining Supplies>" is not a node)
        local okExists, exists = pcall(UnitExists, token)
        if not okExists or IsSecret(exists) or not exists then return nil end
        local okDead, dead = pcall(UnitIsDead or function() return false end, token)
        if not okDead or IsSecret(dead) or not dead then return nil end
    end
    PrepareGatherWords()
    if isObject then
        local okName, name = pcall(UnitName, token)
        if okName and type(name) == "string" and not IsSecret(name) then
            local prof = NodeNameProfession(name)
            if prof then return prof end
        end
    end
    if C_TooltipInfo and C_TooltipInfo.GetUnit then
        local ok, data = pcall(C_TooltipInfo.GetUnit, token)
        if ok and type(data) == "table" and type(data.lines) == "table" then
            for index, line in ipairs(data.lines) do
                local text = ReadableText(line.leftText)
                if text then
                    local prof = (index == 1 and isObject and NodeNameProfession(text)) or (index > 1 and NodeLineProfession(text))
                    if prof then return prof end
                end
            end
        end
    end
end

-- The node you are dealing with: the one under the mouse, or (with the option) the one next to you.
function addon:GatherTarget()
    return self:GatherTargetUnderMouse() or self:GatherTargetNearby()
end

-- The option: on, it also turns on the game's soft interact targeting for mouse and keyboard if it was off (what it
-- was is kept and given back when the option is turned off).
function addon:SetGatherNearby(enabled)
    TrinketMenuDB.gatherNearby = enabled and true or false
    local get = (C_CVar and C_CVar.GetCVar) or GetCVar
    local set = (C_CVar and C_CVar.SetCVar) or SetCVar
    if get and set then
        local okGet, current = pcall(get, "SoftTargetInteract")
        current = okGet and tonumber(current) or nil
        if enabled and current and current ~= 2 and current ~= 3 then
            TrinketMenuDB.softInteractBefore = current
            pcall(set, "SoftTargetInteract", current == 1 and "3" or "2")
        elseif not enabled and TrinketMenuDB.softInteractBefore ~= nil then
            pcall(set, "SoftTargetInteract", tostring(TrinketMenuDB.softInteractBefore))
            TrinketMenuDB.softInteractBefore = nil
        end
    end
    if enabled and not TrinketMenuDB.gatherSwap then self:SetGatherSwap(true) end
    Print(TrinketMenuDB.gatherNearby and L("GATHER_NEAR_ON") or L("GATHER_NEAR_OFF"))
    self:OnWorldCursor()
    self:UpdateOptionsText()
end

-- WORLD_CURSOR_TOOLTIP_UPDATE: the mouse went onto or off something in the world (PLAYER_SOFT_INTERACT_CHANGED:
-- the node next to you changed).
function addon:OnWorldCursor()
    if not (TrinketMenuDB and TrinketMenuDB.gatherSwap) then
        self.gatherHover = nil
        return
    end
    local prof = self:GatherTarget()
    if prof ~= self.gatherHover then self.gatherTries = nil end -- a new node: fresh tries
    self.gatherHover = prof
    self.gatherSatisfied = nil
    if prof then
        self.gatherLastActive = GetTime()
        self:GatherOn(prof)
    end
end

-- Checked twice a second with the mount trinket: keeps the gear on while you gather, puts yours back after.
function addon:CheckGather()
    if not TrinketMenuDB then return end
    local now = GetTime()
    -- Checked again in case the game did not say the mouse left (the node was gathered, or the mouse went onto
    -- the interface): otherwise your gear would never come back.
    if self.gatherHover and self:GatherTarget() ~= self.gatherHover then
        self.gatherHover, self.gatherSatisfied = nil, nil
    end
    -- next to a node without the game saying so (it only tells when the closest thing changes)
    if not self.gatherHover and TrinketMenuDB.gatherSwap and TrinketMenuDB.gatherNearby and self:GatherTargetNearby() then
        self:OnWorldCursor()
    end
    -- Crafting gear: at a forge, an anvil or a campfire (or with that profession's window open).
    local craft = self:CraftTarget()
    if craft ~= self.craftTarget then self.craftTries, self.craftSatisfied = nil, nil end -- somewhere new: fresh tries
    self.craftTarget = craft

    -- The two reasons are kept apart, so a campfire next to an ore vein works: the mining gear comes back 2 s after
    -- the mouse leaves the ore even if you are still at the fire, and the cooking gear when you leave the fire.
    local restore = TrinketMenuDB.gatherRestore
    local hasGather, hasCraft = false, false
    for _, saved in pairs(restore or {}) do
        if saved.reason == "craft" then hasCraft = true else hasGather = true end
    end
    local casting = PlayerIsCasting()
    local looting = GatheringBusy() and not casting
    if self.gatherHover or (hasGather and (looting or (casting and not craft))) then self.gatherLastActive = now end
    if craft or (hasCraft and casting) then self.craftLastActive = now end
    local gatherDone = not self.gatherHover and now - (self.gatherLastActive or 0) >= GATHER_LINGER
    local craftDone = not craft and now - (self.craftLastActive or 0) >= GATHER_LINGER

    -- The node under the mouse wins a slot both want; the crafting gear waits until you are done with the node, then
    -- takes it straight from the gathering item (one swap).
    if self.gatherHover and TrinketMenuDB.gatherSwap and self.gatherSatisfied ~= self.gatherHover then
        self:GatherOn(self.gatherHover) -- it may have had to wait (a cast, a refused swap): tried until it is all on
    end
    if craft and self.craftSatisfied ~= craft then
        local keep
        if not gatherDone then
            keep = {}
            for slotID, saved in pairs(TrinketMenuDB.gatherRestore or {}) do
                if saved.reason ~= "craft" then keep[slotID] = true end
            end
        end
        self:GatherOn(craft, true, keep)
    end

    if not TrinketMenuDB.gatherRestore then return end
    -- Mounted: done with crafting; the gathering gear stays while the mouse is on a node and comes back a few
    -- seconds after (riding over ore and herbs keeps it on; the mount trinket waits until it is back).
    local mounted = IsMounted and IsMounted()
    self:GatherOff(function(saved)
        if saved.reason == "craft" then return mounted or craftDone end
        return gatherDone
    end)
end

function addon:SetGatherSwap(enabled)
    TrinketMenuDB.gatherSwap = enabled and true or false
    Print(TrinketMenuDB.gatherSwap and L("GATHER_ON") or L("GATHER_OFF"))
    if TrinketMenuDB.gatherSwap then
        gatherInfoCache = {}
        local any = false
        for _, prof in ipairs(GATHER_PROFESSIONS) do
            if #self:GatherItems(prof) > 0 then any = true end
        end
        if not any then Print(L("GATHER_NONE")) end
    else
        self.gatherHover = nil
    end
    self:UpdateOptionsText()
end

-- The gathering items found, per profession (also shown in the option's tooltip).
function addon:GatherSummary()
    gatherInfoCache = {}
    local lines = {}
    for _, prof in ipairs(GATHER_PROFESSIONS) do
        local names = {}
        for _, found in ipairs(self:GatherItems(prof)) do
            local bonus = found.bonus == self.LOTUS_CLAW_BONUS and "Lotus Claw" or ("+" .. found.bonus)
            names[#names + 1] = (found.entry.name or L("ITEM_N", found.entry.id)) .. " (" .. bonus .. ")"
        end
        if #names > 0 then lines[#lines + 1] = L("GATHER_LIST", L("PROF_" .. prof:upper()), table.concat(names, ", ")) end
    end
    return lines
end

function addon:ListGatherItems()
    local lines = self:GatherSummary()
    if #lines == 0 then
        Print(L("GATHER_NONE"))
    else
        for _, line in ipairs(lines) do Print(line) end
    end
end

-- ============================================================
-- WAIT FOR A TRINKET'S EFFECT (auto-rotation)
-- ============================================================
-- Taking some trinkets off ends their effect (Transformative Cocoon), so the rotation leaves a used trinket on
-- while its effect lasts, and for the optional swap delay. The wait has a cap so a long buff does not stop the
-- rotation for half an hour.
local MAX_EFFECT_WAIT = 180
local USE_GRACE = 1.5   -- the buff can show up a moment after the cooldown starts
local MAX_SWAP_DELAY = 120

local function SameValue(a, b)
    if IsSecret(a) or IsSecret(b) then return false end
    return a ~= nil and a == b
end

-- A buff on you from this trinket: the one named like its "Use:" spell, or one of your own short buffs that
-- started when the trinket was used (effects named differently from the item spell).
local function TrinketBuffActive(spellName, spellID, usedAt)
    local getAura = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    if getAura and spellID and not IsSecret(spellID) then
        local ok, aura = pcall(getAura, spellID)
        if ok and (IsSecret(aura) or aura ~= nil) then return true end
    end
    local getBuff = C_UnitAuras and C_UnitAuras.GetBuffDataByIndex
    for i = 1, 40 do
        local name, auraID, duration, expires, source
        if getBuff then
            local ok, aura = pcall(getBuff, "player", i)
            if not ok or (not IsSecret(aura) and aura == nil) then break end
            if not IsSecret(aura) then
                name, auraID, duration, expires, source = aura.name, aura.spellId, aura.duration, aura.expirationTime,
                    aura.sourceUnit
            end
        elseif UnitBuff then
            local ok, n, _, _, _, d, e, s, _, _, id = pcall(UnitBuff, "player", i)
            if not ok or (not IsSecret(n) and n == nil) then break end
            name, auraID, duration, expires, source = n, id, d, e, s
        else
            break
        end
        if SameValue(name, spellName) or SameValue(auraID, spellID) then return true end
        if usedAt and SameValue(source, "player") and not IsSecret(duration) and not IsSecret(expires)
            and type(duration) == "number" and type(expires) == "number" and duration > 0 and duration <= 60
            and math.abs((expires - duration) - usedAt) <= 0.5 then
            return true
        end
    end
    return false
end

-- ============================================================
-- PER-TRINKET SETTINGS, PER-SLOT SWITCH, PAUSE, PROFILES
-- ============================================================
-- TrinketMenuDB.itemStats[itemID] = { delay = seconds, priority = true, keep = true }
--   delay: this trinket stays on at least this long after you use it (the general swap delay also counts).
--   priority: it comes back as soon as it is ready, even if the trinket you wear is ready too.
--   keep: while you wear it, the rotation leaves that slot alone until you use it.
local MAX_PROFILES = 10

function addon:GetItemStats(itemID)
    local all = TrinketMenuDB and TrinketMenuDB.itemStats
    return (itemID and all and all[itemID]) or {}
end

function addon:SetItemStat(itemID, key, value)
    if not itemID then return end
    TrinketMenuDB.itemStats = TrinketMenuDB.itemStats or {}
    local stats = TrinketMenuDB.itemStats[itemID] or {}
    if value == false or value == 0 then value = nil end
    stats[key] = value
    TrinketMenuDB.itemStats[itemID] = next(stats) and stats or nil
    self:RefreshQueuePanel()
end

-- The rotation of one trinket slot can be switched off (the general switch is TrinketMenuDB.autoQueueEnabled).
function addon:IsSlotQueueOn(slotID)
    local slots = TrinketMenuDB and TrinketMenuDB.autoQueueSlots
    return not (slots and slots[slotID] == false)
end

function addon:SetSlotQueue(slotID, enabled, always)
    TrinketMenuDB.autoQueueSlots = TrinketMenuDB.autoQueueSlots or {}
    TrinketMenuDB.autoQueueSlots[slotID] = enabled and true or false
    Print(L(enabled and "SLOT_QUEUE_ON" or "SLOT_QUEUE_OFF", SlotLabel(slotID)), always)
    if enabled and not TrinketMenuDB.autoQueueEnabled then Print(L("SLOT_QUEUE_MASTER_OFF"), always) end
    self:UpdateOptionsText()
    self:RefreshQueuePanel()
    self:UpdateHoldBadges()
end

-- Is the rotation of this trinket slot running right now (switched on, with a list, not paused)?
function addon:SlotRotationRuns(slotID)
    local list = TrinketMenuDB.autoQueue and TrinketMenuDB.autoQueue[slotID]
    return TrinketMenuDB.autoQueueEnabled == true and self:IsSlotQueueOn(slotID) and list ~= nil and #list > 0
        and not (self.queuePaused and self.queuePaused[slotID])
end

-- Alt+right-click on a trinket slot of the bar (the original TrinketMenu's Alt+click):
-- - a trinket held until you use it (the lock): let go, the rotation goes on;
-- - rotation running: switched off for that slot;
-- - rotation off or paused: switched on for that slot (with the general switch off, only this slot starts).
function addon:ToggleSlotRotation(slotID)
    if not self:IsRotationSlot(slotID) then return end
    -- the rings (on the gear bar, 1.9.3) only once their rotation is switched on
    if self:IsRingSlot(slotID) and not self:RingRotationOn() then
        Print(L("RING_ROTATION_NEEDED"), true)
        return
    end
    local list = TrinketMenuDB.autoQueue and TrinketMenuDB.autoQueue[slotID]
    if not (list and #list > 0) then
        Print(L("SLOT_QUEUE_EMPTY", SlotLabel(slotID)), true)
        return
    end
    if self:SlotRotationRuns(slotID) then
        local worn = GetInventoryItemID("player", slotID)
        if worn and self:IsHeld(slotID, worn) then
            self:ResumeRotation(slotID)
        else
            self:SetSlotQueue(slotID, false, true)
        end
        return
    end
    if not TrinketMenuDB.autoQueueEnabled then
        TrinketMenuDB.autoQueueEnabled = true
        local other = self:RotationPartner(slotID)
        local otherList = TrinketMenuDB.autoQueue[other]
        if otherList and #otherList > 0 then
            TrinketMenuDB.autoQueueSlots = TrinketMenuDB.autoQueueSlots or {}
            TrinketMenuDB.autoQueueSlots[other] = false
        end
    end
    if self.queuePaused then self.queuePaused[slotID] = nil end
    self:SetSlotQueue(slotID, true, true)
    self:ResumeRotation(slotID, true)
end

-- Pause/resume for macros (not saved: a /reload resumes it). slotID nil = both.
function addon:SetQueuePaused(slotID, paused)
    self.queuePaused = self.queuePaused or {}
    for _, id in ipairs(self.ROTATION_SLOTS) do
        if not slotID or slotID == id then self.queuePaused[id] = paused or nil end
    end
    local which = slotID and SlotLabel(slotID) or L("BOTH_TRINKETS")
    Print(L(paused and "QUEUE_PAUSED" or "QUEUE_RESUMED", which))
    -- resuming also lets go of a trinket held until used
    if not paused then self:ResumeRotation(slotID, true) end
end

-- A trinket you equip yourself from the list: with "Stop the rotation when I swap by hand", that slot's
-- rotation switches off. Called before the swap.
function addon:ManualSwap(slotID, item)
    if not self:IsRotationSlot(slotID) then return end
    self.handWorn = self.handWorn or {}
    self.handWorn[slotID] = item and item.id or nil
    if self.released then self.released[slotID] = nil end
    if self.autoQueued then self.autoQueued[slotID] = nil end
    if TrinketMenuDB.stopOnSwap and TrinketMenuDB.autoQueueEnabled and self:IsSlotQueueOn(slotID)
        and TrinketMenuDB.autoQueue and TrinketMenuDB.autoQueue[slotID] and #TrinketMenuDB.autoQueue[slotID] > 0 then
        self:SetSlotQueue(slotID, false)
    end
end

function addon:SetStopOnSwap(enabled)
    TrinketMenuDB.stopOnSwap = enabled and true or false
    Print(L(enabled and "STOP_ON_SWAP_ON" or "STOP_ON_SWAP_OFF"))
    self:UpdateOptionsText()
end

-- Profiles: saved queue lists by name, loaded into either slot.
local function FindProfile(name)
    local lower = (name or ""):lower()
    for index, profile in ipairs(TrinketMenuDB.queueProfiles or {}) do
        if profile.name:lower() == lower then return index, profile end
    end
end

function addon:SaveQueueProfile(name, slotID)
    name = (name or ""):match("^%s*(.-)%s*$")
    if name == "" then Print(L("PROFILE_USAGE")) return false end
    TrinketMenuDB.queueProfiles = TrinketMenuDB.queueProfiles or {}
    local list = TrinketMenuDB.autoQueue and TrinketMenuDB.autoQueue[slotID] or {}
    local index = FindProfile(name)
    if not index and #TrinketMenuDB.queueProfiles >= MAX_PROFILES then
        Print(L("PROFILE_FULL", MAX_PROFILES))
        return false
    end
    local copy = {}
    for i, id in ipairs(list) do copy[i] = id end
    -- (1.9.3) a ring queue is marked, so it only loads into a ring slot (and a trinket queue into a trinket slot)
    local saved = { name = name, ids = copy, kind = self:IsRingSlot(slotID) and "ring" or nil }
    if index then TrinketMenuDB.queueProfiles[index] = saved else table.insert(TrinketMenuDB.queueProfiles, saved) end
    Print(L("PROFILE_SAVED", name, #copy))
    self:RefreshProfiles()
    return true
end

function addon:LoadQueueProfile(name, slotID)
    local _, profile = FindProfile(name)
    if not profile then Print(L("PROFILE_NOT_FOUND", tostring(name))) return false end
    if (profile.kind == "ring") ~= self:IsRingSlot(slotID) then
        Print(L(profile.kind == "ring" and "PROFILE_IS_RINGS" or "PROFILE_IS_TRINKETS", profile.name, SlotLabel(slotID)), true)
        return false
    end
    TrinketMenuDB.autoQueue = TrinketMenuDB.autoQueue or {}
    local copy = {}
    for i, id in ipairs(profile.ids) do copy[i] = id end
    TrinketMenuDB.autoQueue[slotID] = copy
    Print(L("PROFILE_LOADED", profile.name, SlotLabel(slotID)))
    self:RefreshQueuePanel()
    self:RefreshItemMenu()
    self:CheckAutoQueue(true)
    return true
end

function addon:DeleteQueueProfile(name)
    local index, profile = FindProfile(name)
    if not index then Print(L("PROFILE_NOT_FOUND", tostring(name))) return end
    table.remove(TrinketMenuDB.queueProfiles, index)
    Print(L("PROFILE_DELETED", profile.name))
    self:RefreshProfiles()
end

function addon:ListQueueProfiles()
    local names = {}
    for _, profile in ipairs(TrinketMenuDB.queueProfiles or {}) do names[#names + 1] = profile.name end
    Print(#names > 0 and L("PROFILE_LIST", table.concat(names, ", ")) or L("PROFILE_NONE"))
end

-- Queues by role: the trinkets you carry that look made for DPS, tanking or healing, read from their stats and
-- their Use / Equip text (English and Spanish clients). A trinket can count for more than one role (spell power is
-- damage and healing on Forever).
local ROLE_WORDS = {
    tank = { "defense", "dodge", "parry", "block", "absorb", "maximum health", "stamina", "threat", "damage taken",
             "armor by", "increases armor", "increases your armor",
             "defensa", "esquiv", "parar", "bloque", "absorbe", "salud m", "aguante", "amenaza", "recibido",
             "armadura en", "aumenta la armadura", "aumenta tu armadura" },
    heal = { "healing", "heal", "mana", "spirit",
             "sanaci", "curaci", "sana ", "man\195\161", "esp\195\173ritu" },
    dps = { "attack power", "critical", "to hit", "attack speed", "haste", "agility", "strength", "spell damage",
            "damage done", "damage and healing", "damage by", "armor penetration", "ignore", "poison", "deals",
            "chance on hit", "extra attack",
            "poder de ataque", "cr\195\173tico", "golpear", "velocidad de ataque", "celeridad", "agilidad", "fuerza",
            "da\195\177o de hechizos", "da\195\177o y la sanaci", "da\195\177o infligido", "penetraci",
            "ignora", "veneno", "inflige", "ataque adicional" },
}
local ROLE_STATS = { -- C_Item.GetItemStats keys (part of the name)
    tank = { "STAMINA", "DEFENSE", "DODGE", "PARRY", "BLOCK", "ARMOR" },
    heal = { "SPIRIT", "MANA", "HEALING", "SPELL_POWER", "INTELLECT" },
    dps = { "AGILITY", "STRENGTH", "ATTACK_POWER", "CRIT", "HIT", "HASTE", "SPELL_DAMAGE", "SPELL_POWER" },
}

local function TrinketText(itemID)
    local parts = {}
    if C_TooltipInfo and C_TooltipInfo.GetItemByID then
        local ok, data = pcall(C_TooltipInfo.GetItemByID, itemID)
        if ok and type(data) == "table" and type(data.lines) == "table" then
            for index, line in ipairs(data.lines) do
                local text = line.leftText
                -- the name (first line) is left out: "Talisman of ..." says nothing about the role
                if index > 1 and type(text) == "string" and not IsSecret(text) then parts[#parts + 1] = text:lower() end
            end
        end
    end
    return table.concat(parts, "\n")
end

local function RoleScores(itemID, link)
    local scores = { tank = 0, heal = 0, dps = 0 }
    local text = TrinketText(itemID)
    -- "armor penetration" / "ignore ... armor" is DPS, not tank
    local tankText = text:gsub("armor penetration", ""):gsub("ignore[^\n]-armor", ""):gsub("penetraci[^\n]-armadura", "")
    for role, words in pairs(ROLE_WORDS) do
        local where = role == "tank" and tankText or text
        for _, word in ipairs(words) do
            if where:find(word, 1, true) then scores[role] = scores[role] + 1 end
        end
    end
    local getStats = C_Item and C_Item.GetItemStats
    if getStats and link then
        local ok, stats = pcall(getStats, link)
        if ok and type(stats) == "table" then
            for key in pairs(stats) do
                if type(key) == "string" then
                    for role, names in pairs(ROLE_STATS) do
                        for _, name in ipairs(names) do
                            if key:find(name, 1, true) then scores[role] = scores[role] + 1 break end
                        end
                    end
                end
            end
        end
    end
    return scores
end
addon.RoleScores = RoleScores

local ROLE_ALIASES = { dps = "dps", damage = "dps", tank = "tank", tanque = "tank", heal = "heal", healer = "heal",
                       healing = "heal", sanador = "heal" }
local ROLE_KEYS = { dps = "DPS", tank = "TANK", heal = "HEAL" }

function addon:FillQueueForRole(role, slotID)
    role = ROLE_ALIASES[tostring(role or ""):lower()]
    if not role then Print(L("ROLE_USAGE")) return false end
    if not self:IsRotationSlot(slotID) then slotID = 13 end
    local picked = {}
    for _, item in ipairs(self:QueueCandidates(slotID)) do
        if item.id then
            local link = item.link or select(2, GetItemInfo(item.id))
            local score = RoleScores(item.id, link)[role]
            if score > 0 then
                local level = select(4, GetItemInfo(item.id))
                picked[#picked + 1] = { id = item.id, name = item.name, score = score, use = ItemHasUse(item.id),
                                        level = (type(level) == "number" and not IsSecret(level)) and level or 0 }
            end
        end
    end
    local roleName = L("ROLE_NAME_" .. ROLE_KEYS[role])
    if #picked == 0 then
        Print(L("ROLE_NONE", roleName, SlotLabel(slotID)))
        return false
    end
    table.sort(picked, function(a, b)
        if a.use ~= b.use then return a.use end
        if a.score ~= b.score then return a.score > b.score end
        if a.level ~= b.level then return a.level > b.level end
        return (a.name or "") < (b.name or "")
    end)
    local ids, names = {}, {}
    for index, entry in ipairs(picked) do
        ids[index] = entry.id
        names[index] = entry.name
    end
    TrinketMenuDB.autoQueue = TrinketMenuDB.autoQueue or {}
    TrinketMenuDB.autoQueue[slotID] = ids
    Print(L("ROLE_FILLED", roleName, SlotLabel(slotID), #ids, table.concat(names, ", ")))
    self:RefreshQueuePanel()
    self:RefreshItemMenu()
    self:CheckAutoQueue(true)
    return true
end

-- Queues per equipment manager set (Xantten: one queue for DPS, another for tank). "Link" keeps the queues both
-- trinkets have now for that set; putting the set on (the game's equipment manager) loads them again. Kept per
-- character, by set name (TrinketMenuDB is shared by the whole account, and each character has its own sets).
local function CharacterKey()
    local name, realm = UnitName and UnitName("player"), GetRealmName and GetRealmName()
    if IsSecret(name) or IsSecret(realm) or type(name) ~= "string" then return nil end
    return name .. "-" .. tostring(realm or "")
end

function addon:EquipmentSets()
    local sets = {}
    local api = C_EquipmentSet
    if not (api and api.GetEquipmentSetIDs and api.GetEquipmentSetInfo) then return sets end
    local ok, ids = pcall(api.GetEquipmentSetIDs)
    if not ok or type(ids) ~= "table" then return sets end
    for _, setID in ipairs(ids) do
        local okInfo, name = pcall(api.GetEquipmentSetInfo, setID)
        if okInfo and not IsSecret(name) and type(name) == "string" and name ~= "" then
            sets[#sets + 1] = { id = setID, name = name }
        end
    end
    table.sort(sets, function(a, b) return a.name:lower() < b.name:lower() end)
    return sets
end

function addon:SetQueues(create)
    local me = CharacterKey()
    if not me then return nil end
    local all = TrinketMenuDB.setQueues
    if not all then
        if not create then return nil end
        all = {}
        TrinketMenuDB.setQueues = all
    end
    if not all[me] and create then all[me] = {} end
    return all[me]
end

local function Trimmed(text)
    return ((text or ""):match("^%s*(.-)%s*$"))
end

local function FindSet(name)
    local lower = Trimmed(name):lower()
    for _, set in ipairs(addon:EquipmentSets()) do
        if set.name:lower() == lower then return set end
    end
end

local function CopyIDs(list)
    local copy = {}
    for i, id in ipairs(list or {}) do copy[i] = id end
    return copy
end

function addon:LinkSetQueues(setName)
    local set = FindSet(setName)
    if not set then Print(L("SET_QUEUES_NOT_FOUND", tostring(setName))) return false end
    local mine = self:SetQueues(true)
    if not mine then return false end
    local queues = TrinketMenuDB.autoQueue or {}
    local saved = { [13] = CopyIDs(queues[13]), [14] = CopyIDs(queues[14]) }
    -- the rings' queues too, when they have something (1.9.2)
    for _, ring in ipairs({ 11, 12 }) do
        if queues[ring] and #queues[ring] > 0 then saved[ring] = CopyIDs(queues[ring]) end
    end
    mine[set.name] = saved
    Print(L("SET_QUEUES_SAVED", set.name, #saved[13], #saved[14]))
    if saved[11] or saved[12] then
        Print(L("SET_QUEUES_SAVED_RINGS", #(saved[11] or {}), #(saved[12] or {})))
    elseif self:RingRotationOn() then
        Print(L("SET_QUEUES_NO_RINGS"))
    end
    self:RefreshProfiles()
    return true
end

function addon:ForgetSetQueues(setName)
    local mine = self:SetQueues(false)
    local lower = Trimmed(setName):lower()
    for name in pairs(mine or {}) do
        if name:lower() == lower then
            mine[name] = nil
            local all = TrinketMenuDB.setQueues
            if not next(mine) then all[CharacterKey()] = nil end
            if not next(all) then TrinketMenuDB.setQueues = nil end
            Print(L("SET_QUEUES_FORGOT", name))
            self:RefreshProfiles()
            return true
        end
    end
    Print(L("SET_QUEUES_NOT_FOUND", tostring(setName)))
    return false
end

function addon:ListSetQueues()
    local names = {}
    for name in pairs(self:SetQueues(false) or {}) do names[#names + 1] = name end
    table.sort(names)
    Print(#names > 0 and L("SET_QUEUES_LIST", table.concat(names, ", ")) or L("SET_QUEUES_LIST_NONE"))
end

-- EQUIPMENT_SWAP_FINISHED(result, setID): a set went on; if it has queues linked, they replace both slots' queues.
function addon:OnEquipmentSetEquipped(result, setID)
    if IsSecret(result) or IsSecret(setID) or result == false or setID == nil then return end
    local mine = self:SetQueues(false)
    if not mine then return end
    local name
    for _, set in ipairs(self:EquipmentSets()) do
        if set.id == setID then name = set.name break end
    end
    local saved = name and mine[name]
    if not saved then return end
    TrinketMenuDB.autoQueue = TrinketMenuDB.autoQueue or {}
    TrinketMenuDB.autoQueue[13] = CopyIDs(saved[13])
    TrinketMenuDB.autoQueue[14] = CopyIDs(saved[14])
    -- rings since 1.9.2 (a set linked before keeps the ring queues you have)
    if saved[11] then TrinketMenuDB.autoQueue[11] = CopyIDs(saved[11]) end
    if saved[12] then TrinketMenuDB.autoQueue[12] = CopyIDs(saved[12]) end
    Print(L("SET_QUEUES_LOADED", name))
    self:RefreshQueuePanel()
    self:RefreshItemMenu()
    self:CheckAutoQueue(true)
end

-- (1.9.4) A trinket that summoned a totem (Enamored Water Spirit...): taking it off dismisses the totem, and a totem
-- is not a buff, so "wait for its effect" did not see it and swapped it away at once (kAldown). True while a totem
-- put down within a few seconds of the trinket's use is still up.
function addon:TrinketTotemUp(usedAt)
    if not (GetTotemInfo and usedAt) then return false end
    local now = GetTime()
    for totemSlot = 1, (tonumber(MAX_TOTEMS) or 4) do
        local ok, haveTotem, _, startTime, duration = pcall(GetTotemInfo, totemSlot)
        if ok and not IsSecret(haveTotem) and haveTotem and not IsSecret(startTime) and not IsSecret(duration)
            and type(startTime) == "number" and type(duration) == "number" and startTime > 0
            and math.abs(startTime - usedAt) <= 3 and startTime + duration > now then
            return true
        end
    end
    return false
end

-- True when the rotation must leave the trinket in this slot on for now.
function addon:ShouldKeepTrinket(slotID, itemID)
    if not itemID then return false end
    local start, duration = GetInventoryItemCooldown("player", slotID)
    if IsSecret(start) or IsSecret(duration) then return true end
    local usedAt
    if start and duration and duration > 1.5 and start > 0 then usedAt = start end
    local sinceUse = usedAt and (GetTime() - usedAt)
    local delay = math.max(tonumber(TrinketMenuDB.swapDelay) or 0, tonumber(self:GetItemStats(itemID).delay) or 0)
    if sinceUse and sinceUse < delay then return true end
    if TrinketMenuDB.waitForEffect == false or not ItemHasUse(itemID) then return false end
    if PlayerIsCasting() then return true end
    -- its totem, for as long as it lasts (it may last longer than an effect is waited for)
    if sinceUse and self:TrinketTotemUp(usedAt) then return true end
    if not sinceUse or sinceUse >= MAX_EFFECT_WAIT then return false end
    if sinceUse < USE_GRACE then return true end
    local getItemSpell = (C_Item and C_Item.GetItemSpell) or _G.GetItemSpell
    local spellName, spellID = getItemSpell(itemID)
    return TrinketBuffActive(spellName, spellID, usedAt)
end

function addon:SetWaitForEffect(enabled)
    TrinketMenuDB.waitForEffect = enabled and true or false
    Print(TrinketMenuDB.waitForEffect and L("WAIT_EFFECT_ON") or L("WAIT_EFFECT_OFF"))
    self:UpdateOptionsText()
end

function addon:SetSwapDelay(value)
    local seconds = tonumber(value)
    if not seconds or seconds < 0 or seconds > MAX_SWAP_DELAY then
        Print(L("SWAP_DELAY_USAGE", MAX_SWAP_DELAY))
        self:UpdateOptionsText()
        return
    end
    seconds = math.floor(seconds + 0.5)
    TrinketMenuDB.swapDelay = seconds > 0 and seconds or nil
    Print(seconds > 0 and L("SWAP_DELAY_SET", seconds) or L("SWAP_DELAY_OFF"))
    self:UpdateOptionsText()
end

-- Equipping an on-use trinket starts a 30 s cooldown anyway, so one with 30 s or less left counts as ready
-- (the original TrinketMenu does the same): it is ready as soon as one equipped right now would be.
local NEAR_READY = 30

-- You put this trinket on yourself (from the list) and have not given it back to the rotation.
function addon:IsHandPicked(slotID, itemID)
    return itemID ~= nil and self.handWorn ~= nil and self.handWorn[slotID] == itemID
end

-- The rotation leaves the worn trinket on until you use it (one with no "Use:" until you take it off or resume):
-- - "hand-picked only" (TrinketMenuDB.holdHandPicked): a trinket you put on yourself, whatever the queue says; one
--   the rotation put on is not held, not even with "Keep it on until I use it".
-- - otherwise: "Keep it on until I use it", or one you put on that is not in the queue.
-- Resume rotation (Alt+right-click, the lock on the slot, /trinketmenu resume) lets it go.
function addon:IsHeld(slotID, itemID, ready)
    if not itemID then return false end
    if self.released and self.released[slotID] == itemID then return false end
    if ready == nil then
        local remaining = GetCooldownRemaining(GetInventoryItemCooldown("player", slotID))
        ready = remaining ~= nil and remaining <= NEAR_READY
    end
    if ItemHasUse(itemID) and not ready then return false end -- used: the rotation goes on
    if TrinketMenuDB.holdHandPicked then return self:IsHandPicked(slotID, itemID) end
    return self:GetItemStats(itemID).keep or not self:GetAutoQueueRank(slotID, itemID)
end

-- A higher trinket that is ready may take this one's place even before it is used: it was given back to the
-- rotation, or (with "hand-picked only") the rotation put it on.
function addon:RotationMayReplace(slotID, itemID)
    if self.released and self.released[slotID] == itemID then return true end
    return TrinketMenuDB.holdHandPicked == true and not self:IsHandPicked(slotID, itemID)
end

-- Gives the slot back to the rotation: the trinket you put on yourself no longer stays until used.
function addon:ResumeRotation(slotID, quiet)
    for _, id in ipairs(self.ROTATION_SLOTS) do
        if not slotID or slotID == id then
            if self.handWorn then self.handWorn[id] = nil end
            self.released = self.released or {}
            self.released[id] = GetInventoryItemID("player", id)
        end
    end
    if self.queuePaused then
        if slotID then
            self.queuePaused[slotID] = nil
        else
            for id in pairs(self.queuePaused) do self.queuePaused[id] = nil end
        end
    end
    if not quiet then Print(L("ROTATION_RESUMED", slotID and SlotLabel(slotID) or L("BOTH_TRINKETS"))) end
    self:CheckAutoQueue(true)
    self:UpdateHoldBadges()
end

function addon:SetHoldHandPicked(enabled)
    TrinketMenuDB.holdHandPicked = enabled and true or false
    Print(L(enabled and "HOLD_HAND_ON" or "HOLD_HAND_OFF"))
    self:UpdateOptionsText()
    self:CheckAutoQueue(true)
    self:UpdateHoldBadges()
end

-- The little lock on a trinket slot while its trinket is held until used: click it to resume the rotation.
function addon:UpdateHoldBadges()
    for _, slotID in ipairs(self.ROTATION_SLOTS) do
        -- the trinkets on the trinket bar, the rings on the gear bar (1.9.3)
        local button = (self.slotButtons and self.slotButtons[slotID])
            or (self.gearFrame and self.gearFrame.buttons and self.gearFrame.buttons[slotID])
        local badge = button and button.holdBadge
        if badge then
            local list = TrinketMenuDB.autoQueue and TrinketMenuDB.autoQueue[slotID]
            local itemID = GetInventoryItemID("player", slotID)
            local shown = TrinketMenuDB.autoQueueEnabled and self:IsSlotQueueOn(slotID) and list and #list > 0
                and itemID ~= nil and self:IsHeld(slotID, itemID) or false
            if shown then badge:Show() else badge:Hide() end
        end
        -- Two small arrows in the bottom left corner while the slot's rotation runs.
        local icon = button and button.rotationIcon
        if icon then
            if self:SlotRotationRuns(slotID) then icon:Show() else icon:Hide() end
        end
    end
end

-- What the rotation would put in this slot now, or nil.
function addon:PickQueueTrinket(slotID, list, bagMap)
    local currentID = GetInventoryItemID("player", slotID)
    if currentID and IsInventoryItemLocked and IsInventoryItemLocked(slotID) then return nil end
    -- nil when the client hides the cooldown (secret value): the slot is skipped until it can be read.
    local remaining = GetCooldownRemaining(GetInventoryItemCooldown("player", slotID))
    if remaining == nil then return nil end
    -- The mount trinket stayed on after dismounting: the first one of the queue that is ready, or else the first
    -- one you have, is better than riding gear on foot.
    if self:IsLeftoverMountTrinket(slotID, currentID) and not self:GetAutoQueueRank(slotID, currentID) then
        local first
        for _, targetID in ipairs(list) do
            if bagMap[targetID] then
                first = first or bagMap[targetID]
                local rem = GetCooldownRemaining(GetItemCooldownInfo(targetID))
                if rem and rem <= NEAR_READY then return bagMap[targetID] end
            end
        end
        return first
    end
    -- Its effect is still on (or a swap delay is not over): taking it off would end it.
    if self:ShouldKeepTrinket(slotID, currentID) then return nil end

    local ready = remaining <= NEAR_READY
    local hasUse = currentID and ItemHasUse(currentID)
    if currentID and self:IsHeld(slotID, currentID, ready) then return nil end
    -- Given back to the rotation (or put on by it, with "hand-picked only"): a higher trinket that is ready takes
    -- its place even if this one was not used.
    local replaceable = currentID and self:RotationMayReplace(slotID, currentID)

    for _, targetID in ipairs(list) do
        if targetID == currentID then
            -- Ready again: only the trinkets above it may replace it (see below).
            if ready then break end
        elseif bagMap[targetID] then
            -- A ready trinket you can use is only swapped for a higher one marked "Priority" (otherwise you could
            -- not use either for 30 s). A used one, a passive one or an empty slot take the first one that is ready.
            if not currentID or not ready or not hasUse or replaceable or self:GetItemStats(targetID).priority then
                local rem = GetCooldownRemaining(GetItemCooldownInfo(targetID))
                if rem and rem <= NEAR_READY then return bagMap[targetID] end
            end
        end
    end
    return nil
end

function addon:CheckAutoQueue(force)
    if not TrinketMenuDB or not TrinketMenuDB.autoQueueEnabled then return end
    if not TrinketMenuDB.autoQueue then return end

    local any = false
    for _, slotID in ipairs(self.ROTATION_SLOTS) do
        local list = TrinketMenuDB.autoQueue[slotID]
        if list and #list > 0 and (not self:IsRingSlot(slotID) or self:RingRotationOn()) then any = true break end
    end
    if not any then return end
    -- Scanning every bag slot is expensive: limit it to twice a second unless a caller forces it.
    local now = GetTime()
    if not force and self.lastAutoCheck and (now - self.lastAutoCheck) < 0.5 then return end
    self.lastAutoCheck = now
    -- Choosing a target for a spell (or an item on the cursor): a swap now would get in the way.
    if (SpellIsTargeting and SpellIsTargeting()) or (CursorHasItem and CursorHasItem()) then return end
    -- Dead (the game refuses swaps), or the last swap was just refused: nothing is picked up until it can work.
    if PlayerIsDead() then return end
    if self.swapRefusedUntil and now < self.swapRefusedUntil then return end
    -- Out of combat a swap would get in the way of what you are casting (in combat swaps only wait in the queue).
    if not (InCombatLockdown and InCombatLockdown()) and PlayerIsCasting() then return end

    UpgradeMountData()
    local mountRestore = TrinketMenuDB.mountRestore
    local gatherRestore = TrinketMenuDB.gatherRestore
    local rideRestore = TrinketMenuDB.rideRestore
    local dawnRestore = TrinketMenuDB.dawnRestore
    -- The bag items one pair of slots (the trinkets, or since 1.9.2 the rings) can put on.
    local function BagFor(pair)
        local bagMap = {}
        for _, item in ipairs(self:BagItemsForRotation(pair[1])) do
            -- One that would bind to you is not put on by the rotation (said once): you put it on yourself the first time.
            if WouldBind(item) then
                self.bindNoted = self.bindNoted or {}
                local listed = self:GetAutoQueueRank(pair[1], item.id) or self:GetAutoQueueRank(pair[2], item.id)
                if listed and not self.bindNoted[item.id] then
                    self.bindNoted[item.id] = true
                    Print(L("BIND_ROTATION_SKIP", item.name or L("ITEM_N", item.id)), true)
                end
            else
                bagMap[item.id] = item
            end
        end
        -- While a mount trinket (or riding or gathering gear) is on, its slot is left alone: the rotation would swap
        -- it straight back out. What it replaced is kept for that slot, so the other slot cannot take it meanwhile.
        for _, restore in ipairs({ mountRestore or false, gatherRestore or false, rideRestore or false }) do
            if restore then
                for _, saved in pairs(restore) do
                    if type(saved) == "table" and saved.id then bagMap[saved.id] = nil end
                end
            end
        end
        -- And for the Argent Dawn trinket in Stratholme and Scholomance.
        if dawnRestore and dawnRestore.id then bagMap[dawnRestore.id] = nil end
        return bagMap
    end
    local inCombat = InCombatLockdown and InCombatLockdown()
    self.autoQueued = self.autoQueued or {}
    local function SlotRuns(slotID)
        local list = TrinketMenuDB.autoQueue[slotID]
        return list and #list > 0 and self:IsSlotQueueOn(slotID) and not (self.queuePaused and self.queuePaused[slotID])
            and not (mountRestore and mountRestore[slotID]) and not (gatherRestore and gatherRestore[slotID])
            and not (rideRestore and rideRestore[slotID]) and not self:DawnHoldsSlot(slotID)
    end
    local done = {}
    for _, pair in ipairs(self.ROTATION_PAIRS) do
        local bagMap
        if pair[1] == 11 and not self:RingRotationOn() then break end -- the rings: only when switched on
        for _, pairSlot in ipairs(pair) do
            local slotID = pairSlot
            local list = TrinketMenuDB.autoQueue[slotID]
            if not done[slotID] and SlotRuns(slotID) then
                bagMap = bagMap or BagFor(pair)
                local target = self:PickQueueTrinket(slotID, list, bagMap)
                -- Both slots count: if the item here is ready and the other slot wears a worse one, the new item
                -- goes there instead, so the ready one here can still be used (and only one slot starts its 30 s).
                if target then
                    local other = self:RotationPartner(slotID)
                    if other and not done[other] and SlotRuns(other) and self:BetterInOtherSlot(slotID, other, target) then
                        slotID = other
                    end
                    bagMap[target.id] = nil
                end
                done[slotID] = true
                local queued = self.queuedSwaps and self.queuedSwaps[slotID]
                if queued and self.autoQueued[slotID] and not (target and target.id == queued.id) then
                    -- The rotation queued a swap in combat that is no longer wanted (the one you wear is ready again).
                    self.queuedSwaps[slotID] = nil
                    self.autoQueued[slotID] = nil
                    self:UpdateQueueIndicators()
                    queued = nil
                end
                if target then
                    if inCombat then
                        if not (queued and queued.id == target.id) then
                            self.queuedSwaps = self.queuedSwaps or {}
                            self.queuedSwaps[slotID] = target
                            self.autoQueued[slotID] = true
                            Print(L("AUTOQUEUE_SWAP", target.name, SlotLabel(slotID)))
                            self:UpdateQueueIndicators()
                        end
                    else
                        Print(L("AUTOQUEUE_SWAP", target.name, SlotLabel(slotID)))
                        self:Equip(target, slotID)
                    end
                    -- the rotation put it on: not yours, not given back
                    if self.handWorn then self.handWorn[slotID] = nil end
                    if self.released then self.released[slotID] = nil end
                end
            end
        end
    end
    self:UpdateHoldBadges()
end

-- The trinket the rotation picked for fromSlot would do better in toSlot: what fromSlot wears is ready to use (a
-- swap would waste it and start 30 s on both), while toSlot wears one that is used, passive, lower in toSlot's list
-- than the new one, or not in it; and toSlot is free to change (nothing held there, no effect running).
function addon:BetterInOtherSlot(fromSlot, toSlot, target)
    local here = GetInventoryItemID("player", fromSlot)
    if not here or not ItemHasUse(here) then return false end
    local hereLeft = GetCooldownRemaining(GetInventoryItemCooldown("player", fromSlot))
    if hereLeft == nil or hereLeft > NEAR_READY then return false end
    local targetRank = self:GetAutoQueueRank(toSlot, target.id)
    if not targetRank then return false end
    if IsInventoryItemLocked and IsInventoryItemLocked(toSlot) then return false end
    local there = GetInventoryItemID("player", toSlot)
    if not there then return true end
    if self:IsLeftoverMountTrinket(toSlot, there) then return true end
    if self:ShouldKeepTrinket(toSlot, there) then return false end
    local thereLeft = GetCooldownRemaining(GetInventoryItemCooldown("player", toSlot))
    if thereLeft == nil then return false end
    local thereReady = thereLeft <= NEAR_READY
    if self:IsHeld(toSlot, there, thereReady) then return false end
    if not ItemHasUse(there) or not thereReady then return true end
    -- both ready: the new one replaces the lower of the two (the one later in the list, or not in it)
    local thereRank = self:GetAutoQueueRank(toSlot, there)
    if thereRank and thereRank <= targetRank then return false end
    local hereRank = self:GetAutoQueueRank(fromSlot, here)
    return not thereRank or (hereRank ~= nil and thereRank > hereRank)
end

-- ============================================================
-- MAIN FRAME CREATION
-- ============================================================

-- Secure button for an equipment slot: left-click uses the item, hover or right-click opens its list.
-- startMove/stopMove move the bar it belongs to (Shift+drag from the icon).
local function CreateSlotButton(name, bar, slotID, startMove, stopMove)
    local slotButton = CreateItemButton(name, bar, "SecureActionButtonTemplate")
    slotButton:RegisterForClicks("AnyUp", "AnyDown")
    -- Use the item with the left button only. "*" matches any modifier, so key bindings with
    -- Shift/Ctrl/Alt keep working. A bare "type" attribute would also fire it on right-click.
    slotButton:SetAttribute("*type1", "macro")
    slotButton:SetAttribute("*macrotext1", "/use " .. slotID)
    slotButton:RegisterForDrag("LeftButton")
    slotButton.slotID = slotID

    -- Key bound to this button (Escape > Key Bindings), top right like the game's action buttons.
    slotButton.hotkey = slotButton.timeText:GetParent():CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
    slotButton.hotkey:SetPoint("TOPRIGHT", slotButton, "TOPRIGHT", -1, -3)
    slotButton.hotkey:SetSize(BUTTON_SIZE - 4, 10)
    slotButton.hotkey:SetJustifyH("RIGHT")
    slotButton.hotkey:Hide()
    addon:StyleButtonText(slotButton)

    -- Trinket and ring slots: a small lock while what you put on is held until used; click it to resume the rotation.
    if addon:IsRotationSlot(slotID) then
        local badge = CreateFrame("Button", nil, slotButton)
        badge:SetSize(14, 14)
        badge:SetPoint("TOPLEFT", slotButton, "TOPLEFT", -3, 3)
        badge:SetFrameLevel(slotButton:GetFrameLevel() + 6)
        badge.icon = badge:CreateTexture(nil, "OVERLAY")
        badge.icon:SetAllPoints()
        badge.icon:SetTexture("Interface\\PetBattles\\PetBattle-LockIcon")
        badge:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        badge:SetScript("OnClick", function() addon:ResumeRotation(slotID) end)
        badge:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L("HOLD_BADGE"))
            GameTooltip:AddLine(L("HOLD_BADGE_DESC"), 0.85, 0.85, 0.85, true)
            GameTooltip:Show()
        end)
        badge:SetScript("OnLeave", function() GameTooltip:Hide() end)
        badge:Hide()
        slotButton.holdBadge = badge

        -- The rotation runs for this slot: two small arrows in the bottom left corner (Alt+right-click turns it off).
        local rotation = slotButton.timeText:GetParent():CreateTexture(nil, "OVERLAY", nil, 3)
        rotation:SetSize(12, 12)
        rotation:SetPoint("BOTTOMLEFT", slotButton, "BOTTOMLEFT", 1, 1)
        rotation:SetTexture("Interface\\Buttons\\UI-RefreshButton")
        rotation:Hide()
        slotButton.rotationIcon = rotation
    end

    -- Right-click: cancels pending combat swap if any, or opens/toggles the item list
    slotButton:HookScript("OnClick", function(self, mouseButton, down)
        -- Registered for press and release (secure button), so act once: on release.
        if mouseButton ~= "RightButton" or down then return end
        -- Alt+right-click (like the original's Alt+click): a held trinket goes back to the rotation, else the
        -- slot's rotation is switched on or off.
        if IsAltKeyDown() and addon:IsRotationSlot(slotID) then
            addon:ToggleSlotRotation(slotID)
            return
        end
        if addon.queuedSwaps and addon.queuedSwaps[slotID] then
            addon.queuedSwaps[slotID] = nil
            addon:UpdateQueueIndicators()
            Print(L("QUEUE_CANCEL"))
            return
        end
        local menu = addon.itemMenu
        -- With hover enabled the menu is already open for this slot: right-click keeps it open.
        if menu and menu:IsShown() and menu.slotID == slotID and TrinketMenuDB.menuOnHover == false then
            menu:Hide()
        elseif not addon:CombatListOpens(slotID) then
            addon:ShowItemMenu(self, slotID)
        end
    end)
    -- Shift+Drag to move the bar directly from the icon buttons
    slotButton:SetScript("OnDragStart", function()
        if IsShiftKeyDown() then startMove() end
    end)
    slotButton:SetScript("OnDragStop", stopMove)

    slotButton:SetScript("OnEnter", function(self)
        if addon:HoverOpensList() and not addon:CombatListOpens(slotID) then
            addon:ShowItemMenu(self, slotID)
        end
        if TooltipsHidden() then return end
        addon:OwnItemTooltip(self, addon:TooltipAnchor())
        if GetInventoryItemID("player", slotID) then
            GameTooltip:SetInventoryItem("player", slotID)
        else
            GameTooltip:ClearLines()
            GameTooltip:SetText(L("SLOT_EMPTY", SlotLabel(slotID)), 1, 1, 1)
        end
        if addon.queuedSwaps and addon.queuedSwaps[slotID] then
            local qItem = addon.queuedSwaps[slotID]
            GameTooltip:AddLine("|cFFFFFF00" .. L("SWAP_QUEUED", qItem.name or L("ITEM_N", qItem.id)) .. "|r", 1, 0.82, 0)
        end
        GameTooltip:AddLine(L(IsTrinketSlot(slotID) and "SLOT_HINT" or "GEAR_SLOT_HINT"), 0.7, 0.85, 1, true)
        if self.holdBadge and self.holdBadge:IsShown() then
            GameTooltip:AddLine(L("HOLD_TIP"), 0.55, 1, 0.55, true)
        elseif self.rotationIcon then
            local list = TrinketMenuDB.autoQueue and TrinketMenuDB.autoQueue[slotID]
            if list and #list > 0 then
                GameTooltip:AddLine(L(addon:SlotRotationRuns(slotID) and "ROTATION_TIP_ON" or "ROTATION_TIP_OFF"),
                    0.55, 1, 0.55, true)
            end
        end
        GameTooltip:Show()
    end)
    slotButton:SetScript("OnLeave", function()
        GameTooltip:Hide()
        addon:ScheduleMenuHide()
    end)
    return slotButton
end

-- Right-click on a bar's border switches both bars between horizontal and vertical (when unlocked).
local function OnBarMouseUp(_, mouseButton)
    if mouseButton ~= "RightButton" or TrinketMenuDB.locked then return end
    TrinketMenuDB.horizontal = not TrinketMenuDB.horizontal
    addon:ApplyLayout()
    addon:UpdateOptionsText()
end

-- Movable bar frame with the shared look; its position is saved in TrinketMenuDB[positionKey].
local function CreateBarFrame(name, positionKey)
    local frame = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetBackdrop(TOOLTIP_BACKDROP)
    frame:SetBackdropColor(0, 0, 0, 0.9)
    frame:SetBackdropBorderColor(1, 1, 1, 1)

    local function StartMove()
        if TrinketMenuDB.locked then return end
        if InCombatLockdown and InCombatLockdown() then return end
        frame:StartMoving()
    end
    local function StopMove()
        frame:StopMovingOrSizing()
        local point, _, relativePoint, x, y = frame:GetPoint()
        TrinketMenuDB[positionKey] = { point = point, relativePoint = relativePoint, x = x, y = y }
    end
    frame:SetScript("OnDragStart", StartMove)
    frame:SetScript("OnDragStop", StopMove)
    frame:SetScript("OnMouseUp", OnBarMouseUp)
    return frame, StartMove, StopMove
end

-- Sizes a bar and lines up the given buttons in order; every other button in allButtons is hidden.
local function LayoutBar(frame, visibleButtons, allButtons)
    local flat = IsFlatSkin()
    local thin = BarBorder() == "thin"
    local inset = flat and 4 or (thin and 5) or 12
    local gap = (flat or thin) and 4 or 6
    local step = BUTTON_SIZE + gap
    local length = math.max(1, #visibleButtons) * step - gap + inset * 2
    local thickness = BUTTON_SIZE + inset * 2
    local horizontal = TrinketMenuDB.horizontal

    if horizontal then
        frame:SetSize(length, thickness)
    else
        frame:SetSize(thickness, length)
    end

    local isVisible = {}
    for position, button in ipairs(visibleButtons) do
        isVisible[button] = true
        button:ClearAllPoints()
        if horizontal then
            button:SetPoint("LEFT", frame, "LEFT", inset + (position - 1) * step, 0)
        else
            button:SetPoint("TOP", frame, "TOP", 0, -inset - (position - 1) * step)
        end
        button:Show()
    end
    for _, button in ipairs(allButtons) do
        if not isVisible[button] then button:Hide() end
    end
end

-- Bar visibility: always, only in combat, or only out of combat (TrinketMenuDB.combatShow = nil | "combat" | "ooc").
-- The bars hold secure buttons, so in combat only the game's state driver can show or hide them: the driver
-- does it by itself when combat starts and ends.
local VISIBILITY_DRIVER = { combat = "[combat] show; hide", ooc = "[combat] hide; show" }
local function DriveVisibility(frame, mode) -- mode: nil (shown), "hide", "combat" or "ooc"
    if not frame then return end
    local driver = RegisterStateDriver and VISIBILITY_DRIVER[mode] or nil
    if frame.ftmDriver and frame.ftmDriver ~= driver then
        if UnregisterStateDriver then UnregisterStateDriver(frame, "visibility") end
        frame.ftmDriver = nil
    end
    if driver then
        if frame.ftmDriver ~= driver then
            RegisterStateDriver(frame, "visibility", driver)
            frame.ftmDriver = driver
        end
    elseif mode == "hide" then
        frame:Hide()
    else
        frame:Show()
    end
end

-- How the bars should be shown right now. While the options window is open they are always shown, so they
-- can be moved and set up out of combat.
function addon:BarMode()
    if TrinketMenuDB.hidden then return "hide" end
    if self.options and self.options:IsShown() then return nil end
    local mode = TrinketMenuDB.combatShow
    if mode == "combat" or mode == "ooc" then return mode end
    return nil
end

-- True when you wear a trinket or carry one in your bags.
function addon:OwnsTrinket()
    for _, slotInfo in ipairs(EQUIPMENT_SLOTS) do
        if GetInventoryItemID("player", slotInfo.id) then return true end
    end
    return #GetBagTrinkets() > 0
end

-- The trinket bar has nothing to show until you own a trinket (the options window still brings it up).
function addon:WindowMode()
    local mode = self:BarMode()
    if mode ~= "hide" and not (self.options and self.options:IsShown()) and not self:OwnsTrinket() then return "hide" end
    return mode
end

-- Bags and equipment changed: the trinket bar appears with your first trinket and goes with your last one.
function addon:CheckOwnsTrinket()
    local owns = self:OwnsTrinket()
    if owns ~= self.ownsTrinket then
        self.ownsTrinket = owns
        self:ApplyVisibility()
    end
end

function addon:ApplyVisibility()
    if not self.window then return end
    if InCombatLockdown and InCombatLockdown() then
        self.visibilityPending = true -- applied when combat ends
        return
    end
    self.visibilityPending = nil
    self.ownsTrinket = self:OwnsTrinket()
    DriveVisibility(self.window, self:WindowMode())
    self:UpdateGearBar()
    self:RefreshPinned()
end

function addon:SetCombatShow(mode)
    if mode ~= "combat" and mode ~= "ooc" then mode = nil end
    TrinketMenuDB.combatShow = mode
    Print(L("COMBAT_SHOW_SET", L(mode == "combat" and "COMBAT_SHOW_COMBAT" or mode == "ooc" and "COMBAT_SHOW_OOC"
        or "COMBAT_SHOW_ALWAYS")))
    if InCombatLockdown and InCombatLockdown() then Print(L("ERR_COMBAT_LAYOUT")) end
    self:ApplyVisibility()
    self:UpdateOptionsText()
end

function addon:CreateWindow()
    if self.window then return end
    TrinketMenuDB = TrinketMenuDB or {}
    TrinketMenuDB.columns = TrinketMenuDB.columns or 4
    TrinketMenuDB.scale = TrinketMenuDB.scale or 1.0
    if TrinketMenuDB.notifyReady == nil then TrinketMenuDB.notifyReady = true end
    TrinketMenuDB.autoQueueEnabled = TrinketMenuDB.autoQueueEnabled == true
    if TrinketMenuDB.showSlot13 == nil then TrinketMenuDB.showSlot13 = true end
    if TrinketMenuDB.showSlot14 == nil then TrinketMenuDB.showSlot14 = true end
    if TrinketMenuDB.hideFrameBorder == nil then
        TrinketMenuDB.hideFrameBorder = false
    end
    if TrinketMenuDB.hideMenuBorder == nil then TrinketMenuDB.hideMenuBorder = false end
    if not VALID_SKIN[TrinketMenuDB.skin] then TrinketMenuDB.skin = "classic" end
    -- on by default since 1.9.6.5; 1.9.6 saved "off" for everyone, so only a choice made by hand (slotKeybindsSet) counts
    if not TrinketMenuDB.slotKeybindsSet then TrinketMenuDB.slotKeybinds = true end
    addon:ApplySlotKeybinds()
    TrinketMenuDB.classicClicks = TrinketMenuDB.classicClicks == true
    TrinketMenuDB.gearBar = TrinketMenuDB.gearBar == true
    if type(TrinketMenuDB.gearHidden) ~= "table" then TrinketMenuDB.gearHidden = {} end
    TrinketMenuDB.autoQueue = TrinketMenuDB.autoQueue or { [13] = {}, [14] = {} }
    UpgradeMountData()

    local frame, StartMove, StopMove = CreateBarFrame("ForeverTrinketMenuFrame", "windowPosition")

    local position = TrinketMenuDB.windowPosition
    if position and TrinketMenuDB.layoutVersion == 3 then
        frame:SetPoint(position.point or "CENTER", UIParent,
            position.relativePoint or "CENTER", position.x or 0, position.y or 0)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
        TrinketMenuDB.windowPosition = nil
        TrinketMenuDB.layoutVersion = 3
    end

    self.slotButtons = {}
    for index, slotInfo in ipairs(EQUIPMENT_SLOTS) do
        local slotButton = CreateSlotButton("ForeverTrinketMenuSlot" .. index, frame, slotInfo.id, StartMove, StopMove)
        slotButton.slotInfo = slotInfo
        self.slotButtons[slotInfo.id] = slotButton
    end

    frame:SetScript("OnMouseUp", OnBarMouseUp)
    frame:SetScript("OnShow", function()
        addon:Refresh()
        addon:UpdateGearBar()
        addon:RefreshPinned()
    end)
    frame:SetScript("OnHide", function()
        if addon.itemMenu then addon.itemMenu:Hide() end
        addon:UpdateGearBar()
        addon:RefreshPinned()
    end)
    frame:SetScript("OnUpdate", function(self, elapsed)
        self.elapsed = (self.elapsed or 0) + elapsed
        if self.elapsed >= 0.25 then
            self.elapsed = 0
            addon:UpdateCooldowns()
            addon:UpdateHoldBadges()
            addon:ApplyBarAlpha()
        end
    end)
    frame:Hide()
    self.window = frame
    self:ApplyLayout()
    self:ApplyScale()
    self:UpdateLockAppearance()
end

function addon:ApplyLayout()
    local frame = self.window
    if not frame then return end
    -- The slot buttons are secure frames: they cannot be moved or resized in combat.
    -- The new settings are kept and applied as soon as combat ends (PLAYER_REGEN_ENABLED).
    if InCombatLockdown and InCombatLockdown() then
        if not self.layoutPending then Print(L("ERR_COMBAT_LAYOUT")) end
        self.layoutPending = true
        return
    end
    self.layoutPending = nil

    local show1 = TrinketMenuDB.showSlot13 ~= false
    local show2 = TrinketMenuDB.showSlot14 ~= false
    if not show1 and not show2 then
        show1, show2 = true, true
        TrinketMenuDB.showSlot13, TrinketMenuDB.showSlot14 = true, true
    end

    local visible, all = {}, {}
    for _, slotInfo in ipairs(EQUIPMENT_SLOTS) do
        local button = self.slotButtons[slotInfo.id]
        all[#all + 1] = button
        if (slotInfo.id == 13 and show1) or (slotInfo.id == 14 and show2) then
            visible[#visible + 1] = button
        end
    end
    LayoutBar(frame, visible, all)

    if self.itemMenu and self.itemMenu:IsShown() then
        self.itemMenu:Hide()
    end
    self.gearSlotsKey = nil -- re-lay the gear bar too (skin and orientation are shared)
    self:UpdateGearBar()
    self:ApplyScale()
    self:UpdateLockAppearance()
end

-- ============================================================
-- USABLE GEAR BAR (optional, off by default)
-- ============================================================
function addon:CreateGearBar()
    if self.gearFrame then return end
    local frame, StartMove, StopMove = CreateBarFrame("ForeverTrinketMenuGearFrame", "gearPosition")
    local position = TrinketMenuDB.gearPosition
    if position then
        frame:SetPoint(position.point or "CENTER", UIParent, position.relativePoint or "CENTER", position.x or 0, position.y or 0)
    else
        -- Until it is moved: right next to the trinket bar, top edges aligned, so they never overlap.
        frame:SetPoint("TOPLEFT", self.window, "TOPRIGHT", 6, 0)
    end
    frame.buttons = {}
    for _, slotID in ipairs(GEAR_SLOTS) do
        frame.buttons[slotID] = CreateSlotButton("ForeverTrinketMenuGearSlot" .. slotID, frame, slotID, StartMove, StopMove)
    end
    -- shown by the combat driver: its icons may be old
    frame:SetScript("OnShow", function() addon:RefreshGearIcons() end)
    -- The trinket bar runs the timers; without trinkets it is hidden and this bar keeps them going.
    frame:SetScript("OnUpdate", function(bar, elapsed)
        if addon.window and addon.window:IsShown() then return end
        bar.elapsed = (bar.elapsed or 0) + elapsed
        if bar.elapsed >= 0.25 then
            bar.elapsed = 0
            addon:UpdateCooldowns()
            addon:ApplyBarAlpha()
        end
    end)
    frame:Hide()
    self.gearFrame = frame
    self:UpdateHotkeys()
end

-- Shows the gear bar (when enabled and the trinket frame is shown) with one button per slot that has
-- a usable item. Secure buttons cannot change in combat: then it waits for PLAYER_REGEN_ENABLED.
function addon:UpdateGearBar()
    if not self.window then return end
    local mode = self:BarMode()
    local wanted = TrinketMenuDB.gearBar and mode ~= "hide"
    local active = self.gearFrame and self.gearFrame.ftmActive
    if not wanted and not active then return end

    local slots = wanted and GetUsableGearSlots() or {}
    local key = table.concat(slots, ",") .. "|" .. tostring(mode)
    if key == self.gearSlotsKey and self.gearFrame and (active or false) == (#slots > 0) then
        self:RefreshGearIcons()
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        self.layoutPending = true -- silent: this also runs when looting in combat
        return
    end

    self:CreateGearBar()
    local frame = self.gearFrame
    self.gearSlotsKey = key
    if #slots == 0 then
        frame.ftmActive = false
        DriveVisibility(frame, "hide")
        self:RefreshPinnedGear()
        return
    end
    local visible, all = {}, {}
    for _, slotID in ipairs(GEAR_SLOTS) do all[#all + 1] = frame.buttons[slotID] end
    for _, slotID in ipairs(slots) do visible[#visible + 1] = frame.buttons[slotID] end
    if (TrinketMenuDB.gearPerLine or 0) > 0 or TrinketMenuDB.gearGrow then
        self:LayoutGearGrid(frame, visible, all)
    else
        LayoutBar(frame, visible, all)
    end
    frame.ftmActive = true
    DriveVisibility(frame, mode)
    self:ApplyScale()
    self:UpdateLockAppearance()
    self:RefreshGearIcons()
    self:RefreshPinnedGear()
end

-- The usable gear bar in rows (or columns, when the bars are vertical) of a few buttons, growing from the corner
-- you choose: that corner stays where you put the bar, so new buttons never push it over the rest of your interface.
addon.GEAR_PER_LINE = { 0, 2, 3, 4, 6, 8 } -- 0: all in one line
addon.GEAR_CORNERS = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }
function addon:LayoutGearGrid(frame, visible, all)
    local flat = IsFlatSkin()
    local thin = BarBorder() == "thin"
    local inset = flat and 4 or (thin and 5) or 12
    local gap = (flat or thin) and 4 or 6
    local step = BUTTON_SIZE + gap
    local count = math.max(1, #visible)
    local per = TrinketMenuDB.gearPerLine or 0
    if per <= 0 or per > count then per = count end
    local lines = math.ceil(count / per)
    local horizontal = TrinketMenuDB.horizontal
    local cols, rows = per, lines
    if not horizontal then cols, rows = lines, per end
    local corner = TrinketMenuDB.gearGrow or "TOPLEFT"
    -- where that corner is now (before the size changes)
    local left, top, right, bottom = frame:GetLeft(), frame:GetTop(), frame:GetRight(), frame:GetBottom()
    frame:SetSize(cols * step - gap + inset * 2, rows * step - gap + inset * 2)
    local dx = corner:find("RIGHT") and -1 or 1
    local dy = corner:find("BOTTOM") and 1 or -1
    local shown = {}
    for index, button in ipairs(visible) do
        shown[button] = true
        local along, line = (index - 1) % per, math.floor((index - 1) / per)
        local col, row = along, line
        if not horizontal then col, row = line, along end
        button:ClearAllPoints()
        button:SetPoint(corner, frame, corner, dx * (inset + col * step), dy * (inset + row * step))
        button:Show()
    end
    for _, button in ipairs(all) do if not shown[button] then button:Hide() end end
    -- a bar you placed yourself keeps that corner where it was
    if left and top and TrinketMenuDB.gearPosition then
        local x = corner:find("RIGHT") and right or left
        local y = corner:find("BOTTOM") and bottom or top
        frame:ClearAllPoints()
        frame:SetPoint(corner, UIParent, "BOTTOMLEFT", x, y)
        TrinketMenuDB.gearPosition = { point = corner, relativePoint = "BOTTOMLEFT", x = x, y = y }
    end
end

function addon:SetGearLayout(perLine, corner)
    if perLine ~= nil then TrinketMenuDB.gearPerLine = (perLine > 0) and perLine or nil end
    if corner ~= nil then TrinketMenuDB.gearGrow = (corner ~= "TOPLEFT" or TrinketMenuDB.gearPerLine) and corner or nil end
    if corner == nil and TrinketMenuDB.gearPerLine and not TrinketMenuDB.gearGrow then TrinketMenuDB.gearGrow = "TOPLEFT" end
    self.gearSlotsKey = nil -- laid out again
    if InCombatLockdown and InCombatLockdown() then
        self.layoutPending = true
        Print(L("GEAR_LAYOUT_COMBAT"))
    else
        self:UpdateGearBar()
    end
    self:RefreshGearSlotPicker()
end

-- Inventory slot names, to get the game's own empty-slot picture (the character sheet silhouette).
local GEAR_SLOT_NAMES = {
    [1] = "HEADSLOT", [2] = "NECKSLOT", [3] = "SHOULDERSLOT", [4] = "SHIRTSLOT", [5] = "CHESTSLOT",
    [6] = "WAISTSLOT", [7] = "LEGSSLOT", [8] = "FEETSLOT", [9] = "WRISTSLOT", [10] = "HANDSSLOT",
    [11] = "FINGER0SLOT", [12] = "FINGER1SLOT", [15] = "BACKSLOT", [16] = "MAINHANDSLOT",
    [17] = "SECONDARYHANDSLOT", [18] = "RANGEDSLOT", [19] = "TABARDSLOT",
}

local function EmptySlotIcon(slotID)
    if GetInventorySlotInfo and GEAR_SLOT_NAMES[slotID] then
        local ok, _, texture = pcall(GetInventorySlotInfo, GEAR_SLOT_NAMES[slotID])
        if ok and texture then return texture end
    end
    return EMPTY_ICON
end

-- The picture of a slot: what you are really wearing.
function addon:ShownSlotTexture(slotID)
    return GetInventoryItemTexture("player", slotID) or (IsTrinketSlot(slotID) and EMPTY_ICON or EmptySlotIcon(slotID))
end

-- The picture of the item waiting to go on in this slot, or on its way there; nil once it is on.
function addon:WaitingSlotIcon(slotID)
    local sent = self.swapsSent and self.swapsSent[slotID]
    if sent and (GetInventoryItemID("player", slotID) == sent.id or GetTime() >= sent.expires) then
        self.swapsSent[slotID], sent = nil, nil
    end
    local target = (self.queuedSwaps and self.queuedSwaps[slotID]) or sent
    if not target then return nil end
    local _, _, _, _, _, _, _, _, _, icon = GetItemInfo(target.id)
    return target.icon or icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

function addon:RefreshGearIcons()
    if not (self.gearFrame and self.gearFrame:IsShown()) then return end
    for slotID, button in pairs(self.gearFrame.buttons) do
        if button:IsShown() then
            button.icon:SetTexture(self:ShownSlotTexture(slotID))
        end
    end
end

-- Bag and equipment events come in bursts: update the gear bar once, shortly after the last one.
function addon:ScheduleGearUpdate()
    if not TrinketMenuDB.gearBar then return end
    if not (C_Timer and C_Timer.After) then return self:UpdateGearBar() end
    if self.gearUpdateQueued then return end
    self.gearUpdateQueued = true
    C_Timer.After(0.2, function()
        addon.gearUpdateQueued = nil
        addon:UpdateGearBar()
        addon:PrepareCombatLists()
    end)
end

function addon:SetGearBar(enabled)
    TrinketMenuDB.gearBar = enabled and true or false
    Print(TrinketMenuDB.gearBar and L("GEAR_ON") or L("GEAR_OFF"))
    if InCombatLockdown and InCombatLockdown() then
        if not self.layoutPending then Print(L("ERR_COMBAT_LAYOUT")) end
        self.layoutPending = true
    else
        self:UpdateGearBar()
        if TrinketMenuDB.gearBar and #GetUsableGearSlots() == 0 then Print(L("GEAR_NONE")) end
    end
    self:UpdateOptionsText()
end

-- Which slots get a button on the usable gear bar (all of them unless turned off).
function addon:IsGearSlotShown(slotID)
    return not (TrinketMenuDB.gearHidden and TrinketMenuDB.gearHidden[slotID])
end

function addon:ApplyGearSlots()
    if InCombatLockdown and InCombatLockdown() then
        if not self.layoutPending then Print(L("ERR_COMBAT_LAYOUT")) end
        self.layoutPending = true
    else
        self:UpdateGearBar()
    end
    self:RefreshGearSlotPicker()
end

function addon:SetGearSlotShown(slotID, shown)
    TrinketMenuDB.gearHidden = TrinketMenuDB.gearHidden or {}
    TrinketMenuDB.gearHidden[slotID] = (not shown) or nil
    -- "Always" is kept while the slot is hidden: showing it again brings it back as it was (it used to be lost)
    self:ApplyGearSlots()
end

-- "Always": the slot gets a button even when none of your items for it has a "Use:" effect.
function addon:IsGearSlotAlways(slotID)
    return (TrinketMenuDB.gearAlways and TrinketMenuDB.gearAlways[slotID]) == true
end

function addon:SetGearSlotAlways(slotID, always)
    TrinketMenuDB.gearAlways = TrinketMenuDB.gearAlways or {}
    TrinketMenuDB.gearAlways[slotID] = always and true or nil
    if always then
        if TrinketMenuDB.gearHidden then TrinketMenuDB.gearHidden[slotID] = nil end
        if not TrinketMenuDB.gearBar then self:SetGearBar(true) end
    end
    self:ApplyGearSlots()
end

-- Name of a gear slot in the game's language ("Head", "Back"...).
local function GearSlotName(slotID)
    local key = GEAR_SLOT_NAMES[slotID]
    return (key and _G[key]) or L("ITEM_N", slotID)
end

-- Is this slot on the gear bar right now?
function addon:IsOnGearBar(slotID)
    if not TrinketMenuDB.gearBar then return false end
    for _, id in ipairs(GetUsableGearSlots()) do
        if id == slotID then return true end
    end
    return false
end

-- Alt+click on a slot of the character window (like the classic TrinketMenu/ItemRack): puts that slot on the gear
-- bar (the bar is switched on if it was off), or takes it off again. Same settings as the "Slots..." window.
function addon:ToggleGearSlotFromCharacter(slotID)
    if slotID == 13 or slotID == 14 then
        Print(L("CHAR_CLICK_TRINKET"), true)
        return
    end
    local known = false
    for _, id in ipairs(GEAR_SLOTS) do
        if id == slotID then known = true end
    end
    if not known then return end
    if self:IsOnGearBar(slotID) then
        self:SetGearSlotShown(slotID, false)
        Print(L("CHAR_CLICK_REMOVED", GearSlotName(slotID)), true)
        return
    end
    if TrinketMenuDB.gearHidden then TrinketMenuDB.gearHidden[slotID] = nil end
    local listed = false
    for _, id in ipairs(GetUsableGearSlots()) do
        if id == slotID then listed = true end
    end
    if not listed then
        self:SetGearSlotAlways(slotID, true) -- no "Use:" item for it: "Always" gives it a button (and turns the bar on)
    elseif not TrinketMenuDB.gearBar then
        self:SetGearBar(true)
        self:RefreshGearSlotPicker()
    else
        self:ApplyGearSlots()
    end
    Print(L("CHAR_CLICK_ADDED", GearSlotName(slotID)), true)
end

function addon:SetCharacterClick(enabled)
    TrinketMenuDB.charClick = enabled and true or false
    Print(L(enabled and "CHAR_CLICK_ON" or "CHAR_CLICK_OFF"))
    self:UpdateOptionsText()
end

local CHARACTER_SLOT_BUTTONS = {
    "CharacterHeadSlot", "CharacterNeckSlot", "CharacterShoulderSlot", "CharacterBackSlot", "CharacterChestSlot",
    "CharacterShirtSlot", "CharacterTabardSlot", "CharacterWristSlot", "CharacterHandsSlot", "CharacterWaistSlot",
    "CharacterLegsSlot", "CharacterFeetSlot", "CharacterFinger0Slot", "CharacterFinger1Slot", "CharacterTrinket0Slot",
    "CharacterTrinket1Slot", "CharacterMainHandSlot", "CharacterSecondaryHandSlot", "CharacterRangedSlot",
}

-- Hooks the character window's slots once they exist (at login; again later if the window loads on demand).
function addon:HookCharacterSlots()
    self.hookedCharacterSlots = self.hookedCharacterSlots or {}
    for _, name in ipairs(CHARACTER_SLOT_BUTTONS) do
        local button = _G[name]
        if button and button.HookScript and not self.hookedCharacterSlots[name] then
            self.hookedCharacterSlots[name] = true
            -- only a plain Alt+left-click with nothing on the cursor (an item on it would be equipped)
            button:HookScript("PreClick", function(slot, mouseButton)
                slot.ftmAltClick = mouseButton == "LeftButton" and TrinketMenuDB and TrinketMenuDB.charClick ~= false
                    and IsAltKeyDown() and not IsShiftKeyDown() and not IsControlKeyDown()
                    and not (GetCursorInfo and GetCursorInfo())
            end)
            button:HookScript("OnClick", function(slot)
                if not slot.ftmAltClick then return end
                slot.ftmAltClick = nil
                local slotID = slot:GetID()
                -- The game may have picked the item up: put it back.
                local cursorType, cursorID = GetCursorInfo and GetCursorInfo()
                if cursorType == "item" and cursorID == GetInventoryItemID("player", slotID) then ClearCursor() end
                addon:ToggleGearSlotFromCharacter(slotID)
            end)
        end
    end
end

-- Small window next to the options with a checkbox per gear slot. Slots with a usable item right now are
-- written in white, the others in grey (they get a button only once you have a usable item for them).
function addon:ToggleGearSlotPicker()
    if not self.gearPicker then
        local frame = CreateFrame("Frame", "ForeverTrinketMenuGearSlots", self.options or UIParent, "BackdropTemplate")
        frame:SetSize(376, 356)
        frame:SetFrameStrata("DIALOG")
        frame:SetBackdrop(TOOLTIP_BACKDROP)
        frame:SetBackdropColor(0, 0, 0, 0.94)
        frame:SetClampedToScreen(true)
        frame:EnableMouse(true)
        if self.options then
            frame:SetPoint("TOPLEFT", self.options, "TOPRIGHT", 4, 0)
        else
            frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        end
        frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        frame.title:SetPoint("TOP", frame, "TOP", 0, -12)
        local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)
        frame.note = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        frame.note:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 14, 12)
        frame.note:SetWidth(348)
        frame.note:SetJustifyH("LEFT")
        frame.checks = {}
        frame.always = {}
        frame.alwaysHeaders = {}
        for column = 0, 1 do
            local header = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            header:SetPoint("TOP", frame, "TOPLEFT", 12 + column * 178 + 150, -32)
            frame.alwaysHeaders[column] = header
        end
        local half = math.ceil(#GEAR_SLOTS / 2)
        for index, slotID in ipairs(GEAR_SLOTS) do
            local column, row = index > half and 1 or 0, (index - 1) % half
            local check = CreateFrame("CheckButton", "ForeverTrinketMenuGearSlot" .. slotID .. "Check", frame,
                "UICheckButtonTemplate")
            check:SetSize(24, 24)
            check:SetPoint("TOPLEFT", frame, "TOPLEFT", 12 + column * 178, -46 - row * 24)
            check.text = check.Text or _G[check:GetName() .. "Text"]
            if check.text then
                check.text:SetWidth(104)
                check.text:SetJustifyH("LEFT")
                check.text:SetWordWrap(false)
            end
            check.slotID = slotID
            check:SetScript("OnClick", function(self) addon:SetGearSlotShown(self.slotID, self:GetChecked() and true or false) end)
            frame.checks[slotID] = check

            local always = CreateFrame("CheckButton", "ForeverTrinketMenuGearSlot" .. slotID .. "Always", frame,
                "UICheckButtonTemplate")
            always:SetSize(24, 24)
            always:SetPoint("TOPLEFT", frame, "TOPLEFT", 12 + column * 178 + 138, -46 - row * 24)
            always.slotID = slotID
            always:SetScript("OnClick", function(self) addon:SetGearSlotAlways(self.slotID, self:GetChecked() and true or false) end)
            always:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(L("GEAR_SLOTS_ALWAYS"))
                GameTooltip:AddLine(L("GEAR_SLOTS_ALWAYS_DESC"), 0.85, 0.85, 0.85, true)
                GameTooltip:Show()
            end)
            always:SetScript("OnLeave", function() GameTooltip:Hide() end)
            frame.always[slotID] = always
        end
        -- how the bar is laid out: buttons per row and the corner it grows from
        local y = -46 - half * 24 - 10
        frame.perLineLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        frame.perLineLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, y - 5)
        frame.perLine = {}
        local previous
        for _, count in ipairs(addon.GEAR_PER_LINE) do
            local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
            b:SetSize(count == 0 and 60 or 30, 22)
            if previous then b:SetPoint("LEFT", previous, "RIGHT", 3, 0) else b:SetPoint("TOPLEFT", frame, "TOPLEFT", 140, y) end
            b:SetScript("OnClick", function() addon:SetGearLayout(count, nil) end)
            frame.perLine[count] = b
            previous = b
        end
        y = y - 28
        frame.growLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        frame.growLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, y - 5)
        frame.grow = {}
        for index, corner in ipairs(addon.GEAR_CORNERS) do
            local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
            b:SetSize(112, 22)
            b:SetPoint("TOPLEFT", frame, "TOPLEFT", 140 + ((index - 1) % 2) * 115, y - math.floor((index - 1) / 2) * 25)
            b:SetScript("OnClick", function() addon:SetGearLayout(nil, corner) end)
            frame.grow[corner] = b
        end
        for _, b in pairs(frame.perLine) do
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(L("GEAR_LAYOUT_TITLE"))
                GameTooltip:AddLine(L("GEAR_LAYOUT_DESC"), 0.85, 0.85, 0.85, true)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        for _, b in pairs(frame.grow) do
            b:SetScript("OnEnter", frame.perLine[0]:GetScript("OnEnter"))
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        frame:SetHeight(356 + 84)
        self.gearPicker = frame
        frame:Hide()
    end
    if self.gearPicker:IsShown() then
        self.gearPicker:Hide()
    else
        self.gearPicker:Show()
        self:RefreshGearSlotPicker()
    end
end

function addon:RefreshGearSlotPicker()
    local frame = self.gearPicker
    if not (frame and frame:IsShown()) then return end
    frame.title:SetText(L("GEAR_SLOTS_TITLE"))
    frame.note:SetText(L("GEAR_SLOTS_NOTE"))
    frame.perLineLabel:SetText(L(TrinketMenuDB.horizontal and "GEAR_PER_ROW" or "GEAR_PER_COLUMN"))
    for count, b in pairs(frame.perLine) do
        b:SetText(count == 0 and L("GEAR_PER_ALL") or tostring(count))
        local chosen = (TrinketMenuDB.gearPerLine or 0) == count
        if chosen then b:LockHighlight() else b:UnlockHighlight() end
        local fs = b:GetFontString(); if fs then if chosen then fs:SetTextColor(1, 1, 1) else fs:SetTextColor(1, 0.82, 0) end end
    end
    frame.growLabel:SetText(L("GEAR_GROW"))
    for corner, b in pairs(frame.grow) do
        b:SetText(L("GROW_" .. corner))
        local chosen = (TrinketMenuDB.gearGrow or "TOPLEFT") == corner
        if chosen then b:LockHighlight() else b:UnlockHighlight() end
        local fs = b:GetFontString(); if fs then if chosen then fs:SetTextColor(1, 1, 1) else fs:SetTextColor(1, 0.82, 0) end end
    end
    for _, header in pairs(frame.alwaysHeaders) do header:SetText(L("GEAR_SLOTS_ALWAYS")) end
    for slotID, always in pairs(frame.always) do always:SetChecked(self:IsGearSlotAlways(slotID)) end
    local usable = {}
    for _, slotID in ipairs(GetUsableGearSlots(true)) do usable[slotID] = true end
    for slotID, check in pairs(frame.checks) do
        check:SetChecked(self:IsGearSlotShown(slotID))
        if check.text then
            check.text:SetText(GearSlotName(slotID))
            if usable[slotID] then check.text:SetTextColor(1, 1, 1) else check.text:SetTextColor(0.5, 0.5, 0.5) end
        end
    end
end

function addon:SetBarBorder(mode)
    mode = (mode or ""):lower()
    if not VALID_MENU_BORDER[mode] then
        Print(L("BAR_BORDER_USAGE"))
        return
    end
    TrinketMenuDB.hideFrameBorder = mode == "none"
    TrinketMenuDB.barBorder = mode == "thin" and "thin" or nil
    self:ApplyLayout() -- the size of the bars changes (in combat: when it ends)
    self:UpdateLockAppearance()
    self:UpdateOptionsText()
    Print(L("BAR_BORDER_SET", L("MENU_BORDER_" .. mode:upper())))
end

function addon:SetMenuBorder(mode)
    mode = (mode or ""):lower()
    if not VALID_MENU_BORDER[mode] then
        Print(L("MENU_BORDER_USAGE"))
        return
    end
    TrinketMenuDB.hideMenuBorder = mode == "none"
    TrinketMenuDB.menuBorder = mode == "thin" and "thin" or nil
    self:UpdateLockAppearance()
    self:RefreshItemMenu()
    self:RefreshPinned()
    self:PrepareCombatLists() -- out of combat only
    self:UpdateOptionsText()
    Print(L("MENU_BORDER_SET", L("MENU_BORDER_" .. mode:upper())))
end

function addon:ApplySkin()
    self:ForEachSlotButton(function(_, button) SkinItemButton(button) end)
    if self.itemMenu then
        for _, button in ipairs(self.itemMenu.buttons) do SkinItemButton(button) end
    end
    self:RefreshPinned()
    self:PrepareCombatLists() -- out of combat only; otherwise they change before the next fight
    self:UpdateLockAppearance()
    self:ApplyLayout()
    self:RefreshItemMenu()
end

function addon:SetSkin(skin)
    skin = (skin or ""):lower()
    if not VALID_SKIN[skin] then
        Print(L("SKIN_USAGE"))
        return
    end
    TrinketMenuDB.skin = skin
    self:ApplySkin()
    Print(L("SKIN_SET", L("SKIN_" .. skin:upper())))
    -- Blizzard: the game's action bars have no frame around them, so the bar's border goes to None (it can be put
    -- back by hand). The lists keep theirs.
    if skin == "game" and BarBorder() ~= "none" then self:SetBarBorder("none") end
    self:UpdateOptionsText()
end

function addon:SetClassicClicks(enabled)
    TrinketMenuDB.classicClicks = enabled and true or false
    Print(TrinketMenuDB.classicClicks and L("CLASSIC_CLICKS_ON") or L("CLASSIC_CLICKS_OFF"))
    self:UpdateOptionsText()
end

function addon:SetHideTooltips(enabled)
    TrinketMenuDB.hideTooltips = enabled and true or false
    Print(TrinketMenuDB.hideTooltips and L("TOOLTIPS_HIDDEN") or L("TOOLTIPS_SHOWN"))
    self:UpdateOptionsText()
end

function addon:SetHideEquipped(enabled)
    TrinketMenuDB.hideEquipped = enabled and true or false
    Print(TrinketMenuDB.hideEquipped and L("EQUIPPED_HIDDEN") or L("EQUIPPED_SHOWN"))
    self:UpdateOptionsText()
    self:RefreshItemMenu()
end

-- Hide chat messages: only the replies to your own /trinketmenu commands still show.
function addon:SetHideChat(enabled)
    TrinketMenuDB.hideChat = enabled and true or false
    Print(TrinketMenuDB.hideChat and L("CHAT_HIDDEN") or L("CHAT_SHOWN"), true)
    self:UpdateOptionsText()
end

-- Ready sound on or off; the centre alert still flashes.
function addon:SetReadySound(enabled)
    TrinketMenuDB.soundReady = enabled and true or false
    Print(TrinketMenuDB.soundReady and L("SOUND_ON") or L("SOUND_OFF"))
    self:UpdateOptionsText()
end

-- Ready sound choice. Each entry uses the client's SOUNDKIT constant when it exists, or a known sound kit ID.
-- TrinketMenuDB.readySound holds a preset key, or a number (a sound kit ID typed with /trinketmenu sound <id>).
local READY_SOUNDS = {
    { key = "raidwarning", kit = "RAID_WARNING", id = 8959 },
    { key = "readycheck", kit = "READY_CHECK", id = 8960 },
    { key = "alarm", kit = "ALARM_CLOCK_WARNING_3", id = 12889 },
    { key = "whisper", kit = "TELL_MESSAGE", id = 3081 },
    { key = "ping", kit = "MAP_PING", id = 3175 },
    { key = "invite", kit = "IG_PLAYER_INVITE", id = 880 },
    { key = "coin", kit = "LOOT_WINDOW_COIN_SOUND", id = 120 },
    { key = "queue", kit = "PVP_THROUGH_QUEUE", id = 8459 },
    { key = "levelup", kit = "LEVELUP", id = 888 },
    { key = "quest", kit = "IG_QUEST_LIST_COMPLETE", id = 878 },
    { key = "bosswarning", kit = "RAID_BOSS_EMOTE_WARNING", id = 12197 },
    { key = "alarm2", kit = "ALARM_CLOCK_WARNING_2", id = 12867 },
    { key = "enterqueue", kit = "PVP_ENTER_QUEUE", id = 8458 },
    { key = "toast", kit = "UI_BNET_TOAST", id = 18019 },
}
local READY_SOUND_BY_KEY = {}
for index, sound in ipairs(READY_SOUNDS) do
    sound.index = index
    READY_SOUND_BY_KEY[sound.key] = sound
end

local function ReadySoundID(choice)
    if type(choice) == "number" then return choice end
    local sound = READY_SOUND_BY_KEY[choice] or READY_SOUNDS[1]
    return (SOUNDKIT and SOUNDKIT[sound.kit]) or sound.id
end

function addon:GetReadySoundName()
    local choice = TrinketMenuDB and TrinketMenuDB.readySound
    if type(choice) == "number" then return L("SOUND_CUSTOM", choice) end
    local sound = READY_SOUND_BY_KEY[choice] or READY_SOUNDS[1]
    return L("SOUND_" .. sound.key:upper())
end

-- Plays the chosen ready sound. preview = true plays it even when the ready sound is muted.
function addon:PlayReadySound(preview)
    if not PlaySound then return end
    if not preview and TrinketMenuDB.soundReady == false then return end
    pcall(PlaySound, ReadySoundID(TrinketMenuDB.readySound), "Master")
end

-- choice: a preset key ("raidwarning", "alarm"...) or a sound kit ID (number).
function addon:SetReadySoundChoice(choice, quiet)
    local id = tonumber(choice)
    if id then
        id = math.floor(id)
        if id <= 0 then
            Print(L("SOUND_USAGE"))
            return
        end
        TrinketMenuDB.readySound = id
    elseif READY_SOUND_BY_KEY[choice] then
        TrinketMenuDB.readySound = choice
    else
        Print(L("SOUND_USAGE"))
        return
    end
    if not quiet then Print(L("SOUND_SET", self:GetReadySoundName())) end
    self:PlayReadySound(true)
    self:UpdateOptionsText()
end

-- Options window arrows: step through the preset list (a custom ID goes back to the list).
function addon:CycleReadySound(step)
    local current = READY_SOUND_BY_KEY[TrinketMenuDB.readySound or READY_SOUNDS[1].key]
    local index = current and current.index or (step > 0 and 0 or 1)
    index = ((index - 1 + step) % #READY_SOUNDS) + 1
    self:SetReadySoundChoice(READY_SOUNDS[index].key, true)
end

function addon:ListReadySounds()
    local names = {}
    for _, sound in ipairs(READY_SOUNDS) do
        names[#names + 1] = sound.key .. " (" .. L("SOUND_" .. sound.key:upper()) .. ")"
    end
    Print(L("SOUND_LIST", table.concat(names, ", ")))
end

-- Side the trinket list opens to: "auto" (below when horizontal, right when vertical), "up", "down", "left", "right".
local MENU_SIDES = { "auto", "up", "down", "left", "right" }
local VALID_SIDE = { auto = true, up = true, down = true, left = true, right = true }
-- The slot tooltip goes on the opposite side, so it never covers the list.
local TOOLTIP_ANCHOR = { down = "ANCHOR_TOP", up = "ANCHOR_BOTTOM", left = "ANCHOR_RIGHT", right = "ANCHOR_LEFT" }

function addon:GetMenuSide()
    local side = TrinketMenuDB and TrinketMenuDB.menuSide
    if not VALID_SIDE[side] or side == "auto" then
        return (TrinketMenuDB and TrinketMenuDB.horizontal) and "down" or "right"
    end
    return side
end

function addon:TooltipAnchor()
    return TOOLTIP_ANCHOR[self:GetMenuSide()] or "ANCHOR_LEFT"
end

-- Where item tooltips show: "auto" next to the button (the slot's away from the list), "game" where the game
-- shows its tooltips (bottom right, or where a UI addon moved them), "mouse" at the pointer.
local TIP_POSITIONS = { "auto", "game", "mouse" }
local VALID_TIP = { auto = true, game = true, mouse = true }

function addon:OwnItemTooltip(owner, autoAnchor)
    local pos = TrinketMenuDB and VALID_TIP[TrinketMenuDB.tooltipPos] and TrinketMenuDB.tooltipPos or "auto"
    if pos == "game" and GameTooltip_SetDefaultAnchor then
        GameTooltip_SetDefaultAnchor(GameTooltip, owner)
    elseif pos == "mouse" then
        GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
    else
        GameTooltip:SetOwner(owner, autoAnchor)
    end
end

function addon:SetTooltipPosition(pos)
    pos = (pos or ""):lower()
    if not VALID_TIP[pos] then
        Print(L("TIP_POS_USAGE"))
        return
    end
    TrinketMenuDB.tooltipPos = pos
    Print(L("TIP_POS_SET", L("TIP_" .. pos:upper())))
    self:UpdateOptionsText()
end

function addon:SetMenuFixed(enabled)
    TrinketMenuDB.menuFixed = enabled and true or nil
    Print(L(enabled and "MENU_FIXED_ON" or "MENU_FIXED_OFF"))
    self:RefreshItemMenu()
    self:UpdateOptionsText()
end

function addon:SetMenuSide(side)
    side = (side or ""):lower()
    if not VALID_SIDE[side] then
        Print(L("SIDE_USAGE"))
        return
    end
    TrinketMenuDB.menuSide = side
    Print(L("SIDE_SET", L("SIDE_" .. side:upper())))
    self:RefreshItemMenu()
    self:UpdateOptionsText()
end

-- Drops what the list should not show: equipped items (with "Hide equipped items") and hidden trinkets.
-- While Shift is held over the bar or a list (see addon:ShiftShowsHidden) the hidden ones are shown too (marked item.hidden), added at the end so the icons
-- already there do not move under the mouse. A trinket hidden or shown during this Shift press
-- (addon.toggledWhileShift) keeps its place until Shift is released. Returns the list and how many were hidden.
local function FilterListItems(items, isTrinket, slotID)
    local showHidden = addon:ShiftShowsHidden()
    addon.hiddenShown = showHidden
    local toggled = addon.toggledWhileShift or {}
    local kept, atEnd, hiddenCount = {}, {}, 0
    for _, item in ipairs(items) do
        item.hidden = (isTrinket and addon:IsTrinketHidden(item.id, slotID)) or nil
        if TrinketMenuDB.hideEquipped and item.equippedSlot then
            -- left out
        elseif not item.hidden then
            -- shown (one just shown again with Shift waits at the end, where it was)
            if showHidden and toggled[item.id] == "shown" then atEnd[#atEnd + 1] = item else kept[#kept + 1] = item end
        elseif not showHidden then
            hiddenCount = hiddenCount + 1
        elseif toggled[item.id] == "hidden" then
            kept[#kept + 1] = item
        else
            atEnd[#atEnd + 1] = item
        end
    end
    for _, item in ipairs(atEnd) do kept[#kept + 1] = item end
    return kept, hiddenCount
end

-- Hidden trinkets shown while Shift is held: faded, so they read as hidden.
local function ShowHiddenLook(button, item)
    button.icon:SetAlpha(item.hidden and 0.35 or 1)
    if item.hidden then button.icon:SetDesaturated(true) end
end

function addon:ShowItemMenu(anchor, slotID)
    local menu = self.itemMenu
    if not menu then
        menu = CreateFrame("Frame", "ForeverTrinketMenuItemPopup", UIParent, "BackdropTemplate")
        menu:SetFrameStrata("DIALOG")
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        menu:SetBackdrop(TOOLTIP_BACKDROP)
        menu.buttons = {}
        menu:SetScript("OnLeave", function() addon:ScheduleMenuHide() end)
        menu:Hide()
        UISpecialFrames = UISpecialFrames or {}
        table.insert(UISpecialFrames, menu:GetName())
        self.itemMenu = menu
    end

    menu.slotID = slotID
    menu.anchorButton = anchor
    -- Trinket lists have the extras (auto-queue, classic clicks, BiS Advisor); gear lists only swap items.
    local isTrinket = IsTrinketSlot(slotID)
    menu:ClearAllPoints()
    local border = MenuBorder()
    local hideMenuBorder = border == "none"
    local thinBorder = border == "thin"
    local flat = IsFlatSkin()
    local pad = hideMenuBorder and 0 or (flat and 4) or (thinBorder and 5) or 10
    local btnGap = (hideMenuBorder or flat or thinBorder) and 4 or 6
    -- With the border, the menu overlaps the button edge a little so the mouse can cross without
    -- closing it; without it, the list keeps a small gap from the button.
    local overlap = hideMenuBorder and -4 or 2

    local targetAnchor = anchor or self.window
    -- "Fixed list": the trinket list always opens from Trinket 1, whichever slot you point at (it does not jump).
    if isTrinket and TrinketMenuDB.menuFixed then
        local first = self.slotButtons and self.slotButtons[13]
        if first and first:IsShown() then targetAnchor = first end
    end
    local side = self:GetMenuSide()
    -- The menu is shifted by its padding so its first icon lines up with the slot button.
    if side == "down" then
        menu:SetPoint("TOPLEFT", targetAnchor, "BOTTOMLEFT", -pad, overlap)
    elseif side == "up" then
        menu:SetPoint("BOTTOMLEFT", targetAnchor, "TOPLEFT", -pad, -overlap)
    elseif side == "left" then
        menu:SetPoint("TOPRIGHT", targetAnchor, "TOPLEFT", overlap, pad)
    else
        menu:SetPoint("TOPLEFT", targetAnchor, "TOPRIGHT", -overlap, pad)
    end

    -- Optionally only what is in the bags (worn items left out), and without the hidden trinkets.
    local items, hiddenCount = FilterListItems(PlaceItems(isTrinket and GetAvailableTrinkets(slotID)
        or GetAvailableGear(slotID), ListKey(slotID)), isTrinket, slotID)
    if #items == 0 then
        for _, button in ipairs(menu.buttons) do button:Hide() end
        if not menu.emptyText then
            menu.emptyText = menu:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            menu.emptyText:SetPoint("CENTER", menu, "CENTER")
        end
        menu.emptyText:SetText(hiddenCount > 0 and L("ALL_HIDDEN") or L(isTrinket and "NO_TRINKETS" or "NO_ITEMS"))
        menu.emptyText:Show()
        menu:SetSize(hiddenCount > 0 and 120 or 96, 32)
        if hideMenuBorder then
            ClearFrameBackdrop(menu)
        else
            ApplyTooltipBackdrop(menu)
        end
        menu:Show()
        return
    elseif menu.emptyText then
        menu.emptyText:Hide()
    end

    -- Grid layout (Multi-Column)
    local cols = TrinketMenuDB.columns or 4
    if cols < 1 then cols = 1 end
    local numItems = #items
    local numCols = math.min(numItems, cols)
    local numRows = math.ceil(numItems / cols)
    local mounts
    if isTrinket then mounts = self:GetMountTrinkets() end

    for index, item in ipairs(items) do
        local button = menu.buttons[index]
        if not button then
            button = CreateItemButton(nil, menu)
            button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            button:SetScript("OnLeave", function()
                GameTooltip:Hide()
                addon:ScheduleMenuHide()
            end)
            menu.buttons[index] = button
        end

        local colIdx = (index - 1) % cols
        local rowIdx = math.floor((index - 1) / cols)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", menu, "TOPLEFT", pad + colIdx * (BUTTON_SIZE + btnGap), -pad - rowIdx * (BUTTON_SIZE + btnGap))
        
        button.item = item
        button.icon:SetTexture(item.icon)
        button.icon:SetDesaturated(item.equippedSlot and true or false)
        ShowHiddenLook(button, item)

        -- Auto-queue rank badge
        local queueRank = isTrinket and addon:GetAutoQueueRank(slotID, item.id)
        if queueRank then
            button.rankText:SetText(tostring(queueRank))
            button.rankText:Show()
        else
            button.rankText:Hide()
        end

        -- Leveling BiS Advisor synergy
        local isBis = false
        local LBA = _G.LevelingBiSAdvisor
        if isTrinket and LBA and LBA.Scoring then
            local currentBiS = LBA.Scoring.currentBiS
            if currentBiS and currentBiS["Trinket"] then
                local list = currentBiS["Trinket"]
                if slotID == 13 and list[1] then
                    local candId = list[1].id or (list[1].item and list[1].item.id)
                    if candId == item.id then isBis = true end
                elseif slotID == 14 then
                    local t1Id = list[1] and (list[1].id or (list[1].item and list[1].item.id))
                    local t1Group = list[1] and list[1].data and list[1].data.uniqueGroup
                    for i = 2, #list do
                        local cand = list[i]
                        local candId = cand.id or (cand.item and cand.item.id)
                        local candGroup = cand.data and cand.data.uniqueGroup
                        local conflict = (candId == t1Id) or (t1Group and candGroup and t1Group == candGroup)
                        if not conflict then
                            if candId == item.id then isBis = true end
                            break
                        end
                    end
                end
            elseif LBA.Scoring.BestBySlot then
                local slotKey = slotID == 14 and "Trinket2" or "Trinket"
                local bestList = LBA.Scoring.BestBySlot[slotKey]
                if bestList and bestList[1] and bestList[1].item and bestList[1].item.id == item.id then
                    isBis = true
                end
            end
        end

        if not button.bisBorder then
            button.bisBorder = button:CreateTexture(nil, "OVERLAY")
            button.bisBorder:SetPoint("TOPLEFT", button, "TOPLEFT", -2, 2)
            button.bisBorder:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 2, -2)
            button.bisBorder:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
            button.bisBorder:SetBlendMode("ADD")
            button.bisBorder:SetVertexColor(1.0, 0.82, 0.0, 1.0)
        end
        if isBis then button.bisBorder:Show() else button.bisBorder:Hide() end

        button:SetScript("OnClick", function(_, mouseButton)
            if isTrinket and IsAltKeyDown() then
                addon:ToggleAutoQueueItem(slotID, item)
                return
            end
            if isTrinket and IsShiftKeyDown() then
                if addon:CanHideTrinkets() then addon:ToggleHiddenTrinket(item, slotID) else addon:ShiftClickLink(item) end
                return
            end
            -- Classic clicks (original TrinketMenu style): left-click equips in Trinket 1 and right-click
            -- in Trinket 2, whichever slot opened the list. Otherwise only left-click equips, in that slot.
            local targetSlot = slotID
            if isTrinket and TrinketMenuDB.classicClicks then
                targetSlot = (mouseButton == "RightButton") and 14 or 13
            elseif mouseButton == "RightButton" then
                return
            end
            if isTrinket and IsControlKeyDown and IsControlKeyDown() then
                addon:SetMountTrinket(item, targetSlot)
                return
            end
            if not isTrinket and IsControlKeyDown and IsControlKeyDown() and addon:IsRideSlot(slotID) then
                addon:SetRideGear(item, slotID)
                return
            end
            addon:EquipByHand(item, targetSlot)
            menu:Hide()
        end)
        button:SetScript("OnEnter", function(self)
            if TooltipsHidden() then return end
            addon:OwnItemTooltip(self, "ANCHOR_RIGHT")
            if item.link then
                GameTooltip:SetHyperlink(item.link)
            else
                GameTooltip:SetText(item.name)
            end
            if item.equippedSlotLabel then
                GameTooltip:AddLine(L("EQUIPPED_IN", item.equippedSlotLabel), 0.45, 0.85, 1)
            end
            if item.twoHanded then
                GameTooltip:AddLine(L("TWO_HAND_NOTE"), 1, 0.82, 0.3, true)
            end
            if isBis then
                GameTooltip:AddLine(L("BIS_RECOMMENDED"), 1.0, 0.82, 0.0)
            end
            local mountSlot = isTrinket and addon:MountSlotOf(item.id, mounts)
            if mountSlot then
                GameTooltip:AddLine(L("MOUNT_TRINKET_TAG", SlotLabel(mountSlot)), 0.55, 1, 0.55)
            end
            if isTrinket and TrinketMenuDB.classicClicks then
                GameTooltip:AddLine(L("CLICK_EQUIP_CLASSIC", L("TRINKET1"), L("TRINKET2")), 0.65, 0.85, 1, true)
            else
                GameTooltip:AddLine(L("CLICK_EQUIP", SlotLabel(slotID)), 0.65, 0.85, 1)
            end
            if not isTrinket and addon:IsRideSlot(slotID) then
                if TrinketMenuDB.rideGear and TrinketMenuDB.rideGear[slotID] == item.id then
                    GameTooltip:AddLine(L("RIDE_TAG", SlotLabel(slotID)), 0.55, 1, 0.55)
                end
                GameTooltip:AddLine(L("HINT_RIDE"), 0.4, 0.8, 1)
            end
            if isTrinket then
                GameTooltip:AddLine(L("HINT_AUTOQUEUE"), 0.4, 0.8, 1)
                GameTooltip:AddLine(L("HINT_MOUNT"), 0.4, 0.8, 1)
                if item.hidden then
                    GameTooltip:AddLine(L("HIDDEN_TAG"), 1, 0.5, 0.5, true)
                    GameTooltip:AddLine(L("HINT_UNHIDE"), 0.4, 0.8, 1)
                elseif addon:CanHideTrinkets() then
                    GameTooltip:AddLine(L("HINT_HIDE"), 0.4, 0.8, 1)
                end
            end
            GameTooltip:Show()
        end)
        button:Show()
    end

    for index = #items + 1, #menu.buttons do
        menu.buttons[index]:Hide()
    end

    menu:SetSize(numCols * (BUTTON_SIZE + btnGap) - btnGap + pad * 2, numRows * (BUTTON_SIZE + btnGap) - btnGap + pad * 2)
    if hideMenuBorder then
        ClearFrameBackdrop(menu)
    else
        ApplyTooltipBackdrop(menu, thinBorder)
    end
    menu:Show()
    self:ApplyScale()
    self:UpdateCooldowns()
end

-- ============================================================
-- WEAPON LISTS IN COMBAT
-- ============================================================
-- In combat the game only lets a secure macro change weapons, and secure buttons can only be set up out of combat.
-- So each weapon slot keeps a secure list ready, made again before every fight, that opens from the slot's button.
function addon:CombatListOpens(slotID)
    return (InCombatLockdown and InCombatLockdown()) and COMBAT_SWAP_SLOTS[slotID]
        and self.combatLists and self.combatLists[slotID] and true or false
end

function addon:CreateCombatList(slotID, slotButton)
    local list = CreateFrame("Frame", "ForeverTrinketMenuCombatList" .. slotID, slotButton,
        "SecureHandlerBaseTemplate,BackdropTemplate")
    list:SetFrameStrata("DIALOG")
    list:EnableMouse(true)
    list:SetBackdrop(TOOLTIP_BACKDROP)
    list:SetBackdropColor(0, 0, 0, 0.94)
    list:Hide()
    list.buttons = {}
    local closeWhenLeft = [[ if not owner:IsUnderMouse(true) then owner:Hide() end ]]
    list:SetScript("OnLeave", function() end)
    SecureHandlerWrapScript(list, "OnLeave", list, closeWhenLeft)
    for index = 1, COMBAT_LIST_SIZE do
        local button = CreateItemButton("ForeverTrinketMenuCombatList" .. slotID .. "Item" .. index, list,
            "SecureActionButtonTemplate")
        button:RegisterForClicks("AnyUp", "AnyDown")
        button:SetAttribute("*type1", "macro")
        button:SetScript("OnEnter", function(self)
            if TooltipsHidden() or not self.itemLink then return end
            addon:OwnItemTooltip(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(self.itemLink)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        SecureHandlerWrapScript(button, "OnLeave", list, closeWhenLeft)
        SecureHandlerWrapScript(button, "OnClick", list, [[ return nil, "picked" ]],
            [[ if not down then owner:Hide() end ]])
        button:Hide()
        list.buttons[index] = button
    end
    SecureHandlerWrapScript(slotButton, "OnEnter", list, [[
        local count = owner:GetAttribute("ftm-count")
        if PlayerInCombat() and owner:GetAttribute("ftm-hover") and count and count > 0
            and (not owner:GetAttribute("ftm-shift") or IsShiftKeyDown()) then owner:Show() end
    ]])
    SecureHandlerWrapScript(slotButton, "OnLeave", list, closeWhenLeft)
    SecureHandlerWrapScript(slotButton, "OnClick", list, [[
        local count = owner:GetAttribute("ftm-count")
        if button == "RightButton" and not down and PlayerInCombat() and not owner:GetAttribute("ftm-hover")
            and count and count > 0 then
            if owner:IsShown() then owner:Hide() else owner:Show() end
        end
    ]])
    self.combatLists = self.combatLists or {}
    self.combatLists[slotID] = list
    return list
end

-- Sets the lists up with what you have now: the weapon you wear first, so you can go back to it in the same fight.
function addon:PrepareCombatLists()
    if (InCombatLockdown and InCombatLockdown()) or not self.gearFrame or not SecureHandlerWrapScript then return end
    local size, gap, pad = BUTTON_SIZE, 4, 4
    for slotID in pairs(COMBAT_SWAP_SLOTS) do
        local slotButton = self.gearFrame.buttons[slotID]
        local list = (self.combatLists and self.combatLists[slotID]) or self:CreateCombatList(slotID, slotButton)
        local items = {}
        for _, item in ipairs(GetAvailableGear(slotID)) do
            if #items < COMBAT_LIST_SIZE and (not item.equippedSlot or item.equippedSlot == slotID) then
                items[#items + 1] = item
            end
        end
        local columns = math.max(1, math.min(TrinketMenuDB.columns or 4, COMBAT_LIST_SIZE))
        for index, button in ipairs(list.buttons) do
            local item = items[index]
            button:ClearAllPoints()
            if item then
                local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
                button:SetPoint("TOPLEFT", list, "TOPLEFT", pad + column * (size + gap), -pad - row * (size + gap))
                button.icon:SetTexture(item.icon)
                button.itemLink = item.link
                button.macroText = "/equipslot " .. EquipSlotFor(item, slotID) .. " item:" .. item.id
                button:SetAttribute("*macrotext1", button.macroText)
                button:Show()
            else
                button.itemLink, button.macroText = nil, nil
                button:SetAttribute("*macrotext1", nil)
                button:Hide()
            end
        end
        local shownColumns = math.max(1, math.min(#items, columns))
        local rows = math.max(1, math.ceil(#items / columns))
        list:SetSize(pad * 2 + shownColumns * size + (shownColumns - 1) * gap, pad * 2 + rows * size + (rows - 1) * gap)
        list:ClearAllPoints()
        local side = self:GetMenuSide()
        if side == "down" then
            list:SetPoint("TOPLEFT", slotButton, "BOTTOMLEFT", -pad, 0)
        elseif side == "up" then
            list:SetPoint("BOTTOMLEFT", slotButton, "TOPLEFT", -pad, 0)
        elseif side == "left" then
            list:SetPoint("TOPRIGHT", slotButton, "TOPLEFT", 0, pad)
        else
            list:SetPoint("TOPLEFT", slotButton, "TOPRIGHT", 0, pad)
        end
        list:SetAttribute("ftm-count", #items)
        list:SetAttribute("ftm-hover", TrinketMenuDB.menuOnHover ~= false)
        list:SetAttribute("ftm-shift", self:ListNeedsShift())
        ApplyTooltipBackdrop(list, MenuBorder() ~= "normal")
        for _, button in ipairs(list.buttons) do SkinItemButton(button) end
        list:SetScale(self:ListScale() / (TrinketMenuDB.scale or 1.0))
    end
end

function addon:ScheduleMenuHide()
    local menu = self.itemMenu
    if not menu or not menu:IsShown() or TrinketMenuDB.menuOnHover == false then return end
    if not (C_Timer and C_Timer.After) then
        menu:Hide()
        return
    end
    C_Timer.After(0.3, function()
        if not menu:IsShown() or menu:IsMouseOver() then return end
        local overSlot = false
        addon:ForEachSlotButton(function(_, slot)
            if slot:IsShown() and slot:IsMouseOver() then overSlot = true end
        end)
        if not overSlot then menu:Hide() end
    end)
end

-- ============================================================
-- PINNED TRINKET LIST (optional, off by default)
-- ============================================================
-- All your trinkets in a window of their own that stays open where you put it (shown with the bar).
-- Left-click equips in Trinket 1 and right-click in Trinket 2; Alt+click adds to that slot's auto-rotation and
-- Ctrl+click makes it that slot's mount trinket. Drag the border, or Shift+drag an icon, to move it.
local function PinnedClick(button, mouseButton)
    local item = button.item
    if not item then return end
    local slotID = (mouseButton == "RightButton") and 14 or 13
    if IsAltKeyDown() then
        addon:ToggleAutoQueueItem(slotID, item)
    elseif IsShiftKeyDown() then
        if addon:CanHideTrinkets() then addon:ToggleHiddenTrinket(item) else addon:ShiftClickLink(item) end
    elseif IsControlKeyDown and IsControlKeyDown() then
        addon:SetMountTrinket(item, slotID)
    else
        addon:EquipByHand(item, slotID)
    end
end

local function PinnedEnter(button)
    local item = button.item
    if not item or TooltipsHidden() then return end
    addon:OwnItemTooltip(button, "ANCHOR_RIGHT")
    if item.link then
        GameTooltip:SetHyperlink(item.link)
    else
        GameTooltip:SetText(item.name)
    end
    if item.equippedSlotLabel then
        GameTooltip:AddLine(L("EQUIPPED_IN", item.equippedSlotLabel), 0.45, 0.85, 1)
    end
    local mountSlot = addon:MountSlotOf(item.id)
    if mountSlot then
        GameTooltip:AddLine(L("MOUNT_TRINKET_TAG", SlotLabel(mountSlot)), 0.55, 1, 0.55)
    end
    GameTooltip:AddLine(L("CLICK_EQUIP_CLASSIC", L("TRINKET1"), L("TRINKET2")), 0.65, 0.85, 1, true)
    GameTooltip:AddLine(L("PINNED_HINT"), 0.4, 0.8, 1, true)
    if item.hidden then
        GameTooltip:AddLine(L("HIDDEN_TAG"), 1, 0.5, 0.5, true)
        GameTooltip:AddLine(L("HINT_UNHIDE"), 0.4, 0.8, 1)
    elseif addon:CanHideTrinkets() then
        GameTooltip:AddLine(L("HINT_HIDE"), 0.4, 0.8, 1)
    end
    GameTooltip:Show()
end

function addon:CreatePinned()
    if self.pinned then return self.pinned end
    local frame = CreateFrame("Frame", "ForeverTrinketMenuPinned", UIParent, "BackdropTemplate")
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    local position = TrinketMenuDB.pinnedPosition
    if position then
        frame:SetPoint(position.point or "CENTER", UIParent, position.relativePoint or "CENTER", position.x or 0, position.y or 0)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    end
    function frame.StartMove()
        if TrinketMenuDB.locked then return end
        frame:StartMoving()
    end
    function frame.StopMove()
        frame:StopMovingOrSizing()
        local point, _, relativePoint, x, y = frame:GetPoint()
        TrinketMenuDB.pinnedPosition = { point = point, relativePoint = relativePoint, x = x, y = y }
    end
    frame:SetScript("OnDragStart", frame.StartMove)
    frame:SetScript("OnDragStop", frame.StopMove)
    frame.buttons = {}
    frame:Hide()
    self.pinned = frame
    return frame
end

-- Shows, fills or hides the pinned list: it is shown while the option is on and the trinket bar is shown.
function addon:RefreshPinned()
    self:RefreshPinnedGear()
    if not (TrinketMenuDB and TrinketMenuDB.pinnedList and self.window and self.window:IsShown()) then
        if self.pinned then self.pinned:Hide() end
        return
    end
    local frame = self:CreatePinned()
    local items, hiddenCount = FilterListItems(PlaceItems(GetAvailableTrinkets(13), "trinket"), true)

    local border = MenuBorder()
    local hideBorder = border == "none"
    local flat = IsFlatSkin()
    -- Without a border the window keeps a small edge, so there is still something to drag.
    local pad = (hideBorder or flat) and 4 or (border == "thin" and 5) or 10
    local gap = (hideBorder or flat or border == "thin") and 4 or 6
    local cols = math.max(1, TrinketMenuDB.columns or 4)

    for index, item in ipairs(items) do
        local button = frame.buttons[index]
        if not button then
            button = CreateItemButton(nil, frame)
            button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            button:RegisterForDrag("LeftButton")
            button:SetScript("OnDragStart", function() if IsShiftKeyDown() then frame.StartMove() end end)
            button:SetScript("OnDragStop", frame.StopMove)
            button:SetScript("OnClick", PinnedClick)
            button:SetScript("OnEnter", PinnedEnter)
            button:SetScript("OnLeave", function() GameTooltip:Hide() end)
            -- Which slot an equipped trinket is in: 1 or 2, bottom right.
            button.slotText = button.timeText:GetParent():CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
            button.slotText:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
            frame.buttons[index] = button
        end
        SkinItemButton(button)
        local col = (index - 1) % cols
        local row = math.floor((index - 1) / cols)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", frame, "TOPLEFT", pad + col * (BUTTON_SIZE + gap), -pad - row * (BUTTON_SIZE + gap))
        button.item = item
        button.icon:SetTexture(item.icon)
        button.icon:SetDesaturated(item.equippedSlot and true or false)
        ShowHiddenLook(button, item)
        button.slotText:SetText(item.equippedSlot == 13 and "1" or item.equippedSlot == 14 and "2" or "")
        button:Show()
    end
    for index = #items + 1, #frame.buttons do
        frame.buttons[index]:Hide()
    end

    if #items == 0 then
        if not frame.emptyText then
            frame.emptyText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            frame.emptyText:SetPoint("CENTER", frame, "CENTER")
        end
        frame.emptyText:SetText(hiddenCount > 0 and L("ALL_HIDDEN") or L("NO_TRINKETS"))
        frame.emptyText:Show()
        frame:SetSize(hiddenCount > 0 and 120 or 96, 32)
    else
        if frame.emptyText then frame.emptyText:Hide() end
        local numCols = math.min(#items, cols)
        local numRows = math.ceil(#items / cols)
        frame:SetSize(numCols * (BUTTON_SIZE + gap) - gap + pad * 2, numRows * (BUTTON_SIZE + gap) - gap + pad * 2)
    end
    if hideBorder then
        ClearFrameBackdrop(frame)
    else
        ApplyTooltipBackdrop(frame, border == "thin")
    end
    frame:SetScale(self:ListScale())
    frame:Show()
    for _, button in ipairs(frame.buttons) do
        if button:IsShown() and button.item then
            UpdateButtonCooldown(button, GetItemCooldownInfo(button.item.id))
        end
    end
end

function addon:SetPinnedList(enabled)
    TrinketMenuDB.pinnedList = enabled and true or false
    Print(TrinketMenuDB.pinnedList and L("PINNED_ON") or L("PINNED_OFF"))
    if TrinketMenuDB.pinnedList and not (self.window and self.window:IsShown()) then
        Print(L("PINNED_BAR_HIDDEN"))
    end
    self:RefreshPinned()
    self:UpdateOptionsText()
end


-- ============================================================
-- PINNED GEAR LISTS (optional, off by default)
-- ============================================================
-- Like the pinned trinket list, for the usable gear bar: a window with one row per slot of the gear bar (helmet,
-- cloak, weapons...), each with the items you carry for that slot. Click one to put it on in that slot. The worn one
-- is greyed. Shown while the gear bar is; drag its border (or Shift+drag an icon) to move it.
-- Written as methods: TrinketMenu.lua's main chunk is at Lua's 200 locals limit.
function addon.PinnedGearClick(button)
    local item, slotID = button.item, button.gearSlot
    if not (item and slotID) then return end
    if IsShiftKeyDown() then
        addon:ShiftClickLink(item)
    elseif IsControlKeyDown and IsControlKeyDown() and addon:IsRideSlot(slotID) then
        addon:SetRideGear(item, slotID)
    elseif item.equippedSlot ~= slotID then
        addon:EquipByHand(item, slotID)
    end
end

function addon.PinnedGearEnter(button)
    local item = button.item
    if not item or TooltipsHidden() then return end
    addon:OwnItemTooltip(button, "ANCHOR_RIGHT")
    if item.link then GameTooltip:SetHyperlink(item.link) else GameTooltip:SetText(item.name) end
    if item.equippedSlotLabel then
        GameTooltip:AddLine(L("EQUIPPED_IN", item.equippedSlotLabel), 0.45, 0.85, 1)
    end
    GameTooltip:AddLine(L("PIN_GEAR_HINT", GearSlotName(button.gearSlot)), 0.4, 0.8, 1, true)
    GameTooltip:Show()
end

function addon:CreatePinnedGear()
    if self.pinnedGear then return self.pinnedGear end
    local frame = CreateFrame("Frame", "ForeverTrinketMenuPinnedGear", UIParent, "BackdropTemplate")
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    local position = TrinketMenuDB.pinnedGearPosition
    if position then
        frame:SetPoint(position.point or "CENTER", UIParent, position.relativePoint or "CENTER", position.x or 0, position.y or 0)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, -80)
    end
    function frame.StartMove()
        if TrinketMenuDB.locked then return end
        frame:StartMoving()
    end
    function frame.StopMove()
        frame:StopMovingOrSizing()
        local point, _, relativePoint, x, y = frame:GetPoint()
        TrinketMenuDB.pinnedGearPosition = { point = point, relativePoint = relativePoint, x = x, y = y }
    end
    frame:SetScript("OnDragStart", frame.StartMove)
    frame:SetScript("OnDragStop", frame.StopMove)
    frame.buttons = {}
    frame:Hide()
    self.pinnedGear = frame
    return frame
end

-- Shown while the option is on and the gear bar has slots (and the trinket bar is shown, like the pinned list).
function addon:RefreshPinnedGear()
    local slots = (TrinketMenuDB and TrinketMenuDB.pinnedGear and TrinketMenuDB.gearBar and self.window
        and self.window:IsShown()) and GetUsableGearSlots() or {}
    if #slots == 0 then
        if self.pinnedGear then self.pinnedGear:Hide() end
        return
    end
    local frame = self:CreatePinnedGear()
    local border = MenuBorder()
    local hideBorder = border == "none"
    local flat = IsFlatSkin()
    local pad = (hideBorder or flat) and 4 or (border == "thin" and 5) or 10
    local gap = (hideBorder or flat or border == "thin") and 4 or 6
    local used, widest, rows = 0, 0, 0
    for _, slotID in ipairs(slots) do
        local items = PlaceItems(GetAvailableGear(slotID), ListKey(slotID))
        if #items > 0 then
            for col, item in ipairs(items) do
                used = used + 1
                local button = frame.buttons[used]
                if not button then
                    button = CreateItemButton(nil, frame)
                    button:RegisterForClicks("LeftButtonUp")
                    button:RegisterForDrag("LeftButton")
                    button:SetScript("OnDragStart", function() if IsShiftKeyDown() then frame.StartMove() end end)
                    button:SetScript("OnDragStop", frame.StopMove)
                    button:SetScript("OnClick", addon.PinnedGearClick)
                    button:SetScript("OnEnter", addon.PinnedGearEnter)
                    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
                    frame.buttons[used] = button
                end
                SkinItemButton(button)
                button:ClearAllPoints()
                button:SetPoint("TOPLEFT", frame, "TOPLEFT", pad + (col - 1) * (BUTTON_SIZE + gap),
                    -pad - rows * (BUTTON_SIZE + gap))
                button.item, button.gearSlot = item, slotID
                button.icon:SetTexture(item.icon)
                button.icon:SetDesaturated(item.equippedSlot == slotID)
                button.icon:SetAlpha(1)
                button:Show()
            end
            widest = math.max(widest, #items)
            rows = rows + 1
        end
    end
    for index = used + 1, #frame.buttons do frame.buttons[index]:Hide() end
    if rows == 0 then
        frame:Hide()
        return
    end
    frame:SetSize(widest * (BUTTON_SIZE + gap) - gap + pad * 2, rows * (BUTTON_SIZE + gap) - gap + pad * 2)
    if hideBorder then
        ClearFrameBackdrop(frame)
    else
        ApplyTooltipBackdrop(frame, border == "thin")
    end
    frame:SetScale(self:ListScale())
    frame:Show()
    for _, button in ipairs(frame.buttons) do
        if button:IsShown() and button.item then
            UpdateButtonCooldown(button, GetItemCooldownInfo(button.item.id))
        end
    end
end

function addon:SetPinnedGear(enabled)
    TrinketMenuDB.pinnedGear = enabled and true or false
    Print(L(enabled and "PIN_GEAR_ON" or "PIN_GEAR_OFF"))
    if enabled and not TrinketMenuDB.gearBar then Print(L("PIN_GEAR_NO_BAR")) end
    self:RefreshPinnedGear()
    self:UpdateOptionsText()
end

-- Minimap button shown or hidden (also /trinketmenu minimap).
function addon:SetHideMinimap(enabled)
    TrinketMenuDB.hideMinimapButton = enabled and true or false
    self:ApplyMinimapVisibility()
    Print(TrinketMenuDB.hideMinimapButton and L("MINIMAP_BUTTON_HIDDEN") or L("MINIMAP_BUTTON_SHOWN"))
    self:UpdateOptionsText()
end

-- Action bar buttons whose key can be read: the game's bars (name, binding command) and other bar addons
-- (their buttons write their own key in .HotKey).
local ACTION_BARS = {
    { "ActionButton", "ACTIONBUTTON", 12 },
    { "MultiBarBottomLeftButton", "MULTIACTIONBAR1BUTTON", 12 },
    { "MultiBarBottomRightButton", "MULTIACTIONBAR2BUTTON", 12 },
    { "MultiBarRightButton", "MULTIACTIONBAR3BUTTON", 12 },
    { "MultiBarLeftButton", "MULTIACTIONBAR4BUTTON", 12 },
    { "MultiBar5Button", "MULTIACTIONBAR5BUTTON", 12 },
    { "MultiBar6Button", "MULTIACTIONBAR6BUTTON", 12 },
    { "MultiBar7Button", "MULTIACTIONBAR7BUTTON", 12 },
    { "BT4Button", nil, 180 },
    { "DominosActionButton", nil, 168 },
}
for bar = 1, 15 do ACTION_BARS[#ACTION_BARS + 1] = { "ElvUI_Bar" .. bar .. "Button", nil, 12 } end

local function Readable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end

-- True when a macro uses this equipment slot: "/use 13", "/use [mod:shift] 14", "/cast 13"...
local function MacroUsesSlot(body, slotID)
    if type(body) ~= "string" then return false end
    local wanted = tostring(slotID)
    for line in body:gmatch("[^\r\n]+") do
        local command, rest = line:match("^%s*/(%a+)%s+(.*)$")
        command = command and command:lower()
        if command == "use" or command == "cast" or command == "usar" then
            for part in (rest .. ";"):gmatch("([^;]*);") do
                if part:gsub("%b[]", ""):match("^%s*(.-)%s*$") == wanted then return true end
            end
        end
    end
    return false
end

-- Does action slot `action` use this equipment slot (a macro for it, or the item worn there)?
local function ActionUsesSlot(action, slotID, wornID)
    local ok, kind, id = pcall(GetActionInfo, action)
    if not ok or not Readable(kind) or not Readable(id) then return false end
    if kind == "item" then return wornID ~= nil and id == wornID end
    if kind ~= "macro" or not GetMacroBody then return false end
    local okBody, body = pcall(GetMacroBody, id)
    if okBody and Readable(body) and body then return MacroUsesSlot(body, slotID) end
    -- some clients give a spell for a macro: find it by the name written on the button
    local okText, text = pcall(GetActionText, action)
    if okText and Readable(text) and text and GetMacroIndexByName then
        local index = GetMacroIndexByName(text)
        if index and index > 0 then
            local okByName, byName = pcall(GetMacroBody, index)
            return okByName and Readable(byName) and MacroUsesSlot(byName, slotID) or false
        end
    end
    return false
end

-- The key of the first action bar button that uses this equipment slot, or nil.
local function ActionBarKey(slotID)
    if not (GetActionInfo and _G) then return nil end
    local wornID = GetInventoryItemID("player", slotID)
    for _, bar in ipairs(ACTION_BARS) do
        local prefix, command, count = bar[1], bar[2], bar[3]
        for index = 1, count do
            local button = _G[prefix .. index]
            if not button then
                if index == 1 then break end
            else
                local action = button.action
                if type(action) ~= "number" and button.GetAttribute then
                    local okAttr, attr = pcall(button.GetAttribute, button, "action")
                    action = okAttr and tonumber(attr) or nil
                end
                if type(action) == "number" and ActionUsesSlot(action, slotID, wornID) then
                    local key = command and GetBindingKey and GetBindingKey(command .. index)
                    if not key and GetBindingKey and button.GetName then
                        local name = button:GetName()
                        key = GetBindingKey("CLICK " .. name .. ":LeftButton") or GetBindingKey("CLICK " .. name .. ":Keybind")
                            or GetBindingKey("CLICK " .. name .. ":HOTKEY")
                    end
                    if key then return GetBindingText and GetBindingText(key, 1) or key end
                    local hotkey = button.HotKey
                    local okText, text = pcall(function() return hotkey and hotkey:GetText() end)
                    if okText and Readable(text) and type(text) == "string" and text ~= ""
                        and text ~= (RANGE_INDICATOR or "\226\151\143") then
                        return text
                    end
                end
            end
        end
    end
end

-- Action bars, macros or gear changed: the keys are read again a moment later (those events come in bursts).
function addon:ScheduleHotkeyUpdate()
    if not self.window or self.hotkeyUpdatePending then return end
    if not (C_Timer and C_Timer.After) then return self:UpdateHotkeys() end
    self.hotkeyUpdatePending = true
    C_Timer.After(0.3, function()
        addon.hotkeyUpdatePending = nil
        addon:UpdateHotkeys()
    end)
end

-- Key bindings written on the bar buttons (on unless turned off; only shown when a key is bound): the addon's own
-- (Key Bindings > Trinket Menu), or else the key of an action bar button with a macro like "/use 13" or the item.
function addon:UpdateHotkeys()
    local show = not (TrinketMenuDB and TrinketMenuDB.showKeybinds == false)
    self:ForEachSlotButton(function(slotID, button)
        if not button.hotkey then return end
        local name = button:GetName()
        local key = show and name and GetBindingKey and GetBindingKey("CLICK " .. name .. ":LeftButton")
        local text = key and GetBindingText and GetBindingText(key, 1) or key or ""
        if text == "" and show then text = ActionBarKey(slotID) or "" end
        if text ~= "" then
            button.hotkey:SetText(text)
            button.hotkey:Show()
        else
            button.hotkey:SetText("")
            button.hotkey:Hide()
        end
    end)
end

function addon:SetShowKeybinds(enabled)
    TrinketMenuDB.showKeybinds = enabled and true or false
    self:UpdateHotkeys()
    Print(TrinketMenuDB.showKeybinds and L("KEYBINDS_SHOWN") or L("KEYBINDS_HIDDEN"))
    self:UpdateOptionsText()
end

-- Key bindings for every gear slot (1.9.6, user_b9rqb6wsfznimy3z and jeremydbeaats): Escape > Key Bindings >
-- Trinket Menu lists "Use Head", "Use Hands"... (Bindings.xml). Each one clicks a hidden secure button that does
-- /use <slot>, so it works without the gear bar. On by default since 1.9.6.5 (TrinketMenuDB.slotKeybinds, can be
-- turned off): the buttons are only made when it is on, and when it is off the bindings' header in the game's window
-- says how to turn it on.
addon.SLOT_KEY_SLOTS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 16, 17, 18 }
addon.SLOT_KEY_PREFIX = "ForeverTrinketMenuUseSlot"

function addon:SlotKeybindsOn()
    return TrinketMenuDB ~= nil and TrinketMenuDB.slotKeybinds ~= false
end

function addon:UpdateSlotKeybindHeader()
    _G["BINDING_HEADER_FOREVERTRINKETMENUSLOTS"] = self:SlotKeybindsOn() and L("SLOT_KEYS_HEADER")
        or L("SLOT_KEYS_HEADER_OFF")
end

-- Makes (or switches off) the hidden buttons. Secure buttons can't change in combat: then it waits for the end.
function addon:ApplySlotKeybinds()
    self:UpdateSlotKeybindHeader()
    if InCombatLockdown() then
        self.slotKeybindsPending = true
        return
    end
    self.slotKeybindsPending = nil
    local on = self:SlotKeybindsOn()
    for _, slotID in ipairs(self.SLOT_KEY_SLOTS) do
        local name = self.SLOT_KEY_PREFIX .. slotID
        local button = _G[name]
        if on and not button then
            button = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
            button:Hide()
            button:RegisterForClicks("AnyUp", "AnyDown")
            button.slotID = slotID
        end
        if button then
            -- off: the button stays (it can't be deleted) but does nothing
            button:SetAttribute("*type1", on and "macro" or nil)
            button:SetAttribute("*macrotext1", on and ("/use " .. slotID) or nil)
        end
    end
end

function addon:SetSlotKeybinds(enabled)
    TrinketMenuDB.slotKeybinds = enabled and true or false
    TrinketMenuDB.slotKeybindsSet = true -- chosen by hand: kept from now on
    self:ApplySlotKeybinds()
    if self.slotKeybindsPending then
        Print(L("SLOT_KEYS_AFTER_COMBAT"))
    else
        Print(TrinketMenuDB.slotKeybinds and L("SLOT_KEYS_ON") or L("SLOT_KEYS_OFF"))
    end
    self:UpdateOptionsText()
end

-- Trinkets hidden from the list and the pinned window (Shift+click). Holding Shift shows them, greyed out,
-- so they can be shown again. TrinketMenuDB.hiddenTrinkets = { [itemID] = true }.
-- Since 1.8.17 hiding is an option, off by default (TrinketMenuDB.shiftHide): a trinket hidden by a Shift+click by
-- mistake looked "missing". While it is off every trinket shows; the hidden list is kept for when it is turned on.
function addon:CanHideTrinkets()
    return TrinketMenuDB ~= nil and TrinketMenuDB.shiftHide == true
end

-- slotID: the list it is asked for. With "Hide per slot" (1.9.3, TrinketMenuDB.hidePerSlot) a trinket can be
-- hidden from one slot's list only: TrinketMenuDB.hiddenBySlot = { [13] = { [itemID] = true }, [14] = {...} }.
function addon:IsTrinketHidden(itemID, slotID)
    if itemID == nil or not (TrinketMenuDB and TrinketMenuDB.shiftHide == true) then return false end
    if TrinketMenuDB.hiddenTrinkets and TrinketMenuDB.hiddenTrinkets[itemID] == true then return true end
    local bySlot = TrinketMenuDB.hidePerSlot == true and slotID and TrinketMenuDB.hiddenBySlot
        and TrinketMenuDB.hiddenBySlot[slotID]
    return bySlot and bySlot[itemID] == true or false
end

function addon:SetHidePerSlot(enabled)
    TrinketMenuDB.hidePerSlot = enabled and true or nil
    Print(L(enabled and "HIDE_PER_SLOT_ON" or "HIDE_PER_SLOT_OFF"))
    self:RefreshItemMenu()
    self:RefreshQueuePanel()
    self:UpdateOptionsText()
end

function addon:SetShiftHide(enabled)
    TrinketMenuDB.shiftHide = enabled and true or false
    local count = 0
    for _ in pairs(TrinketMenuDB.hiddenTrinkets or {}) do count = count + 1 end
    Print(enabled and L("SHIFT_HIDE_ON", count) or L("SHIFT_HIDE_OFF"))
    self:RefreshItemMenu()
    self:RefreshQueuePanel()
    self:UpdateOptionsText()
end

-- Shift+click on a trinket with hiding off: its link in the chat box when one is open (like the game's lists).
function addon:ShiftClickLink(item)
    local box = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    if box and item and item.link and ChatEdit_InsertLink then ChatEdit_InsertLink(item.link) end
end

-- Shift shows the hidden trinkets only while the mouse is over the trinket bar, its menu or the pinned list, so
-- Shift used for spells while playing never opens them (and never, with the option off).
local function Over(frame)
    if not (frame and frame.IsShown and frame:IsShown()) then return false end
    if MouseIsOver then
        local ok, over = pcall(MouseIsOver, frame)
        return ok and over and true or false
    end
    return frame.IsMouseOver and frame:IsMouseOver() or false
end

function addon:ShiftShowsHidden()
    if not (TrinketMenuDB and TrinketMenuDB.shiftHide == true and TrinketMenuDB.shiftShowsHidden ~= false) then return false end
    if not (IsShiftKeyDown and IsShiftKeyDown()) then return false end
    return Over(self.itemMenu) or Over(self.pinned) or Over(self.window)
end

function addon:SetShiftShowsHidden(enabled)
    TrinketMenuDB.shiftShowsHidden = enabled and true or false
    Print(TrinketMenuDB.shiftShowsHidden and L("SHIFT_HIDDEN_ON") or L("SHIFT_HIDDEN_OFF"))
    self:RefreshItemMenu()
    self:UpdateOptionsText()
end

function addon:ToggleHiddenTrinket(item, slotID)
    if not item or not item.id then return end
    TrinketMenuDB.hiddenTrinkets = TrinketMenuDB.hiddenTrinkets or {}
    local name = item.name or L("ITEM_N", item.id)
    -- per slot: hidden from this slot's list only (one hidden from both before goes on being so until shown)
    if TrinketMenuDB.hidePerSlot == true and (slotID == 13 or slotID == 14)
        and not TrinketMenuDB.hiddenTrinkets[item.id] then
        TrinketMenuDB.hiddenBySlot = TrinketMenuDB.hiddenBySlot or {}
        local list = TrinketMenuDB.hiddenBySlot[slotID] or {}
        TrinketMenuDB.hiddenBySlot[slotID] = list
        local withKey = IsShiftKeyDown and IsShiftKeyDown()
        if withKey then self.toggledWhileShift = self.toggledWhileShift or {} end
        if list[item.id] then
            list[item.id] = nil
            if withKey then self.toggledWhileShift[item.id] = self.toggledWhileShift[item.id] ~= "hidden" and "shown" or nil end
            Print(L("TRINKET_UNHIDDEN_SLOT", name, SlotLabel(slotID)))
        else
            list[item.id] = true
            if withKey then self.toggledWhileShift[item.id] = self.toggledWhileShift[item.id] ~= "shown" and "hidden" or nil end
            Print(L("TRINKET_HIDDEN_SLOT", name, SlotLabel(slotID)))
        end
        self:RefreshItemMenu()
        self:RefreshQueuePanel()
        return
    end
    -- Shift+click in a list: the trinket keeps its place there until Shift is released.
    local withShift = IsShiftKeyDown and IsShiftKeyDown()
    if withShift then self.toggledWhileShift = self.toggledWhileShift or {} end
    if TrinketMenuDB.hiddenTrinkets[item.id] then
        TrinketMenuDB.hiddenTrinkets[item.id] = nil
        if withShift then
            -- shown again: it stays where it was (at the end, with the other hidden ones)
            self.toggledWhileShift[item.id] = self.toggledWhileShift[item.id] ~= "hidden" and "shown" or nil
        end
        Print(L("TRINKET_UNHIDDEN", name))
    else
        TrinketMenuDB.hiddenTrinkets[item.id] = true
        if withShift then
            self.toggledWhileShift[item.id] = self.toggledWhileShift[item.id] ~= "shown" and "hidden" or nil
        end
        Print(L("TRINKET_HIDDEN", name))
    end
    self:RefreshItemMenu()
    self:RefreshQueuePanel()
end

function addon:UnhideAllTrinkets()
    local count = 0
    for _ in pairs(TrinketMenuDB.hiddenTrinkets or {}) do count = count + 1 end
    for _, list in pairs(TrinketMenuDB.hiddenBySlot or {}) do
        for _ in pairs(list) do count = count + 1 end
    end
    TrinketMenuDB.hiddenTrinkets = {}
    TrinketMenuDB.hiddenBySlot = nil
    Print(L("TRINKETS_UNHIDDEN_ALL", count))
    self:RefreshItemMenu()
    self:RefreshQueuePanel()
end

-- The addon's own cooldown numbers on the buttons shown or hidden (also /trinketmenu cdtext). The dark cooldown
-- sweep stays, so an addon like OmniCC can still show its numbers without the two overlapping.
function addon:SetHideCooldownText(enabled)
    TrinketMenuDB.hideCooldownText = enabled and true or false
    self:UpdateCooldowns()
    Print(TrinketMenuDB.hideCooldownText and L("CD_TEXT_HIDDEN") or L("CD_TEXT_SHOWN"))
    self:UpdateOptionsText()
end

-- ---------- the look of the texts on the buttons (cooldown numbers, key bindings, rotation ranks, slot numbers)
-- Font, size (a percentage of the game's own size, so every text keeps its proportion) and outline; nothing chosen:
-- exactly the game's fonts as before. Asked for by bonkersnz.
addon.TEXT_FONTS = { arial = "Fonts\\ARIALN.TTF", friz = "Fonts\\FRIZQT__.TTF", skurri = "Fonts\\skurri.ttf",
                     morpheus = "Fonts\\MORPHEUS.ttf" }
addon.TEXT_FONT_ORDER = { "default", "friz", "skurri", "morpheus" } -- the game's numbers are already Arial Narrow
addon.TEXT_OUTLINES = { none = "", outline = "OUTLINE", thick = "THICKOUTLINE" }
addon.TEXT_OUTLINE_ORDER = { "default", "none", "outline", "thick" }
addon.TEXT_SIZE_MIN, addon.TEXT_SIZE_MAX = 50, 200

-- (1.9.5) The colour of the cooldown numbers (DemonThePowahLouiS): the game's gold as before, a fixed colour, or by
-- the time left (red under 5 seconds, yellow under a minute, white above, like OmniCC).
addon.TEXT_COLORS = { default = { 1, 0.9, 0.2 }, white = { 1, 1, 1 }, green = { 0.3, 1, 0.3 },
                      red = { 1, 0.25, 0.25 }, blue = { 0.4, 0.75, 1 } }
addon.TEXT_COLOR_ORDER = { "default", "white", "green", "red", "blue", "time" }

function addon:TextColorFor(remaining)
    local key = TrinketMenuDB and TrinketMenuDB.textColor or "default"
    if key == "time" then
        if remaining and remaining < 5 then return 1, 0.25, 0.25 end
        if remaining and remaining < 60 then return 1, 0.9, 0.2 end
        return 1, 1, 1
    end
    local c = self.TEXT_COLORS[key] or self.TEXT_COLORS.default
    return c[1], c[2], c[3]
end

function addon:SetTextColor(key)
    key = (key or ""):lower()
    if key ~= "time" and not self.TEXT_COLORS[key] then
        Print(L("TEXT_COLOR_USAGE"))
        return
    end
    TrinketMenuDB.textColor = key ~= "default" and key or nil
    self:UpdateCooldowns()
    Print(L("TEXT_COLOR_SET", L("COLOR_" .. key)))
    self:UpdateOptionsText()
end

function addon:StyleFontString(text)
    if not (text and text.GetFont and text.SetFont) then return end
    if not text.ftmBase then
        local path, size, flags = text:GetFont()
        if not path then return end
        text.ftmBase = { path = path, size = size or 12, flags = flags or "" }
    end
    local db, base = TrinketMenuDB or {}, text.ftmBase
    local path = self.TEXT_FONTS[db.textFont or ""] or base.path
    local flags = self.TEXT_OUTLINES[db.textOutline or ""] or base.flags
    local size = math.max(6, math.floor(base.size * (db.textSize or 100) / 100 + 0.5))
    text:SetFont(path, size, flags)
end

function addon:StyleButtonText(button)
    if not button then return end
    for _, key in ipairs({ "timeText", "hotkey", "rankText", "slotText" }) do
        self:StyleFontString(button[key])
    end
end

function addon:ApplyTextStyle()
    self:ForEachSlotButton(function(_, button) self:StyleButtonText(button) end)
    for _, list in pairs({ self.itemMenu, self.pinned, self.pinnedGear }) do
        for _, button in ipairs(list.buttons or {}) do self:StyleButtonText(button) end
    end
    for _, list in pairs(self.combatLists or {}) do
        for _, button in ipairs(list.buttons or {}) do self:StyleButtonText(button) end
    end
end

function addon:SetTextFont(key)
    key = (key or ""):lower()
    if key ~= "default" and not self.TEXT_FONTS[key] then
        Print(L("TEXT_FONT_USAGE"))
        return
    end
    TrinketMenuDB.textFont = key ~= "default" and key or nil
    self:ApplyTextStyle()
    Print(L("TEXT_FONT_SET", L("FONT_" .. key)))
    self:UpdateOptionsText()
end

function addon:SetTextSize(percent)
    percent = tonumber(percent)
    if not percent then
        Print(L("TEXT_SIZE_USAGE"))
        return
    end
    percent = math.floor(math.min(self.TEXT_SIZE_MAX, math.max(self.TEXT_SIZE_MIN, percent)) / 10 + 0.5) * 10
    TrinketMenuDB.textSize = percent ~= 100 and percent or nil
    self:ApplyTextStyle()
    Print(L("TEXT_SIZE_SET", percent))
    self:UpdateOptionsText()
end

function addon:SetTextOutline(key)
    key = (key or ""):lower()
    if key ~= "default" and not self.TEXT_OUTLINES[key] then
        Print(L("TEXT_OUTLINE_USAGE"))
        return
    end
    TrinketMenuDB.textOutline = key ~= "default" and key or nil
    self:ApplyTextStyle()
    Print(L("TEXT_OUTLINE_SET", L("OUTLINE_" .. key)))
    self:UpdateOptionsText()
end

local function CreateCenterAlertFrame()
    if addon.centerAlertFrame then return addon.centerAlertFrame end

    local f = CreateFrame("Frame", "ForeverTrinketMenuCenterAlert", UIParent)
    f:SetSize(76, 76)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(false)
    f:Hide()

    -- Solo la imagen pura del abalorio (sin recuadros ni bordes sobre la textura)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints(f)
    f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    addon.centerAlertFrame = f
    return f
end

-- soft: the "ready soon" warning, fainter and shorter than the ready alert.
function addon:ShowCenterAlert(itemID, soft)
    if not itemID then return end
    local f = CreateCenterAlertFrame()
    local icon
    if C_Item and C_Item.GetItemIconByID then
        icon = C_Item.GetItemIconByID(itemID)
    end
    if not icon and GetItemInfoInstant then
        local _, _, _, _, instantIcon = GetItemInfoInstant(itemID)
        icon = instantIcon
    end
    if not icon then
        local _, _, _, _, _, _, _, _, _, itemIcon = GetItemInfo(itemID)
        icon = itemIcon
    end
    icon = icon or GetInventoryItemTexture("player", 13) or EMPTY_ICON

    f.icon:SetTexture(icon)

    -- Initial opacity (0.80) to remain translucent and unobtrusive
    local startAlpha = soft and 0.45 or 0.80
    f:SetAlpha(startAlpha)
    f:Show()

    -- Smooth fade out animation (1.3s duration)
    f.timer = soft and 1.0 or 1.3
    f:SetScript("OnUpdate", function(self, elapsed)
        self.timer = self.timer - elapsed
        if self.timer <= 0.6 then
            self:SetAlpha(math.max(0, (self.timer / 0.6) * startAlpha))
        end
        if self.timer <= 0 then
            self:SetScript("OnUpdate", nil)
            self:Hide()
        end
    end)
end

-- ============================================================
-- 1.9.0: READY SOON WARNING, BAR OPACITY, LIST ONLY WITH SHIFT (options, all off by default)
-- ============================================================
-- (Addon methods, not locals: the main chunk is at Lua's 200 locals limit.)

-- Seconds left on a trinket's cooldown when the "ready soon" warning comes, or nil when it is off.
function addon:WarnSeconds()
    if not (TrinketMenuDB and TrinketMenuDB.warnSoon) then return nil end
    local seconds = tonumber(TrinketMenuDB.warnSeconds) or 30
    return math.max(5, math.min(120, seconds))
end

function addon:SetWarnSoon(on, quiet)
    TrinketMenuDB.warnSoon = on and true or nil
    if not quiet then
        Print(on and L("SOON_ON", self:WarnSeconds()) or L("SOON_OFF"), true)
    end
    self:UpdateOptionsText()
end

function addon:SetWarnSeconds(seconds)
    seconds = math.floor((tonumber(seconds) or 30) / 5 + 0.5) * 5
    TrinketMenuDB.warnSeconds = math.max(5, math.min(120, seconds))
    self:UpdateOptionsText()
end

-- Opacity of the trinket bar and the usable gear bar, in percent (10-100, nil = 100): one value in combat and one out
-- of combat. With the mouse over a bar, or a trinket list open, they are fully shown. (SetAlpha is allowed on secure
-- frames in combat, unlike Show and Hide.)
function addon:BarOpacity(inFight)
    -- (not "inFight and alphaCombat or alphaIdle": with combat at 100% (nil) that gave the out of combat value in
    -- combat too, 1.9.0)
    local value
    if inFight then value = TrinketMenuDB.alphaCombat else value = TrinketMenuDB.alphaIdle end
    value = tonumber(value) or 100
    return math.max(10, math.min(100, math.floor(value + 0.5)))
end

function addon:SetBarOpacity(inFight, percent)
    percent = math.max(10, math.min(100, math.floor((tonumber(percent) or 100) / 10 + 0.5) * 10))
    if inFight then
        TrinketMenuDB.alphaCombat = percent < 100 and percent or nil
    else
        TrinketMenuDB.alphaIdle = percent < 100 and percent or nil
    end
    self:ApplyBarAlpha(true)
    self:UpdateOptionsText()
end

function addon:BarIsLookedAt()
    local function Over(f) return f and f:IsShown() and f:IsMouseOver() end
    if Over(self.window) or Over(self.gearFrame) then return true end
    if self.itemMenu and self.itemMenu:IsShown() then return true end
    for _, list in pairs(self.combatLists or {}) do
        if list:IsShown() then return true end
    end
    return false
end

-- Only while the option is in use (a value under 100%), and only when the wanted opacity changes: other addons that
-- fade the interface (Forever Immersion) set the bars' alpha too, and 1.9.0 put it back to 100% every 0.25 s even
-- with the option untouched. force: the option was just changed (back to 100% sets it once, then leaves it alone).
function addon:ApplyBarAlpha(force)
    if not TrinketMenuDB then return end
    if not force and not (TrinketMenuDB.alphaCombat or TrinketMenuDB.alphaIdle) then return end
    local inFight = self.inFight or (InCombatLockdown and InCombatLockdown()) or false
    local alpha = self:BarOpacity(inFight) / 100
    if alpha < 1 and self:BarIsLookedAt() then alpha = 1 end
    self.barAlphaSet = self.barAlphaSet or {}
    for _, f in pairs({ self.window or false, self.gearFrame or false }) do
        if f and (force or self.barAlphaSet[f] ~= alpha) then
            f:SetAlpha(alpha)
            self.barAlphaSet[f] = alpha
        end
    end
end

-- The trinket list opens on mouse over only while Shift is held (like the original's "Menu On Shift").
function addon:ListNeedsShift()
    return TrinketMenuDB and TrinketMenuDB.menuOnShift == true and TrinketMenuDB.menuOnHover ~= false
end

function addon:HoverOpensList()
    if TrinketMenuDB.menuOnHover == false then return false end
    return not self:ListNeedsShift() or (IsShiftKeyDown and IsShiftKeyDown()) and true or false
end

function addon:SetMenuOnShift(on, quiet)
    TrinketMenuDB.menuOnShift = on and true or nil
    if not quiet then Print(L(on and "SHIFT_MENU_ON" or "SHIFT_MENU_OFF"), true) end
    -- the weapon lists in combat read it from an attribute, set before the next fight
    if not (InCombatLockdown and InCombatLockdown()) then self:PrepareCombatLists() end
    self:UpdateOptionsText()
end

-- Shift pressed with the mouse already over a bar button: its list opens now (out of combat; in combat the weapon
-- lists open when the mouse enters with Shift held).
function addon:OpenListUnderMouse()
    if not self:ListNeedsShift() or not (IsShiftKeyDown and IsShiftKeyDown()) then return end
    local menu = self.itemMenu
    self:ForEachSlotButton(function(slotID, slot)
        if slot:IsVisible() and slot:IsMouseOver() and not self:CombatListOpens(slotID)
            and not (menu and menu:IsShown() and menu.slotID == slotID) then
            self:ShowItemMenu(slot, slotID)
        end
    end)
end

function addon:UpdateCooldowns()
    self.cooldownTracker = self.cooldownTracker or {}
    self.cooldownItems = self.cooldownItems or {}
    self.cooldownLengths = self.cooldownLengths or {}
    if self.slotButtons then
        for slotID, slot in pairs(self.slotButtons) do
            local start, duration = GetInventoryItemCooldown("player", slotID)
            UpdateButtonCooldown(slot, start, duration)

            local itemID = GetInventoryItemID("player", slotID)
            local remaining = GetCooldownRemaining(start, duration)
            if remaining ~= nil then
                local prev = self.cooldownTracker[slotID] or 0
                -- Ready: the same trinket was still counting down on the previous check and has now
                -- finished. Swapping trinkets changes the item, so a swap never counts as "ready".
                -- Only a real cooldown of a trinket with a "Use:" effect counts: wanding or shooting puts every
                -- item on a short lock as long as the shot, and that is not worth an alert.
                if prev > 0 and remaining <= 0 and itemID and itemID == self.cooldownItems[slotID]
                    and (self.cooldownLengths[slotID] or 0) >= READY_MIN_COOLDOWN and ItemHasUse(itemID) then
                    -- Trinket ready: audio notification and button flash
                    if TrinketMenuDB.notifyReady ~= false then
                        Print(L("TRINKET_READY", GetItemName(itemID)))
                        self:ShowCenterAlert(itemID)
                        self:PlayReadySound()
                    end
                    if slot.flashTex then
                        slot.flashTex:Show()
                        if C_Timer and C_Timer.After then
                            C_Timer.After(0.8, function()
                                if slot.flashTex then slot.flashTex:Hide() end
                            end)
                        end
                    end
                end
                -- Ready soon (an option, off by default, like the original's "Notify at 30 sec"): the same trinket
                -- went below the chosen seconds left. Fainter than the ready alert, and no sound.
                local soon = self:WarnSeconds()
                if soon and prev > soon and remaining > 0 and remaining <= soon and itemID
                    and itemID == self.cooldownItems[slotID] and (self.cooldownLengths[slotID] or 0) > soon + 5
                    and ItemHasUse(itemID) then
                    Print(L("TRINKET_SOON", GetItemName(itemID), soon))
                    self:ShowCenterAlert(itemID, true)
                end
                self.cooldownTracker[slotID] = remaining
                self.cooldownItems[slotID] = itemID
                if remaining > 0 then self.cooldownLengths[slotID] = duration end
            end
        end
    end
    -- Usable gear bar: cooldown timers only (the ready alert is for trinkets).
    if self.gearFrame and self.gearFrame:IsShown() then
        for slotID, button in pairs(self.gearFrame.buttons) do
            if button:IsShown() then
                UpdateButtonCooldown(button, GetInventoryItemCooldown("player", slotID))
            end
        end
    end
    for _, list in pairs({ menu = self.itemMenu, pinned = self.pinned, pinnedGear = self.pinnedGear }) do
        if list:IsShown() then
            for _, button in ipairs(list.buttons) do
                if button:IsShown() and button.item then
                    UpdateButtonCooldown(button, GetItemCooldownInfo(button.item.id))
                end
            end
        end
    end

    -- Check auto-queue rotation
    self:CheckAutoQueue()
end

-- Keeps a swap for later; its slot shows the item that will go on.
function addon:QueueSwap(item, slotID, messageKey)
    self.queuedSwaps = self.queuedSwaps or {}
    -- The same item waiting for the other slot moves here: it can only go on once.
    for otherSlot, other in pairs(self.queuedSwaps) do
        if otherSlot ~= slotID and other.id == item.id and other.bag == item.bag and other.bagSlot == item.bagSlot then
            self.queuedSwaps[otherSlot] = nil
        end
    end
    self.queuedSwaps[slotID] = item
    Print(L(messageKey, item.name or L("ITEM_N", item.id)))
    self:UpdateQueueIndicators()
end

-- A swap from the bags: the item taken off (offID) takes the place of the one put on (onID) in every list.
function addon:SwapListPlaces(onID, offID)
    if not (KeepsPlaces() and onID and offID and onID ~= offID and TrinketMenuDB.listPlaces) then return end
    for _, places in pairs(TrinketMenuDB.listPlaces) do
        local on, off
        for position, id in ipairs(places) do
            if id == onID and not on then
                on = position
            elseif id == offID and not off then
                off = position
            end
        end
        if on and off then
            places[on], places[off] = offID, onID
        elseif on then
            places[on] = offID
            places[#places + 1] = onID
        end
    end
end

function addon:SetListOrder(mode)
    mode = (mode == "keep" or mode == "fixed") and "keep" or "name"
    TrinketMenuDB.listOrder = mode ~= "name" and mode or nil
    Print(L(mode == "keep" and "LIST_ORDER_KEEP_SET" or "LIST_ORDER_NAME_SET"))
    self:RefreshItemMenu()
    self:UpdateOptionsText()
end

-- Equips the item now or, when the game does not allow it yet, as soon as it does. True when the swap was sent.
-- In combat the game blocks addons from moving equipment: weapons change through the combat lists instead.
function addon:Equip(item, slotID)
    slotID = EquipSlotFor(item, slotID)
    if PlayerIsDead() then
        self:QueueSwap(item, slotID, "SWAP_WAITING")
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        self:QueueSwap(item, slotID, "SWAP_QUEUED")
        return
    end
    return self:SendSwap(item, slotID)
end

-- An item you pick from a list. While you cast (or choose a spell's target) the swap waits for the cast to end
-- instead of being refused, and a swap the game refuses or that finds the slot still busy is tried again for a few
-- seconds. True when the swap was sent.
function addon:EquipByHand(item, slotID)
    if item.equippedSlot == slotID then return end
    self:ManualSwap(slotID, item)
    local target = EquipSlotFor(item, slotID)
    -- Inside Stratholme or Scholomance, changing the Argent Dawn trinket's slot yourself is your choice: it is not
    -- put back until you come in again.
    local dawnRestore = TrinketMenuDB.dawnRestore
    if self.lastInDawn and target == ((dawnRestore and dawnRestore.slot) or self:DawnSlot()) then self.dawnDone = true end
    local inCombat = InCombatLockdown and InCombatLockdown()
    if not inCombat and not PlayerIsDead() and (PlayerIsCasting() or (SpellIsTargeting and SpellIsTargeting())) then
        self:QueueSwap(item, target, "SWAP_AFTER_CAST")
        return
    end
    self.swapProblem = nil
    item.byHand = true
    local sent = self:Equip(item, target)
    if not sent and self.swapProblem and self.swapProblem ~= "bind" and GetInventoryItemID("player", target) ~= item.id then
        self:QueueSwap(item, target, "SWAP_WAITING")
    end
    return sent
end

-- Asks the game for the swap. Returns true when it was sent.
function addon:SendSwap(item, slotID)
    slotID = EquipSlotFor(item, slotID)
    if not PickupInventoryItem or not CursorHasItem then
        Print(L("ERR_SWAP_API"))
        return
    end

    if item.equippedSlot == slotID then
        return
    end

    if CursorHasItem() then
        Print(L("ERR_CURSOR"))
        return
    end

    -- A swap queued in combat remembers where the item was: it may have moved in the bags since.
    if not item.equippedSlot and item.bag ~= nil and GetBagItemID(item.bag, item.bagSlot) ~= item.id then
        local bag, bagSlot = FindItemInBags(item.id)
        if not bag then return end
        item.bag, item.bagSlot = bag, bagSlot
    end
    -- Not bound to you yet: the game asks before equipping it. Only an item you picked yourself is put on, through the
    -- game's own question (accept or cancel there), and it is never tried again by itself.
    if WouldBind(item) then
        self.swapProblem = "bind"
        if item.byHand and EquipItemByName then
            pcall(EquipItemByName, item.id, slotID)
            Print(L("BIND_CONFIRM", item.name or L("ITEM_N", item.id)), true)
        else
            self.bindNoted = self.bindNoted or {}
            if not self.bindNoted[item.id] then
                self.bindNoted[item.id] = true
                Print(L("BIND_SKIP", item.name or L("ITEM_N", item.id)), true)
            end
        end
        return
    end
    -- Still on its way from the last swap: picking it up now would leave it on the cursor.
    if (IsInventoryItemLocked and IsInventoryItemLocked(slotID))
        or (not item.equippedSlot and item.bag ~= nil and BagItemIsLocked(item.bag, item.bagSlot)) then
        self.swapProblem = "busy"
        return
    end

    local refused = false
    local takenOff = GetInventoryItemID("player", slotID)
    local ok, err = pcall(function()
        if item.equippedSlot then
            PickupInventoryItem(item.equippedSlot)
            PickupInventoryItem(slotID)
            if CursorHasItem() then
                refused = CursorHolds(item.id)
                PickupInventoryItem(item.equippedSlot)
            end
        elseif item.bag ~= nil and item.bagSlot ~= nil then
            PickupBagItem(item.bag, item.bagSlot)
            PickupInventoryItem(slotID)
            if CursorHasItem() then
                refused = CursorHolds(item.id)
                PickupBagItem(item.bag, item.bagSlot)
            end
        else
            error(L("ERR_NO_LOCATION"))
        end
    end)
    -- The game refused the swap: never leave the item on the cursor, and give the rotation a moment before it
    -- tries again.
    if refused or CursorHasItem() then
        if CursorHasItem() and ClearCursor then ClearCursor() end
        self.swapRefusedUntil = GetTime() + SWAP_REFUSED_WAIT
        self.swapProblem = "refused"
        return
    end
    if not ok then
        Print(L("ERR_EQUIP_FAILED", item.name, tostring(err)))
        return
    end
    self.swapsSent = self.swapsSent or {}
    self.swapsSent[slotID] = { id = item.id, icon = item.icon, expires = GetTime() + SWAP_SENT_WAIT }
    if not item.equippedSlot then self:SwapListPlaces(item.id, takenOff) end
    self:Refresh()
    self:UpdateQueueIndicators()
    return true
end

-- Swaps that had to wait for the end of combat, or for you to be alive again. True when any are waiting or were done.
function addon:FlushQueuedSwaps()
    if not (self.queuedSwaps and next(self.queuedSwaps)) then return false end
    if (InCombatLockdown and InCombatLockdown()) or PlayerIsDead() then return true end
    -- Holding an item, choosing a spell's target or casting: they wait for the next check.
    if HandsAreBusy() or PlayerIsCasting() then return true end
    local pending = self.queuedSwaps
    self.queuedSwaps = {}
    self.autoQueued = nil
    for slotID, item in pairs(pending) do
        local busy = SlotIsBusy(slotID)
        -- Leaving the queue this way is not you cancelling it: the mount swap may queue it again in the next fight.
        local mountSaved = TrinketMenuDB.mountRestore and TrinketMenuDB.mountRestore[slotID]
        if mountSaved then mountSaved.queued = nil end
        local rideSaved = TrinketMenuDB.rideRestore and TrinketMenuDB.rideRestore[slotID]
        if rideSaved then rideSaved.queued = nil end
        self.swapProblem = nil
        if self:SendSwap(item, slotID) then
            Print(L("SWAP_EXECUTED", item.name or L("ITEM_N", item.id)))
        elseif self.swapProblem == "bind" then
            -- would bind to you: asked once (or skipped), not kept in the queue
        elseif GetInventoryItemID("player", EquipSlotFor(item, slotID)) ~= item.id
            and (item.equippedSlot or FindItemInBags(item.id)) then
            -- Not done yet and the item is still yours: tried again, but not forever if the game keeps refusing.
            item.swapTries = (item.swapTries or 0) + (busy and 0 or 1)
            if item.swapTries < QUEUED_SWAP_TRIES then self.queuedSwaps[slotID] = item end
        end
    end
    self:UpdateQueueIndicators()
    return true
end

function addon:Refresh()
    if not self.window or not self.window:IsShown() then return end

    for slotID, slot in pairs(self.slotButtons) do
        slot.icon:SetTexture(self:ShownSlotTexture(slotID))
    end
    self:RefreshGearIcons()
    self:UpdateCooldowns()
    self:UpdateQueueIndicators()
end

function addon:RefreshItemMenu()
    self:RefreshPinned()
    local menu = self.itemMenu
    if not menu or not menu:IsShown() then return end
    local slotButton = menu.anchorButton
    if slotButton and slotButton:IsShown() then
        self:ShowItemMenu(slotButton, menu.slotID)
    else
        menu:Hide()
    end
end

function addon:Toggle()
    if not self.window then self:CreateWindow() end
    -- The frame holds secure buttons: the client blocks showing or hiding it in combat.
    if InCombatLockdown and InCombatLockdown() then
        Print(L("ERR_COMBAT_TOGGLE"))
        return
    end
    TrinketMenuDB.hidden = not TrinketMenuDB.hidden
    self:ApplyVisibility()
    if not TrinketMenuDB.hidden and not self.window:IsShown() then
        if not self:OwnsTrinket() then
            Print(L("NO_TRINKETS_NOTE"))
        else
            Print(L(TrinketMenuDB.combatShow == "ooc" and "COMBAT_SHOW_NOTE_OOC" or "COMBAT_SHOW_NOTE"))
        end
    end
end

-- Options window layout: each tab stacks its rows from the top, grouped under gold section headers.
local OPTIONS_WIDTH, OPTIONS_HEIGHT = 500, 596 -- General has five more rows since 1.8.12 (gathering, crafting, battlegrounds, Argent Dawn, enemy trinkets)
local ROW_CHECK, ROW_BUTTONS = 24, 28
local LABEL_X, CONTROL_X = 20, 160

local function NewStack(panel)
    return { panel = panel, y = -4 }
end

local function StackY(stack, height)
    local y = stack.y
    stack.y = stack.y - height
    return y
end

-- A gold title with a thin line under it, like the game's own option panels.
local function StackHeader(stack)
    if stack.y < -4 then stack.y = stack.y - 10 end
    local header = stack.panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    header:SetPoint("TOPLEFT", stack.panel, "TOPLEFT", 20, stack.y)
    local line = stack.panel:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.25)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", stack.panel, "TOPLEFT", 20, stack.y - 17)
    line:SetPoint("TOPRIGHT", stack.panel, "TOPRIGHT", -20, stack.y - 17)
    stack.y = stack.y - 24
    return header
end

local function AddTooltip(widget, titleKey, descKey, extra)
    widget.ftmTip = { titleKey, descKey } -- read by the options search
    widget:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L(titleKey))
        GameTooltip:AddLine(L(descKey), 0.85, 0.85, 0.85, true)
        if extra then
            local text = extra()
            if text and text ~= "" then GameTooltip:AddLine(text, 0.55, 1, 0.55, true) end
        end
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Checkbox on its own row (or, with x, on the row of the previous one).
local function AddCheck(stack, name, onClick, titleKey, descKey, x)
    local y
    if x then y = stack.lastY else y = StackY(stack, ROW_CHECK); stack.lastY = y end
    local check = CreateFrame("CheckButton", name, stack.panel, "UICheckButtonTemplate")
    check:SetPoint("TOPLEFT", stack.panel, "TOPLEFT", x or 16, y)
    check.text = check.Text or _G[name .. "Text"]
    check:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
    if titleKey and descKey then AddTooltip(check, titleKey, descKey) end
    return check
end

-- A label on the left and a row of buttons on the right; returns the label and the buttons by value.
local function AddChoiceRow(stack, values, width, onClick, ownLine)
    local y = StackY(stack, ownLine and 18 or ROW_BUTTONS)
    local label = stack.panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", stack.panel, "TOPLEFT", LABEL_X, y - 5)
    local x = CONTROL_X
    if ownLine then
        y = StackY(stack, ROW_BUTTONS)
        x = LABEL_X - 2
    end
    local buttons, previous = {}, nil
    for _, value in ipairs(values) do
        local button = CreateFrame("Button", nil, stack.panel, "UIPanelButtonTemplate")
        button:SetSize(width, 22)
        button:SetText(tostring(value)) -- rows with words get their translated text in UpdateOptionsText
        if previous then
            button:SetPoint("LEFT", previous, "RIGHT", 4, 0)
        else
            button:SetPoint("TOPLEFT", stack.panel, "TOPLEFT", x, y)
        end
        button:SetScript("OnClick", function() onClick(value) end)
        buttons[value] = button
        previous = button
    end
    return label, buttons
end

-- The chosen button of a row is lit with white text; the others stay gold and clickable (a grey button looked
-- switched off).
local function SetChoice(button, selected)
    button:SetEnabled(true)
    if selected then button:LockHighlight() else button:UnlockHighlight() end
    local text = button.GetFontString and button:GetFontString()
    if text then
        if selected then text:SetTextColor(1, 1, 1) else text:SetTextColor(1, 0.82, 0) end
    end
end

local LANGUAGE_NAMES = { en = "English", es = "Espa\195\177ol" }

-- Forever OmniCC, the author's other addon: opened when it is loaded, otherwise its CurseForge page to copy.
local OMNICC_URL = "https://www.curseforge.com/wow/addons/forever-omnicc"

function addon:OmniCCLoaded()
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    return loaded ~= nil and loaded("ForeverOmniCC") and SlashCmdList ~= nil and SlashCmdList.FOREVEROMNICC ~= nil
end

-- (1.9.3) Forever Cooldown Pulse, the author's newest addon: the same kind of button, green, next to OmniCC's.
-- Both have a row of their own under the tabs (PROMO_ROW pixels), so their words fit.
addon.PROMO_ROW = 26
addon.PULSE_URL = "https://www.curseforge.com/wow/addons/forever-cooldown-pulse"

function addon:PulseLoaded()
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    return loaded ~= nil and loaded("ForeverCooldownPulse") and SlashCmdList ~= nil
        and SlashCmdList.FOREVERCOOLDOWNPULSE ~= nil
end

function addon:TryPulse()
    if self:PulseLoaded() then
        if self.options then self.options:Hide() end
        SlashCmdList.FOREVERCOOLDOWNPULSE("")
        return
    end
    self:TryOmniCC(self.PULSE_URL, "PULSE_COPY")
end

-- url, copyKey: another addon's page (Forever Cooldown Pulse); nil = Forever OmniCC.
function addon:TryOmniCC(url, copyKey)
    if not url and self:OmniCCLoaded() then
        if self.options then self.options:Hide() end
        SlashCmdList.FOREVEROMNICC("")
        return
    end
    url = url or OMNICC_URL
    local box = self.omniccBox
    if not box then
        box = CreateFrame("Frame", "ForeverTrinketMenuOmniCC", UIParent, "BackdropTemplate")
        box:SetSize(420, 112)
        box:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
        box:SetFrameStrata("FULLSCREEN_DIALOG")
        box:SetBackdrop(TOOLTIP_BACKDROP)
        box:SetBackdropColor(0, 0, 0, 0.95)
        box:EnableMouse(true)
        box:SetClampedToScreen(true)
        box.text = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        box.text:SetPoint("TOP", box, "TOP", 0, -14)
        box.text:SetWidth(390)
        box.edit = CreateFrame("EditBox", nil, box, "InputBoxTemplate")
        box.edit:SetSize(360, 22)
        box.edit:SetPoint("TOP", box, "TOP", 0, -46)
        box.edit:SetAutoFocus(true)
        box.edit:SetScript("OnTextChanged", function(edit, byUser)
            if byUser then edit:SetText(box.url or OMNICC_URL); edit:HighlightText() end
        end)
        box.edit:SetScript("OnEscapePressed", function() box:Hide() end)
        box.edit:SetScript("OnEnterPressed", function() box:Hide() end)
        box.close = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
        box.close:SetSize(90, 22)
        box.close:SetPoint("BOTTOM", box, "BOTTOM", 0, 10)
        box.close:SetText(CLOSE or "Close")
        box.close:SetScript("OnClick", function() box:Hide() end)
        box:Hide()
        UISpecialFrames = UISpecialFrames or {}
        table.insert(UISpecialFrames, box:GetName())
        self.omniccBox = box
    end
    box.url = url
    box.text:SetText(L(copyKey or "OMNICC_COPY"))
    box:Show()
    box.edit:SetText(url)
    box.edit:SetFocus()
    box.edit:HighlightText()
end
local QUEUE_ROW_WIDTH = OPTIONS_WIDTH - 76

-- Moves a queued trinket one place up (-1) or down (+1).
function addon:MoveQueueItem(slotID, itemID, delta)
    local list = TrinketMenuDB.autoQueue and TrinketMenuDB.autoQueue[slotID]
    local rank = list and self:GetAutoQueueRank(slotID, itemID)
    if not rank then return end
    local other = rank + delta
    if other < 1 or other > #list then return end
    list[rank], list[other] = list[other], list[rank]
    self:RefreshQueuePanel()
    self:RefreshItemMenu()
    self:CheckAutoQueue(true)
end

local function ArrowButton(parent, direction)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(20, 20)
    local base = "Interface\\ChatFrame\\UI-ChatIcon-Scroll" .. direction
    button:SetNormalTexture(base .. "-Up")
    button:SetPushedTexture(base .. "-Down")
    button:SetDisabledTexture(base .. "-Disabled")
    button:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    return button
end

local function ItemOptionsTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L("ITEM_OPTS_TITLE"))
    GameTooltip:AddLine(L("ITEM_OPTS_DESC"), 0.85, 0.85, 0.85, true)
    local stats = addon:GetItemStats(self.itemID)
    if stats.priority then GameTooltip:AddLine(L("ITEM_OPT_PRIORITY"), 0.55, 1, 0.55, true) end
    if stats.keep then GameTooltip:AddLine(L("ITEM_OPT_KEEP"), 0.55, 1, 0.55, true) end
    if stats.delay then GameTooltip:AddLine(L("ITEM_OPT_DELAY") .. " " .. stats.delay, 0.55, 1, 0.55, true) end
    GameTooltip:Show()
end

function addon:RefreshQueuePanel()
    if not self.options or not self.options.panelQueue or not self.options.panelQueue:IsShown() then return end
    local o = self.options
    local slotID = o.selectedQueueSlot or 13
    if self:IsRingSlot(slotID) and not self:RingRotationOn() then
        slotID = 13
        o.selectedQueueSlot = 13
    end

    self:LayoutQueueSlotButtons()
    for buttonSlot, button in pairs(o.queueSlotButtons) do SetChoice(button, buttonSlot == slotID) end
    o.ringRotation:SetChecked(self:RingRotationOn())
    o.slotQueue.text:SetText(L("OPT_SLOT_QUEUE", SlotLabel(slotID)))
    o.slotQueue:SetChecked(self:IsSlotQueueOn(slotID))

    local items = self:QueueCandidates(slotID)
    -- queued trinkets first, in their order, then the others
    local ranked = {}
    for index, item in ipairs(items) do
        ranked[index] = { item = item, rank = self:GetAutoQueueRank(slotID, item.id) or (1000 + index) }
    end
    table.sort(ranked, function(a, b) return a.rank < b.rank end)
    local queueLength = TrinketMenuDB.autoQueue and TrinketMenuDB.autoQueue[slotID] and #TrinketMenuDB.autoQueue[slotID] or 0

    local content = o.queueContent
    content.rows = content.rows or {}
    local rowHeight = 30
    for index, entry in ipairs(ranked) do
        local item = entry.item
        local row = content.rows[index]
        if not row then
            row = CreateFrame("Frame", nil, content)
            row:SetSize(QUEUE_ROW_WIDTH, rowHeight)

            row.icon = row:CreateTexture(nil, "ARTWORK")
            row.icon:SetSize(22, 22)
            row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)

            row.btn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            row.btn:SetSize(68, 20)
            row.btn:SetPoint("RIGHT", row, "RIGHT", -2, 0)

            -- Hide from / show in the trinket list (same as Shift+click there).
            row.hideBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            row.hideBtn:SetSize(62, 20)
            row.hideBtn:SetPoint("RIGHT", row.btn, "LEFT", -2, 0)
            row.hideBtn:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(self:GetText() or "")
                GameTooltip:AddLine(L("HIDE_BTN_DESC"), 0.85, 0.85, 0.85, true)
                GameTooltip:Show()
            end)
            row.hideBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

            -- This trinket's own settings (priority, keep it on, its own delay).
            row.optBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            row.optBtn:SetSize(30, 20)
            row.optBtn:SetText("...")
            row.optBtn:SetPoint("RIGHT", row.hideBtn, "LEFT", -2, 0)
            row.optBtn:SetScript("OnEnter", ItemOptionsTooltip)
            row.optBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

            row.down = ArrowButton(row, "Down")
            row.down:SetPoint("RIGHT", row.optBtn, "LEFT", -4, 0)
            row.up = ArrowButton(row, "Up")
            row.up:SetPoint("RIGHT", row.down, "LEFT", 0, 0)

            row.badge = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            row.badge:SetPoint("RIGHT", row.up, "LEFT", -4, 0)
            row.badge:SetWidth(26)
            row.badge:SetJustifyH("RIGHT")

            row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
            row.name:SetPoint("RIGHT", row.badge, "LEFT", -4, 0)
            row.name:SetJustifyH("LEFT")
            row.name:SetWordWrap(false)

            content.rows[index] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(index - 1) * rowHeight)
        row.icon:SetTexture(item.icon)

        local hidden = addon:IsTrinketHidden(item.id, slotID)
        local qColor = item.quality and QUALITY_COLOR and QUALITY_COLOR[item.quality] or "|cFFFFFFFF"
        row.name:SetText((hidden and "|cFF808080" or qColor) .. (item.name or "") .. "|r")
        row.icon:SetDesaturated(hidden)
        row.icon:SetAlpha(hidden and 0.5 or 1)
        row.hideBtn:SetText(hidden and L("BTN_UNHIDE") or L("BTN_HIDE"))
        -- (hiding is for the trinket list; rings are not in it)
        row.optBtn:ClearAllPoints()
        if addon:CanHideTrinkets() and not addon:IsRingSlot(slotID) then
            row.hideBtn:Show()
            row.optBtn:SetPoint("RIGHT", row.hideBtn, "LEFT", -2, 0)
        else
            row.hideBtn:Hide()
            row.optBtn:SetPoint("RIGHT", row.btn, "LEFT", -2, 0)
        end
        row.hideBtn:SetScript("OnClick", function()
            addon:ToggleHiddenTrinket(item, slotID)
        end)

        local rank = addon:GetAutoQueueRank(slotID, item.id)
        if rank then
            row.badge:SetText("#" .. rank)
            row.btn:SetText(L("BTN_REMOVE"))
            row.up:Show(); row.down:Show()
            row.up:SetEnabled(rank > 1)
            row.down:SetEnabled(rank < queueLength)
        else
            row.badge:SetText("")
            row.btn:SetText(L("BTN_ADD"))
            row.up:Hide(); row.down:Hide()
        end
        row.up:SetScript("OnClick", function() addon:MoveQueueItem(slotID, item.id, -1) end)
        row.down:SetScript("OnClick", function() addon:MoveQueueItem(slotID, item.id, 1) end)
        row.optBtn.itemID = item.id
        SetChoice(row.optBtn, next(addon:GetItemStats(item.id)) ~= nil)
        row.optBtn:SetScript("OnClick", function() addon:ShowItemOptions(item, row.optBtn) end)

        row.btn:SetScript("OnClick", function()
            addon:ToggleAutoQueueItem(slotID, item)
            addon:RefreshQueuePanel()
        end)

        row:Show()
    end
    for index = #ranked + 1, #content.rows do
        content.rows[index]:Hide()
    end
    content:SetHeight(math.max(1, #ranked * rowHeight))
    if o.itemOptions and o.itemOptions:IsShown() then self:RefreshItemOptions() end
    self:RefreshProfiles()
end

-- Small window next to the options with one trinket's own settings.
local SIDE_WINDOW_WIDTH = 300

local function NewSideWindow(name, height)
    local o = addon.options
    local win = CreateFrame("Frame", name, o, "BackdropTemplate")
    win:SetSize(SIDE_WINDOW_WIDTH, height)
    win:SetPoint("TOPLEFT", o, "TOPRIGHT", 4, -72)
    win:SetFrameStrata("DIALOG")
    win:SetBackdrop(TOOLTIP_BACKDROP)
    win:SetBackdropColor(0, 0, 0, 0.94)
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:Hide()
    win.title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    win.title:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -12)
    win.title:SetWidth(SIDE_WINDOW_WIDTH - 50)
    win.title:SetJustifyH("LEFT")
    win.title:SetWordWrap(false)
    local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", win, "TOPRIGHT", -2, -2)
    return win
end

local function NumberBox(parent, name, onCommit)
    local box = CreateFrame("EditBox", name, parent, "InputBoxTemplate")
    box:SetSize(34, 20)
    box:SetAutoFocus(false)
    box:SetNumeric(true)
    box:SetMaxLetters(3)
    box:SetJustifyH("CENTER")
    local function Commit(self)
        if self.committing then return end
        self.committing = true
        self:ClearFocus()
        onCommit(self:GetText())
        self.committing = nil
    end
    box:SetScript("OnEnterPressed", Commit)
    box:SetScript("OnEditFocusLost", Commit)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return box
end

function addon:ShowItemOptions(item, anchor)
    local o = self.options
    if not o.itemOptions then
        local win = NewSideWindow("ForeverTrinketMenuItemOptions", 132)
        win.priority = CreateFrame("CheckButton", "ForeverTrinketMenuItemPriority", win, "UICheckButtonTemplate")
        win.priority:SetPoint("TOPLEFT", win, "TOPLEFT", 10, -34)
        win.priority.text = win.priority.Text or _G["ForeverTrinketMenuItemPriorityText"]
        win.priority:SetScript("OnClick", function(b) addon:SetItemStat(win.itemID, "priority", b:GetChecked() and true) end)
        AddTooltip(win.priority, "ITEM_OPT_PRIORITY", "ITEM_OPT_PRIORITY_DESC")
        win.keep = CreateFrame("CheckButton", "ForeverTrinketMenuItemKeep", win, "UICheckButtonTemplate")
        win.keep:SetPoint("TOPLEFT", win, "TOPLEFT", 10, -58)
        win.keep.text = win.keep.Text or _G["ForeverTrinketMenuItemKeepText"]
        win.keep:SetScript("OnClick", function(b) addon:SetItemStat(win.itemID, "keep", b:GetChecked() and true) end)
        AddTooltip(win.keep, "ITEM_OPT_KEEP", "ITEM_OPT_KEEP_DESC")
        win.delayLabel = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        win.delayLabel:SetPoint("TOPLEFT", win, "TOPLEFT", 16, -96)
        win.delay = NumberBox(win, "ForeverTrinketMenuItemDelay", function(text)
            local seconds = math.min(MAX_SWAP_DELAY, tonumber(text) or 0)
            addon:SetItemStat(win.itemID, "delay", seconds > 0 and seconds or nil)
            addon:RefreshItemOptions()
        end)
        win.delay:SetPoint("TOPRIGHT", win, "TOPRIGHT", -22, -92)
        AddTooltip(win.delay, "ITEM_OPT_DELAY", "ITEM_OPT_DELAY_DESC")
        o.itemOptions = win
    end
    if o.profiles then o.profiles:Hide() end
    o.itemOptions.itemID = item.id
    o.itemOptions.itemName = item.name
    o.itemOptions:Show()
    self:RefreshItemOptions()
end

function addon:RefreshItemOptions()
    local win = self.options and self.options.itemOptions
    if not win or not win.itemID then return end
    local stats = self:GetItemStats(win.itemID)
    win.title:SetText(win.itemName or GetItemName(win.itemID))
    win.priority.text:SetText(L("ITEM_OPT_PRIORITY"))
    win.priority:SetChecked(stats.priority and true or false)
    win.keep.text:SetText(L("ITEM_OPT_KEEP"))
    win.keep:SetChecked(stats.keep and true or false)
    win.delayLabel:SetText(L("ITEM_OPT_DELAY"))
    if not (win.delay.HasFocus and win.delay:HasFocus()) then win.delay:SetText(tostring(stats.delay or 0)) end
end

-- Saved queues: save the one of the slot you are looking at, load one into it, delete one.
function addon:ToggleProfiles()
    local o = self.options
    if not o.profiles then
        local win = NewSideWindow("ForeverTrinketMenuProfiles", 118 + MAX_PROFILES * 24)
        win.slotText = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        win.slotText:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -32)
        win.name = CreateFrame("EditBox", "ForeverTrinketMenuProfileName", win, "InputBoxTemplate")
        win.name:SetSize(150, 20)
        win.name:SetPoint("TOPLEFT", win, "TOPLEFT", 20, -52)
        win.name:SetAutoFocus(false)
        win.name:SetMaxLetters(20)
        win.save = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
        win.save:SetSize(76, 22)
        win.save:SetPoint("TOPRIGHT", win, "TOPRIGHT", -14, -51)
        local function Save()
            if addon:SaveQueueProfile(win.name:GetText(), o.selectedQueueSlot or 13) then
                win.name:SetText("")
                win.name:ClearFocus()
            end
        end
        win.save:SetScript("OnClick", Save)
        win.name:SetScript("OnEnterPressed", Save)
        win.name:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        AddTooltip(win.save, "BTN_PROFILE_SAVE", "PROFILE_SAVE_DESC")
        win.roleLabel = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        win.roleLabel:SetPoint("TOPLEFT", win, "TOPLEFT", 16, -84)
        win.roleButtons = {}
        local previous
        for _, role in ipairs({ "heal", "tank", "dps" }) do
            local button = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
            button:SetSize(62, 20)
            if previous then
                button:SetPoint("RIGHT", previous, "LEFT", -2, 0)
            else
                button:SetPoint("TOPRIGHT", win, "TOPRIGHT", -14, -80)
            end
            button.role = role
            button:SetScript("OnClick", function() addon:FillQueueForRole(role, o.selectedQueueSlot or 13) end)
            AddTooltip(button, "ROLE_FILL", "ROLE_FILL_DESC")
            win.roleButtons[role] = button
            previous = button
        end
        win.empty = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        win.empty:SetPoint("TOPLEFT", win, "TOPLEFT", 16, -114)
        win.rows = {}
        for index = 1, MAX_PROFILES do
            local row = CreateFrame("Frame", nil, win)
            row:SetSize(SIDE_WINDOW_WIDTH - 28, 22)
            row:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -108 - (index - 1) * 24)
            row.delete = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            row.delete:SetSize(58, 20)
            row.delete:SetPoint("RIGHT", row, "RIGHT", 0, 0)
            row.load = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            row.load:SetSize(58, 20)
            row.load:SetPoint("RIGHT", row.delete, "LEFT", -2, 0)
            row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.name:SetPoint("LEFT", row, "LEFT", 2, 0)
            row.name:SetPoint("RIGHT", row.load, "LEFT", -4, 0)
            row.name:SetJustifyH("LEFT")
            row.name:SetWordWrap(false)
            win.rows[index] = row
        end
        -- Equipment manager sets, under the saved queues (placed by RefreshProfiles).
        win.setHead = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        win.setHead:SetJustifyH("LEFT")
        win.setDesc = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        win.setDesc:SetWidth(SIDE_WINDOW_WIDTH - 30)
        win.setDesc:SetJustifyH("LEFT")
        win.setEmpty = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        win.setRows = {}
        o.profiles = win
        if o.itemOptions then o.itemOptions:Hide() end
        win:Show()
    elseif o.profiles:IsShown() then
        o.profiles:Hide()
    else
        if o.itemOptions then o.itemOptions:Hide() end
        o.profiles:Show()
    end
    self:RefreshProfiles()
end

function addon:RefreshProfiles()
    local win = self.options and self.options.profiles
    if not win or not win:IsShown() then return end
    local slotID = self.options.selectedQueueSlot or 13
    win.title:SetText(L("PROFILES_TITLE"))
    win.slotText:SetText(L("PROFILES_FOR", SlotLabel(slotID)))
    win.save:SetText(L("BTN_PROFILE_SAVE"))
    -- only the saved queues for this kind of slot: ring queues for a ring, trinket queues for a trinket (1.9.3)
    local profiles = {}
    for _, profile in ipairs(TrinketMenuDB.queueProfiles or {}) do
        if (profile.kind == "ring") == self:IsRingSlot(slotID) then profiles[#profiles + 1] = profile end
    end
    win.empty:SetText(#profiles == 0 and L("PROFILE_NONE") or "")
    for index, row in ipairs(win.rows) do
        local profile = profiles[index]
        if profile then
            row.name:SetText(profile.name .. " |cFF999999(" .. #profile.ids .. ")|r")
            row.load:SetText(L("BTN_PROFILE_LOAD"))
            row.delete:SetText(L("BTN_PROFILE_DELETE"))
            row.load:SetScript("OnClick", function() addon:LoadQueueProfile(profile.name, slotID) end)
            row.delete:SetScript("OnClick", function() addon:DeleteQueueProfile(profile.name) end)
            row:Show()
        else
            row:Hide()
        end
    end
    -- Equipment manager sets
    win.roleLabel:SetText(L("ROLE_FILL"))
    win.roleButtons.dps:SetText(L("BTN_ROLE_DPS"))
    win.roleButtons.tank:SetText(L("BTN_ROLE_TANK"))
    win.roleButtons.heal:SetText(L("BTN_ROLE_HEAL"))
    local y = -108 - math.max(#profiles, 1) * 24 - 10
    win.setHead:ClearAllPoints()
    win.setHead:SetPoint("TOPLEFT", win, "TOPLEFT", 14, y)
    win.setHead:SetText(L("HEAD_SET_QUEUES"))
    y = y - 18
    win.setDesc:ClearAllPoints()
    win.setDesc:SetPoint("TOPLEFT", win, "TOPLEFT", 16, y)
    win.setDesc:SetText(L("SET_QUEUES_DESC"))
    local descHeight = tonumber(win.setDesc:GetStringHeight()) or 0
    y = y - math.max(descHeight, 24) - 6
    local sets = self:EquipmentSets()
    local mine = self:SetQueues(false) or {}
    win.setEmpty:ClearAllPoints()
    win.setEmpty:SetPoint("TOPLEFT", win, "TOPLEFT", 16, y - 4)
    win.setEmpty:SetText(#sets == 0 and L("SET_QUEUES_NONE") or "")
    for index = 1, math.max(#sets, #win.setRows) do
        local row = win.setRows[index]
        local set = sets[index]
        if not row and set then
            row = CreateFrame("Frame", nil, win)
            row:SetSize(SIDE_WINDOW_WIDTH - 28, 22)
            row.forget = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            row.forget:SetSize(58, 20)
            row.forget:SetPoint("RIGHT", row, "RIGHT", 0, 0)
            row.link = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            row.link:SetSize(58, 20)
            row.link:SetPoint("RIGHT", row.forget, "LEFT", -2, 0)
            AddTooltip(row.link, "BTN_SET_LINK", "SET_LINK_DESC")
            row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.name:SetPoint("LEFT", row, "LEFT", 2, 0)
            row.name:SetPoint("RIGHT", row.link, "LEFT", -4, 0)
            row.name:SetJustifyH("LEFT")
            row.name:SetWordWrap(false)
            win.setRows[index] = row
        end
        if row and set then
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", win, "TOPLEFT", 14, y - (index - 1) * 24)
            local saved = mine[set.name]
            local mark = ""
            if saved then
                local rings = ""
                if saved[11] or saved[12] then
                    rings = ", " .. L("SET_QUEUES_RINGS_SHORT", #(saved[11] or {}), #(saved[12] or {}))
                end
                mark = " |cFF33FF33(" .. L("SET_QUEUES_LINKED") .. ": " .. #saved[13] .. " / " .. #saved[14] .. rings .. ")|r"
            end
            row.name:SetText(set.name .. mark)
            row.link:SetText(L("BTN_SET_LINK"))
            row.forget:SetText(L("BTN_SET_FORGET"))
            row.link:SetScript("OnClick", function() addon:LinkSetQueues(set.name) end)
            row.forget:SetScript("OnClick", function() addon:ForgetSetQueues(set.name) end)
            if saved then row.forget:Enable() else row.forget:Disable() end
            row:Show()
        elseif row then
            row:Hide()
        end
    end
    win:SetHeight(-(y - math.max(#sets, 1) * 24) + 12)
end

function addon:UpdateOptionsText()
    local o = self.options
    if not o then return end
    o.title:SetText(L("OPTIONS_TITLE"))
    if o.search and o.search.Instructions then o.search.Instructions:SetText(L("SEARCH_OPTIONS")) end
    o.tabGeneral:SetText(L("TAB_GENERAL"))
    o.tabBar:SetText(L("TAB_BAR"))
    o.tabList:SetText(L("TAB_LIST"))
    o.tabQueue:SetText(L("TAB_QUEUE"))
    o.tabAlerts:SetText(L("TAB_ALERTS"))
    o.headBehavior:SetText(L("HEAD_BEHAVIOR"))
    o.headAlert:SetText(L("HEAD_ALERT"))
    o.headSoon:SetText(L("HEAD_SOON"))
    o.headEnemies:SetText(L("HEAD_ENEMIES"))
    o.warnSoon.text:SetText(L("OPT_SOON"))
    o.warnSoon:SetChecked(TrinketMenuDB.warnSoon == true)
    o.soonLabel:SetText(L("OPT_SOON_SECONDS", tonumber(TrinketMenuDB.warnSeconds) or 30))
    o.opacityLabel:SetText(L("OPT_OPACITY_LABEL"))
    for key, row in pairs(o.opacity) do
        row.label:SetText(L(key == "combat" and "OPT_OPACITY_COMBAT" or "OPT_OPACITY_IDLE", self:BarOpacity(key == "combat")))
    end
    o.menuOnShift.text:SetText(L("OPT_MENU_SHIFT"))
    o.menuOnShift:SetChecked(TrinketMenuDB.menuOnShift == true)
    if o.menuOnShift.SetEnabled then o.menuOnShift:SetEnabled(TrinketMenuDB.menuOnHover ~= false) end
    o.headBar:SetText(L("HEAD_BAR"))
    o.headLook:SetText(L("HEAD_LOOK"))
    o.headList:SetText(L("HEAD_LIST"))
    o.headListLayout:SetText(L("HEAD_LIST_LAYOUT"))

    o.lock.text:SetText(L("OPT_LOCK"))
    o.lock:SetChecked(TrinketMenuDB.locked and true or false)
    o.charPositions.text:SetText(L("OPT_CHAR_POSITIONS"))
    o.charPositions:SetChecked(TrinketMenuDB.positionsPerCharacter == true)
    o.barBorderLabel:SetText(L("OPT_BAR_BORDER"))
    local currentBarBorder = BarBorder()
    for mode, button in pairs(o.barBorderButtons) do
        button:SetText(L("MENU_BORDER_" .. mode:upper()))
        SetChoice(button, mode == currentBarBorder)
    end
    o.menuBorderLabel:SetText(L("OPT_MENU_BORDER"))
    local currentBorder = MenuBorder()
    for mode, button in pairs(o.menuBorderButtons) do
        button:SetText(L("MENU_BORDER_" .. mode:upper()))
        SetChoice(button, mode == currentBorder)
    end
    o.horizontal.text:SetText(L("OPT_HORIZONTAL"))
    o.horizontal:SetChecked(TrinketMenuDB.horizontal and true or false)
    o.hover.text:SetText(L("OPT_HOVER"))
    o.hover:SetChecked(TrinketMenuDB.menuOnHover ~= false)
    o.menuFixed.text:SetText(L("OPT_MENU_FIXED"))
    o.menuFixed:SetChecked(TrinketMenuDB.menuFixed == true)
    o.notify.text:SetText(L("OPT_NOTIFY"))
    o.notify:SetChecked(TrinketMenuDB.notifyReady ~= false)

    o.autoqueue.text:SetText(L("OPT_AUTOQUEUE"))
    o.autoqueue:SetChecked(TrinketMenuDB.autoQueueEnabled == true)

    o.slot1.text:SetText(L("OPT_SLOT1"))
    o.slot1:SetChecked(TrinketMenuDB.showSlot13 ~= false)
    o.slot2.text:SetText(L("OPT_SLOT2"))
    o.slot2:SetChecked(TrinketMenuDB.showSlot14 ~= false)
    o.classicClicks.text:SetText(L("OPT_CLASSIC_CLICKS"))
    o.classicClicks:SetChecked(TrinketMenuDB.classicClicks == true)
    o.gearBar.text:SetText(L("OPT_GEAR_BAR"))
    o.gearBar:SetChecked(TrinketMenuDB.gearBar == true)
    o.gearSlots:SetText(L("BTN_GEAR_SLOTS"))
    self:RefreshGearSlotPicker()
    o.hideTooltips.text:SetText(L("OPT_HIDE_TOOLTIPS"))
    o.hideTooltips:SetChecked(TrinketMenuDB.hideTooltips == true)
    o.hideEquipped.text:SetText(L("OPT_HIDE_EQUIPPED"))
    o.hideEquipped:SetChecked(TrinketMenuDB.hideEquipped == true)
    o.listOrderLabel:SetText(L("OPT_LIST_ORDER"))
    for mode, button in pairs(o.listOrderButtons) do
        button:SetText(L(mode == "keep" and "LIST_ORDER_KEEP" or "LIST_ORDER_NAME"))
        SetChoice(button, (mode == "keep") == KeepsPlaces())
    end
    o.omniccSplash:SetText(L("OMNICC_SPLASH"))
    o.pulseSplash:SetText(L("PULSE_SPLASH"))
    -- each as wide as its words (and the icon), measured with a hidden text in the same font
    if not o.splashMeasure then
        o.splashMeasure = o:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        o.splashMeasure:Hide()
    end
    for _, button in ipairs({ o.omniccSplash, o.pulseSplash }) do
        local splashText = button.GetFontString and button:GetFontString()
        if splashText then
            splashText:ClearAllPoints()
            splashText:SetPoint("CENTER", button, "CENTER", 10, 0) -- room for the icon on the left
            splashText:SetTextColor(1, 1, 1)
        end
        o.splashMeasure:SetText(button:GetText() or "")
        local width = tonumber(o.splashMeasure:GetStringWidth())
        if width and width > 0 then button:SetWidth(math.floor(width + 38)) end
    end
    o.hideChat.text:SetText(L("OPT_HIDE_CHAT"))
    o.hideChat:SetChecked(TrinketMenuDB.hideChat == true)
    o.muteSound.text:SetText(L("OPT_MUTE_SOUND"))
    o.muteSound:SetChecked(TrinketMenuDB.soundReady == false)
    o.enemyTrinkets.text:SetText(L("OPT_ENEMIES"))
    o.enemyTrinkets:SetChecked(TrinketMenuDB.enemyTrinkets == true)
    o.enemyTest:SetText(L("OPT_ENEMIES_TEST"))
    o.hideMinimap.text:SetText(L("OPT_HIDE_MINIMAP"))
    o.hideMinimap:SetChecked(TrinketMenuDB.hideMinimapButton == true)
    o.pinnedList.text:SetText(L("OPT_PINNED"))
    o.pinnedList:SetChecked(TrinketMenuDB.pinnedList == true)
    o.pinnedGear.text:SetText(L("OPT_PIN_GEAR"))
    o.pinnedGear:SetChecked(TrinketMenuDB.pinnedGear == true)
    o.mountSwap.text:SetText(L("OPT_MOUNT"))
    o.mountSwap:SetChecked(TrinketMenuDB.mountSwap == true)
    o.mountSwapGeneral.text:SetText(L("OPT_MOUNT"))
    o.mountSwapGeneral:SetChecked(TrinketMenuDB.mountSwap == true)
    o.mountNoPvP.text:SetText(L("OPT_MOUNT_NO_PVP"))
    o.mountNoPvP:SetChecked(TrinketMenuDB.mountNoPvP == true)
    o.mountNoInstance.text:SetText(L("OPT_MOUNT_NO_INSTANCE"))
    o.mountNoInstance:SetChecked(TrinketMenuDB.mountNoInstance == true)
    o.rideSwap.text:SetText(L("OPT_RIDE"))
    o.rideSwap:SetChecked(TrinketMenuDB.rideSwap == true)
    o.mountBiome.text:SetText(L("OPT_MOUNT_BIOME"))
    o.mountBiome:SetChecked(TrinketMenuDB.mountBiome == true)
    o.gatherSwap.text:SetText(L("OPT_GATHER"))
    o.gatherSwap:SetChecked(TrinketMenuDB.gatherSwap == true)
    o.gatherNearby.text:SetText(L("OPT_GATHER_NEAR"))
    o.gatherNearby:SetChecked(TrinketMenuDB.gatherNearby == true)
    o.craftSwap.text:SetText(L("OPT_CRAFT"))
    o.craftSwap:SetChecked(TrinketMenuDB.craftSwap == true)
    o.dawnSwap.text:SetText(L("OPT_DAWN"))
    o.dawnSwap:SetChecked(TrinketMenuDB.dawnSwap == true)
    for slotID, button in pairs(o.dawnSlotButtons) do SetChoice(button, slotID == self:DawnSlot()) end
    o.dawnChoice:SetText(L("DAWN_CHOICE_" .. self:DawnChoice():upper()))
    o.waitEffect.text:SetText(L("OPT_WAIT_EFFECT"))
    o.waitEffect:SetChecked(TrinketMenuDB.waitForEffect ~= false)
    o.swapDelayLabel:SetText(L("OPT_SWAP_DELAY"))
    if not (o.swapDelay.HasFocus and o.swapDelay:HasFocus()) then
        o.swapDelay:SetText(tostring(tonumber(TrinketMenuDB.swapDelay) or 0))
    end
    o.hideCooldownText.text:SetText(L("OPT_HIDE_CD_TEXT"))
    o.hideCooldownText:SetChecked(TrinketMenuDB.hideCooldownText == true)
    o.showKeybinds.text:SetText(L("OPT_SHOW_KEYBINDS"))
    o.showKeybinds:SetChecked(TrinketMenuDB.showKeybinds ~= false)
    o.slotKeybinds.text:SetText(L("OPT_SLOT_KEYS"))
    o.slotKeybinds:SetChecked(TrinketMenuDB.slotKeybinds ~= false)
    o.shiftHide.text:SetText(L("OPT_SHIFT_HIDE"))
    o.shiftHide:SetChecked(TrinketMenuDB.shiftHide == true)
    o.shiftHidden.text:SetText(L("OPT_SHIFT_HIDDEN"))
    o.shiftHidden:SetChecked(TrinketMenuDB.shiftShowsHidden ~= false)
    if o.shiftHidden.SetEnabled then o.shiftHidden:SetEnabled(TrinketMenuDB.shiftHide == true) end
    o.hidePerSlot.text:SetText(L("OPT_HIDE_PER_SLOT"))
    o.hidePerSlot:SetChecked(TrinketMenuDB.hidePerSlot == true)
    if o.hidePerSlot.SetEnabled then o.hidePerSlot:SetEnabled(TrinketMenuDB.shiftHide == true) end
    local mounts = self:GetMountTrinkets()
    if mounts[13] and mounts[14] then
        o.mountText:SetText(L("MOUNT_TRINKETS_SET", GetItemName(mounts[13]), SlotLabel(13),
            GetItemName(mounts[14]), SlotLabel(14)))
    elseif mounts[13] or mounts[14] then
        local mountSlot = mounts[13] and 13 or 14
        o.mountText:SetText(L("MOUNT_TRINKET_SET", GetItemName(mounts[mountSlot]), SlotLabel(mountSlot)))
    else
        o.mountText:SetText(L("MOUNT_TRINKET_NONE"))
    end

    o.combatShowLabel:SetText(L("OPT_COMBAT_SHOW"))
    local currentShow = TrinketMenuDB.combatShow or "always"
    for mode, button in pairs(o.combatShowButtons) do
        button:SetText(L("COMBAT_SHOW_" .. mode:upper()))
        SetChoice(button, mode == currentShow)
    end

    o.skinLabel:SetText(L("OPT_SKIN"))
    local currentSkin = VALID_SKIN[TrinketMenuDB.skin] and TrinketMenuDB.skin or "classic"
    for skin, button in pairs(o.skinButtons) do
        button:SetText(L("SKIN_" .. skin:upper()))
        SetChoice(button, skin == currentSkin)
    end

    o.textFontLabel:SetText(L("OPT_TEXT_FONT"))
    for key, button in pairs(o.textFontButtons) do
        button:SetText(L("FONT_" .. key))
        SetChoice(button, key == (TrinketMenuDB.textFont or "default"))
    end
    o.textSizeLabel:SetText(L("OPT_TEXT_SIZE", TrinketMenuDB.textSize or 100))
    o.textOutlineLabel:SetText(L("OPT_TEXT_OUTLINE"))
    for key, button in pairs(o.textOutlineButtons) do
        button:SetText(L("OUTLINE_" .. key))
        SetChoice(button, key == (TrinketMenuDB.textOutline or "default"))
    end
    o.textColorLabel:SetText(L("OPT_TEXT_COLOR"))
    for key, button in pairs(o.textColorButtons) do
        button:SetText(L("COLOR_" .. key))
        SetChoice(button, key == (TrinketMenuDB.textColor or "default"))
    end

    local currentCols = TrinketMenuDB.columns or 4
    o.colsLabel:SetText(L("OPT_COLUMNS", currentCols))
    for num, btn in pairs(o.colButtons) do
        btn:SetText(tostring(num))
        SetChoice(btn, num == currentCols)
    end

    local currentScale = TrinketMenuDB.scale or 1.0
    o.scaleLabel:SetText(L("OPT_SCALE", currentScale))
    o.listScaleLabel:SetText(L("OPT_LIST_SCALE", self:ListScale()))
    o.listScaleBar:SetText(L("BTN_LIST_SCALE_BAR"))
    SetChoice(o.listScaleBar, TrinketMenuDB.listScale == nil)

    o.tipLabel:SetText(L("OPT_TIP_POS"))
    local currentTip = VALID_TIP[TrinketMenuDB.tooltipPos] and TrinketMenuDB.tooltipPos or "auto"
    for pos, button in pairs(o.tipButtons) do
        button:SetText(L("TIP_" .. pos:upper()))
        SetChoice(button, pos == currentTip)
    end

    o.sideLabel:SetText(L("OPT_MENU_SIDE"))
    local currentSide = VALID_SIDE[TrinketMenuDB.menuSide] and TrinketMenuDB.menuSide or "auto"
    for side, button in pairs(o.sideButtons) do
        button:SetText(L("SIDE_" .. side:upper()))
        SetChoice(button, side == currentSide)
    end

    o.soundLabel:SetText(L("OPT_SOUND", self:GetReadySoundName()))
    o.soundTest:SetText(L("BTN_SOUND_TEST"))

    o.langLabel:SetText(L("OPT_LANGUAGE"))
    o.hint:SetText(L("OPT_HINT"))
    local currentLang = TrinketMenuDB.language or "auto"
    for code, button in pairs(o.langButtons) do
        button:SetText(code == "auto" and L("LANG_AUTO") or LANGUAGE_NAMES[code])
        SetChoice(button, code == currentLang)
    end

    for slotID, button in pairs(o.queueSlotButtons) do button:SetText(SlotLabel(slotID)) end
    o.ringRotation.text:SetText(L("OPT_RING_ROTATION"))
    o.ringRotation:SetChecked(self:RingRotationOn())
    if o.holdHand then
        o.holdHand.text:SetText(L("OPT_HOLD_HAND"))
        o.holdHand:SetChecked(TrinketMenuDB.holdHandPicked == true)
    end
    o.stopOnSwap.text:SetText(L("OPT_STOP_ON_SWAP"))
    o.stopOnSwap:SetChecked(TrinketMenuDB.stopOnSwap == true)
    o.btnProfiles:SetText(L("BTN_PROFILES"))
    self:RefreshItemOptions()
    self:RefreshProfiles()
    o.btnClearQueue:SetText(L("BTN_CLEAR_QUEUE"))
end

function addon:SetLanguage(code)
    code = (code or ""):lower()
    if code == "" then code = "auto" end
    if code ~= "auto" and not TrinketMenuLocales[code] then
        Print(L("HELP"))
        return
    end
    TrinketMenuDB.language = code
    Print(L("LANG_SET", code == "auto" and L("LANG_AUTO") or LANGUAGE_NAMES[code]))
    self:UpdateOptionsText()
    self:RefreshItemMenu()
    self:RefreshQueuePanel()
end

local OPTION_TABS = { "general", "bar", "list", "alerts", "queue" }
-- shares of the room for each tab button ("Auto-queue" needs the most); they add up to at most 5
local TAB_SHARE = { general = 0.95, bar = 0.85, list = 0.85, alerts = 0.95, queue = 1.25 }

-- ============================================================
-- 1.9.2: SEARCH IN THE OPTIONS (five tabs, many options)
-- ============================================================
-- Type a word in the box at the top: the options whose text (or tooltip) has it are listed; picking one opens its tab
-- and outlines it for a moment. It reads the widgets of each tab as they are, in the language in use.
function addon:CleanOptionText(text)
    if type(text) ~= "string" then return "" end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n", " ")
    return text
end

function addon:SearchOptions(query)
    local o = self.options
    query = self:CleanOptionText(query):lower():match("^%s*(.-)%s*$")
    if not o or #query < 2 then return {} end
    local found, seen = {}, {}
    local function Matches(text) return text ~= nil and self:CleanOptionText(text):lower():find(query, 1, true) ~= nil end
    local function Add(tab, target, label, key, score)
        label = self:CleanOptionText(label):gsub("%s*:%s*$", "") -- "Opacity:" listed as "Opacity"
        if label == "" or seen[key] then return end
        seen[key] = true
        found[#found + 1] = { tab = tab, target = target, label = label, score = score }
    end
    local function Walk(tab, order, frame)
        for _, region in ipairs({ frame:GetRegions() }) do
            if region:IsObjectType("FontString") and region:IsShown() and Matches(region:GetText()) then
                Add(tab, region, region:GetText(), region, order * 100 + 2)
            end
        end
        for _, child in ipairs({ frame:GetChildren() }) do
            -- (not the trinket rows of the Auto-queue list)
            if child:IsShown() and not child:IsObjectType("ScrollFrame") then
                local tip = child.ftmTip
                local tipTitle = tip and L(tip[1])
                local tipText = tip and (tipTitle .. " " .. L(tip[2]))
                local isCheck = child:IsObjectType("CheckButton")
                if isCheck or child:IsObjectType("Button") then
                    local own = isCheck and child.text and child.text:GetText() or (not isCheck and child:GetText())
                    if Matches(own) then
                        Add(tab, child, own, child, order * 100)
                    elseif Matches(tipText) then
                        -- buttons of one row share their tooltip: listed once, by its title
                        Add(tab, child, isCheck and own or tipTitle, isCheck and child or ("tip:" .. tipTitle), order * 100 + 50)
                    end
                else
                    Walk(tab, order, child)
                end
            end
        end
    end
    for order, key in ipairs(OPTION_TABS) do
        if o.panels[key] then Walk(key, order, o.panels[key]) end
    end
    table.sort(found, function(a, b)
        if a.score ~= b.score then return a.score < b.score end
        return a.label < b.label
    end)
    return found
end

-- The results under the search box (up to 8 rows).
function addon:ShowSearchResults(text)
    local o = self.options
    if not o then return end
    local results = self:SearchOptions(text)
    o.searchFound = results
    local box = o.searchResults
    if not box then
        box = CreateFrame("Frame", nil, o, "BackdropTemplate")
        box:SetWidth(340)
        box:SetPoint("TOPLEFT", o.search, "BOTTOMLEFT", -6, -2)
        box:SetBackdrop(TOOLTIP_BACKDROP)
        box:SetBackdropColor(0, 0, 0, 0.97)
        box:SetFrameLevel(o:GetFrameLevel() + 40)
        box:EnableMouse(true)
        box.rows = {}
        for index = 1, 8 do
            local row = CreateFrame("Button", nil, box)
            row:SetSize(324, 20)
            row:SetPoint("TOPLEFT", box, "TOPLEFT", 8, -6 - (index - 1) * 20)
            row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.text:SetPoint("LEFT", row, "LEFT", 4, 0)
            row.text:SetPoint("RIGHT", row, "RIGHT", -4, 0)
            row.text:SetJustifyH("LEFT")
            row.text:SetWordWrap(false)
            row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            row:SetScript("OnClick", function() addon:PickSearchResult(index) end)
            box.rows[index] = row
        end
        box.none = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        box.none:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -10)
        o.searchResults = box
    end
    local query = self:CleanOptionText(text):match("^%s*(.-)%s*$")
    if #query < 2 then box:Hide() return end
    for index, row in ipairs(box.rows) do
        local result = results[index]
        if result then
            row.text:SetText(result.label .. "  |cFF909090(" .. L("TAB_" .. result.tab:upper()) .. ")|r")
            row:Show()
        else
            row:Hide()
        end
    end
    box.none:SetText(L("SEARCH_NONE"))
    box.none:SetShown(#results == 0)
    box:SetHeight(12 + math.max(1, math.min(#results, #box.rows)) * 20)
    box:Show()
end

function addon:PickSearchResult(index)
    local o = self.options
    local result = o and o.searchFound and o.searchFound[index]
    if not result then return end
    if o.searchResults then o.searchResults:Hide() end
    self:ShowOptionsTab(result.tab)
    self:FlashOptionTarget(result.target)
end

-- A gold outline around the option found, for a moment.
function addon:FlashOptionTarget(target)
    local o = self.options
    local glow = o.searchGlow
    if not glow then
        glow = CreateFrame("Frame", nil, o, "BackdropTemplate")
        glow:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 })
        glow:SetBackdropBorderColor(1, 0.82, 0, 1)
        glow:SetFrameLevel(o:GetFrameLevel() + 30)
        glow:EnableMouse(false)
        o.searchGlow = glow
    end
    o.searchTarget = target
    glow:ClearAllPoints()
    local right = target.text or target -- a checkbox: up to the end of its text
    glow:SetPoint("TOPLEFT", target, "TOPLEFT", -6, 5)
    glow:SetPoint("BOTTOM", target, "BOTTOM", 0, -5)
    glow:SetPoint("RIGHT", right, "RIGHT", 8, 0)
    glow.left = 2.5
    glow:SetAlpha(1)
    glow:Show()
    glow:SetScript("OnUpdate", function(self, elapsed)
        self.left = self.left - elapsed
        if self.left < 0.8 then self:SetAlpha(math.max(0, self.left / 0.8)) end
        if self.left <= 0 then
            self:SetScript("OnUpdate", nil)
            self:Hide()
        end
    end)
end

function addon:ShowOptionsTab(key)
    local o = self.options
    if not o or not o.panels[key] then return end
    o.currentTab = key
    -- the window takes the height of the tab, its top edge staying where it is (the tabs do not move)
    local height = o.tabHeights and o.tabHeights[key]
    -- (1.9.3) the "Also try" buttons have a row of their own under the tabs: the tab moves down to make room
    -- (not on the Auto-queue tab, where they are left out, nor while they are folded away)
    local promoRow = (key ~= "queue" and not TrinketMenuDB.hideOmniCCButton) and self.PROMO_ROW or 0
    o.panels[key]:SetPoint("TOPLEFT", o, "TOPLEFT", 0, -72 - promoRow)
    if height then height = height + promoRow end
    if height and math.abs((o:GetHeight() or 0) - height) > 0.5 then
        local left, top = o:GetLeft(), o:GetTop()
        o:SetHeight(height)
        if left and top then
            o:ClearAllPoints()
            o:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
        end
    end
    for _, tab in ipairs(OPTION_TABS) do
        if tab == key then o.panels[tab]:Show() else o.panels[tab]:Hide() end
        SetChoice(o.tabs[tab], tab == key)
    end
    if key == "queue" then self:RefreshQueuePanel() end
    self:ApplyOmniCCButton()
end

-- The Forever OmniCC button: folded away with the > button next to it (TrinketMenuDB.hideOmniCCButton, also
-- /trinketmenu omnicc), and left out on the Auto-queue tab, whose slot buttons sit there.
function addon:ApplyOmniCCButton()
    local o = self.options
    if not o then return end
    local onQueue = o.currentTab == "queue"
    if TrinketMenuDB.hideOmniCCButton or onQueue then o.omniccSplash:Hide() else o.omniccSplash:Show() end
    if TrinketMenuDB.hideOmniCCButton or onQueue then o.pulseSplash:Hide() else o.pulseSplash:Show() end
    if onQueue then o.omniccFold:Hide() else o.omniccFold:Show() end
    o.omniccFold:SetText(TrinketMenuDB.hideOmniCCButton and "v" or ">")
    local foldText = o.omniccFold.GetFontString and o.omniccFold:GetFontString()
    if foldText then foldText:SetTextColor(1, 1, 1) end
    if GameTooltip:IsOwned(o.omniccFold) then o.omniccFold:GetScript("OnEnter")(o.omniccFold) end
end

function addon:SetHideOmniCCButton(hidden, quiet)
    TrinketMenuDB.hideOmniCCButton = hidden and true or nil
    if not quiet then Print(L(hidden and "OMNICC_BUTTON_HIDDEN" or "OMNICC_BUTTON_SHOWN"), true) end
    self:ApplyOmniCCButton()
    -- their row comes and goes with them: the tab moves and the window fits again
    if self.options and self.options.currentTab then self:ShowOptionsTab(self.options.currentTab) end
end

function addon:ToggleOptions()
    if not self.options then
        local frame = CreateFrame("Frame", "ForeverTrinketMenuOptions", UIParent, "BackdropTemplate")
        frame:SetSize(OPTIONS_WIDTH, OPTIONS_HEIGHT)
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        frame:SetFrameStrata("DIALOG")
        frame:SetBackdrop(TOOLTIP_BACKDROP)
        frame:SetBackdropColor(0, 0, 0, 0.94)
        frame:SetClampedToScreen(true)
        frame:SetMovable(true)
        frame:EnableMouse(true)
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", frame.StartMoving)
        frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
        frame:Hide()
        UISpecialFrames = UISpecialFrames or {}
        table.insert(UISpecialFrames, frame:GetName())

        frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        frame.title:SetPoint("TOP", frame, "TOP", 0, -12)
        local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)
        frame.closeButton = close -- CludesUI: hidden while the window sits in the Trinket Menu page

        -- Tabs: General, Bar, Trinket list, Alerts, Auto-queue.
        frame.tabs, frame.panels = {}, {}
        local tabUnit = (OPTIONS_WIDTH - 36 - (#OPTION_TABS - 1) * 6) / #OPTION_TABS
        local tabX = 18
        for _, key in ipairs(OPTION_TABS) do
            local tab = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
            tab:SetSize(math.floor(tabUnit * TAB_SHARE[key]), 24)
            tab:SetPoint("TOPLEFT", frame, "TOPLEFT", tabX, -36)
            tabX = tabX + math.floor(tabUnit * TAB_SHARE[key]) + 6
            tab:SetScript("OnClick", function() addon:ShowOptionsTab(key) end)
            frame.tabs[key] = tab
            local panel = CreateFrame("Frame", nil, frame)
            panel:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -72)
            panel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
            panel:Hide()
            frame.panels[key] = panel
        end
        -- "Also try Forever OmniCC": a button for the author's other addon in the top right corner, next to the first
        -- section title. The game's own button, tinted blue (the colour of that addon) with its pocket watch icon.
        -- The game's red button pictures, made grey and then blue (the colour of that addon). Done again when the game
        -- swaps them (pressed, released, mouse over).
        local function TintBlue(button, r, g, b)
            for _, region in ipairs({ button:GetRegions() }) do
                if region.IsObjectType and region:IsObjectType("Texture") and region ~= button.icon then
                    pcall(region.SetDesaturated, region, true)
                    region:SetVertexColor(r, g, b)
                end
            end
        end
        local function KeepBlue(button, r, g, b)
            local function Tint(self) TintBlue(self, r, g, b) end
            for _, event in ipairs({ "OnShow", "OnMouseDown", "OnMouseUp", "OnEnter", "OnLeave" }) do
                button:HookScript(event, Tint)
            end
            Tint(button)
        end
        local splash = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        splash:SetSize(232, 22)
        splash.icon = splash:CreateTexture(nil, "OVERLAY")
        splash.icon:SetSize(16, 16)
        splash.icon:SetPoint("LEFT", splash, "LEFT", 6, 0)
        splash.icon:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_01")
        splash.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        splash:SetScript("OnClick", function() addon:TryOmniCC() end)
        splash:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L("OMNICC_TIP_TITLE"))
            GameTooltip:AddLine(L("OMNICC_TIP_DESC"), 0.85, 0.85, 0.85, true)
            GameTooltip:AddLine(L(addon:OmniCCLoaded() and "OMNICC_TIP_OPEN" or "OMNICC_TIP_GET"), 0.55, 1, 0.55, true)
            GameTooltip:Show()
        end)
        splash:SetScript("OnLeave", function() GameTooltip:Hide() end)
        KeepBlue(splash, 0.45, 0.68, 1)
        -- A small > button on its right folds it away (then it shows v, which brings it back). It stays where it is,
        -- so it is still under the mouse to bring the button back.
        local fold = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        fold:SetSize(24, 22)
        fold:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -20, -71)
        splash:SetPoint("RIGHT", fold, "LEFT", -4, 0)
        fold:SetScript("OnClick", function() addon:SetHideOmniCCButton(not TrinketMenuDB.hideOmniCCButton, true) end)
        fold:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L(TrinketMenuDB.hideOmniCCButton and "OMNICC_FOLD_SHOW" or "OMNICC_FOLD_HIDE"))
            GameTooltip:Show()
        end)
        fold:SetScript("OnLeave", function() GameTooltip:Hide() end)
        KeepBlue(fold, 0.6, 0.8, 1) -- a little lighter
        frame.omniccFold = fold
        frame.omniccSplash = splash
        -- (1.9.3) "Also try Forever Cooldown Pulse": the same, green, on the left of OmniCC's. The > folds both.
        frame.pulseSplash = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        frame.pulseSplash:SetSize(200, 22)
        frame.pulseSplash:SetPoint("RIGHT", splash, "LEFT", -4, 0)
        frame.pulseSplash.icon = frame.pulseSplash:CreateTexture(nil, "OVERLAY")
        frame.pulseSplash.icon:SetSize(16, 16)
        frame.pulseSplash.icon:SetPoint("LEFT", frame.pulseSplash, "LEFT", 6, 0)
        frame.pulseSplash.icon:SetTexture("Interface\\Icons\\Spell_Holy_BorrowedTime")
        frame.pulseSplash.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        frame.pulseSplash:SetScript("OnClick", function() addon:TryPulse() end)
        frame.pulseSplash:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L("PULSE_TIP_TITLE"))
            GameTooltip:AddLine(L("PULSE_TIP_DESC"), 0.85, 0.85, 0.85, true)
            GameTooltip:AddLine(L(addon:PulseLoaded() and "OMNICC_TIP_OPEN" or "OMNICC_TIP_GET"), 0.55, 1, 0.55, true)
            GameTooltip:Show()
        end)
        frame.pulseSplash:SetScript("OnLeave", function() GameTooltip:Hide() end)
        KeepBlue(frame.pulseSplash, 0.45, 1, 0.5)
        -- both a little smaller, so the two fit next to the section title
        for _, button in ipairs({ splash, frame.pulseSplash }) do
            if button.SetNormalFontObject then
                button:SetNormalFontObject("GameFontNormalSmall")
                button:SetHighlightFontObject("GameFontHighlightSmall")
            end
        end
        local tabLine = frame:CreateTexture(nil, "ARTWORK")
        tabLine:SetColorTexture(1, 1, 1, 0.12)
        tabLine:SetHeight(1)
        tabLine:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -66)
        tabLine:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -14, -66)
        frame.tabGeneral, frame.tabQueue = frame.tabs.general, frame.tabs.queue
        frame.tabBar, frame.tabList = frame.tabs.bar, frame.tabs.list
        frame.tabAlerts = frame.tabs.alerts
        local panelGeneral, panelQueue = frame.panels.general, frame.panels.queue
        frame.panelGeneral, frame.panelQueue = panelGeneral, panelQueue
        frame.panelBar, frame.panelList = frame.panels.bar, frame.panels.list
        frame.panelAlerts = frame.panels.alerts
        -- Search box (1.9.2), on the title's row on the left.
        frame.search = CreateFrame("EditBox", "ForeverTrinketMenuOptSearch", frame, "SearchBoxTemplate")
        frame.search:SetSize(150, 20)
        frame.search:SetPoint("TOPLEFT", frame, "TOPLEFT", 24, -8)
        frame.search:SetAutoFocus(false)
        frame.search:HookScript("OnTextChanged", function(self) addon:ShowSearchResults(self:GetText()) end)
        frame.search:HookScript("OnEnterPressed", function(self)
            addon:PickSearchResult(1)
            self:ClearFocus()
        end)

        -- GENERAL: what the addon does, the ready alert and the language.
        local general = NewStack(panelGeneral)
        frame.headBehavior = StackHeader(general)
        frame.lock = AddCheck(general, "ForeverTrinketMenuOptLock", function(on)
            TrinketMenuDB.locked = on
            addon:UpdateLockAppearance()
        end)
        frame.charPositions = AddCheck(general, "ForeverTrinketMenuOptCharPositions",
            function(on) addon:SetPositionsPerCharacter(on) end, "OPT_CHAR_POSITIONS", "OPT_CHAR_POSITIONS_DESC", 250)
        frame.autoqueue = AddCheck(general, "ForeverTrinketMenuOptAutoQueue", function(on)
            TrinketMenuDB.autoQueueEnabled = on
            Print(L("AUTOQUEUE_STATUS", on and L("STATUS_ENABLED") or L("STATUS_DISABLED")))
        end, "OPT_AUTOQUEUE", "OPT_AUTOQUEUE_DESC")
        -- Same setting as the one in the Queue & mount tab (that tab also says which trinkets they are).
        frame.mountSwapGeneral = AddCheck(general, "ForeverTrinketMenuOptMountGeneral", function(on)
            addon:SetMountSwap(on)
        end)
        AddTooltip(frame.mountSwapGeneral, "OPT_MOUNT", "OPT_MOUNT_DESC")
        -- Under it, indented: not in battlegrounds and arenas.
        frame.mountNoPvP = AddCheck(general, "ForeverTrinketMenuOptMountNoPvP", function(on) addon:SetMountNoPvP(on) end,
            "OPT_MOUNT_NO_PVP", "OPT_MOUNT_NO_PVP_DESC")
        frame.mountNoPvP:ClearAllPoints()
        frame.mountNoPvP:SetPoint("TOPLEFT", panelGeneral, "TOPLEFT", 40, general.lastY)
        -- and not in dungeons and raids
        frame.mountNoInstance = AddCheck(general, "ForeverTrinketMenuOptMountNoInstance",
            function(on) addon:SetMountNoInstance(on) end, "OPT_MOUNT_NO_INSTANCE", "OPT_MOUNT_NO_INSTANCE_DESC")
        frame.mountNoInstance:ClearAllPoints()
        frame.mountNoInstance:SetPoint("TOPLEFT", panelGeneral, "TOPLEFT", 40, general.lastY)
        -- and the riding gear (gloves with the riding enchant, Mithril Spurs boots...): Ctrl+click it in a gear list. The tooltip lists it.
        frame.rideSwap = AddCheck(general, "ForeverTrinketMenuOptRide", function(on) addon:SetRideSwap(on) end,
            "OPT_RIDE", "OPT_RIDE_DESC")
        AddTooltip(frame.rideSwap, "OPT_RIDE", "OPT_RIDE_DESC", function() return addon:RideSummary() end)
        frame.rideSwap:ClearAllPoints()
        frame.rideSwap:SetPoint("TOPLEFT", panelGeneral, "TOPLEFT", 40, general.lastY)
        -- (1.9.4) and the biome trinkets (The Desert Rose, in deserts only)
        frame.mountBiome = AddCheck(general, "ForeverTrinketMenuOptMountBiome", function(on) addon:SetMountBiome(on) end,
            "OPT_MOUNT_BIOME", "OPT_MOUNT_BIOME_DESC")
        frame.mountBiome:ClearAllPoints()
        frame.mountBiome:SetPoint("TOPLEFT", panelGeneral, "TOPLEFT", 40, general.lastY)
        frame.mountText = panelGeneral:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        frame.mountText:SetPoint("TOPLEFT", panelGeneral, "TOPLEFT", 46, StackY(general, 28) - 2)
        frame.mountText:SetWidth(OPTIONS_WIDTH - 66)
        frame.mountText:SetJustifyH("LEFT")
        -- Gathering gear over ore, herbs and corpses to skin (off by default). The tooltip lists what was found.
        frame.gatherSwap = AddCheck(general, "ForeverTrinketMenuOptGather", function(on) addon:SetGatherSwap(on) end)
        AddTooltip(frame.gatherSwap, "OPT_GATHER", "OPT_GATHER_DESC", function()
            local lines = addon:GatherSummary()
            return #lines > 0 and table.concat(lines, "\n") or L("GATHER_NONE")
        end)
        -- under it, indented: also when you are next to the node (no mouse needed)
        frame.gatherNearby = AddCheck(general, "ForeverTrinketMenuOptGatherNear", function(on) addon:SetGatherNearby(on) end,
            "OPT_GATHER_NEAR", "OPT_GATHER_NEAR_DESC")
        frame.gatherNearby:ClearAllPoints()
        frame.gatherNearby:SetPoint("TOPLEFT", panelGeneral, "TOPLEFT", 40, general.lastY)
        -- Crafting gear at a forge, anvil or campfire (off by default). The tooltip lists what was found.
        frame.craftSwap = AddCheck(general, "ForeverTrinketMenuOptCraft", function(on) addon:SetCraftSwap(on) end)
        AddTooltip(frame.craftSwap, "OPT_CRAFT", "OPT_CRAFT_DESC", function()
            local lines = addon:CraftSummary()
            return #lines > 0 and table.concat(lines, "\n") or L("CRAFT_NONE")
        end)
        -- Argent Dawn trinket in Stratholme and Scholomance (off by default); the 1 and 2 buttons choose its slot.
        frame.dawnSwap = AddCheck(general, "ForeverTrinketMenuOptDawn", function(on) addon:SetDawnSwap(on) end)
        AddTooltip(frame.dawnSwap, "OPT_DAWN", "OPT_DAWN_DESC", function() return addon:DawnSummary() end)
        frame.dawnSlotButtons = {}
        local previousDawn
        for _, slotID in ipairs({ 14, 13 }) do -- right to left
            local button = CreateFrame("Button", nil, panelGeneral, "UIPanelButtonTemplate")
            button:SetSize(28, 22)
            button:SetText(slotID == 13 and "1" or "2")
            if previousDawn then
                button:SetPoint("RIGHT", previousDawn, "LEFT", -4, 0)
            else
                button:SetPoint("TOPRIGHT", panelGeneral, "TOPRIGHT", -20, general.lastY)
            end
            button:SetScript("OnClick", function() addon:SetDawnSlot(slotID) end)
            AddTooltip(button, "OPT_DAWN_SLOT", "OPT_DAWN_SLOT_DESC")
            frame.dawnSlotButtons[slotID] = button
            previousDawn = button
        end
        frame.dawnChoice = CreateFrame("Button", nil, panelGeneral, "UIPanelButtonTemplate")
        frame.dawnChoice:SetSize(86, 22)
        frame.dawnChoice:SetPoint("RIGHT", previousDawn, "LEFT", -6, 0)
        frame.dawnChoice:SetScript("OnClick", function() addon:NextDawnChoice() end)
        AddTooltip(frame.dawnChoice, "OPT_DAWN_CHOICE", "OPT_DAWN_CHOICE_DESC")
        frame.hideMinimap = AddCheck(general, "ForeverTrinketMenuOptHideMinimap", function(on) addon:SetHideMinimap(on) end,
            "OPT_HIDE_MINIMAP", "OPT_HIDE_MINIMAP_DESC")

        -- ALERTS (1.9.0, moved out of General, which was full): the ready alert, the "ready soon" warning, chat
        -- messages and the enemy trinkets.
        local panelAlerts = frame.panelAlerts
        local alerts = NewStack(panelAlerts)
        frame.headAlert = StackHeader(alerts)
        frame.notify = AddCheck(alerts, "ForeverTrinketMenuOptNotify", function(on) TrinketMenuDB.notifyReady = on end,
            "OPT_NOTIFY", "OPT_NOTIFY_DESC")
        frame.muteSound = AddCheck(alerts, "ForeverTrinketMenuOptMuteSound", function(on) addon:SetReadySound(not on) end,
            "OPT_MUTE_SOUND", "OPT_MUTE_SOUND_DESC")

        -- Ready sound: arrows step through the list (each choice plays once), Test plays it again.
        local soundY = StackY(alerts, ROW_BUTTONS)
        frame.soundLabel = panelAlerts:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        frame.soundLabel:SetPoint("TOPLEFT", panelAlerts, "TOPLEFT", LABEL_X, soundY - 5)
        frame.soundLabel:SetWidth(OPTIONS_WIDTH - LABEL_X - 160)
        frame.soundLabel:SetJustifyH("LEFT")
        frame.soundLabel:SetWordWrap(false)
        local function SoundTooltip(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L("OPT_SOUND", addon:GetReadySoundName()))
            GameTooltip:AddLine(L("OPT_SOUND_DESC"), 0.85, 0.85, 0.85, true)
            GameTooltip:Show()
        end
        frame.soundTest = CreateFrame("Button", nil, panelAlerts, "UIPanelButtonTemplate")
        frame.soundTest:SetSize(64, 22)
        frame.soundTest:SetPoint("TOPRIGHT", panelAlerts, "TOPRIGHT", -20, soundY)
        frame.soundTest:SetScript("OnClick", function() addon:PlayReadySound(true) end)
        frame.soundTest:SetScript("OnEnter", SoundTooltip)
        frame.soundTest:SetScript("OnLeave", function() GameTooltip:Hide() end)
        frame.soundNext = CreateFrame("Button", nil, panelAlerts, "UIPanelButtonTemplate")
        frame.soundNext:SetSize(28, 22)
        frame.soundNext:SetText(">")
        frame.soundNext:SetPoint("RIGHT", frame.soundTest, "LEFT", -4, 0)
        frame.soundPrev = CreateFrame("Button", nil, panelAlerts, "UIPanelButtonTemplate")
        frame.soundPrev:SetSize(28, 22)
        frame.soundPrev:SetText("<")
        frame.soundPrev:SetPoint("RIGHT", frame.soundNext, "LEFT", -4, 0)
        for button, step in pairs({ [frame.soundPrev] = -1, [frame.soundNext] = 1 }) do
            button:SetScript("OnClick", function(self)
                addon:CycleReadySound(step)
                if GameTooltip:IsOwned(self) then SoundTooltip(self) end
            end)
            button:SetScript("OnEnter", SoundTooltip)
            button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        frame.hideChat = AddCheck(alerts, "ForeverTrinketMenuOptHideChat", function(on) addon:SetHideChat(on) end,
            "OPT_HIDE_CHAT", "OPT_HIDE_CHAT_DESC")

        -- Ready soon (off by default): a fainter alert some seconds before; - and + change the seconds (5 at a time).
        frame.headSoon = StackHeader(alerts)
        frame.warnSoon = AddCheck(alerts, "ForeverTrinketMenuOptWarnSoon", function(on) addon:SetWarnSoon(on) end,
            "OPT_SOON", "OPT_SOON_DESC")
        frame.soonRowY = StackY(alerts, ROW_BUTTONS)
        frame.soonLabel = panelAlerts:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        frame.soonLabel:SetPoint("TOPLEFT", panelAlerts, "TOPLEFT", LABEL_X, frame.soonRowY - 5)
        frame.soonMinus = CreateFrame("Button", nil, panelAlerts, "UIPanelButtonTemplate")
        frame.soonMinus:SetSize(36, 22)
        frame.soonMinus:SetText("-")
        frame.soonMinus:SetPoint("TOPLEFT", panelAlerts, "TOPLEFT", CONTROL_X, frame.soonRowY)
        frame.soonPlus = CreateFrame("Button", nil, panelAlerts, "UIPanelButtonTemplate")
        frame.soonPlus:SetSize(36, 22)
        frame.soonPlus:SetText("+")
        frame.soonPlus:SetPoint("LEFT", frame.soonMinus, "RIGHT", 4, 0)
        for button, step in pairs({ [frame.soonMinus] = -5, [frame.soonPlus] = 5 }) do
            button:SetScript("OnClick", function()
                addon:SetWarnSeconds((tonumber(TrinketMenuDB.warnSeconds) or 30) + step)
            end)
            AddTooltip(button, "OPT_SOON", "OPT_SOON_DESC")
        end

        -- Enemy trinkets over their nameplates (off by default); Test shows the trinkets of your target.
        frame.headEnemies = StackHeader(alerts)
        frame.enemyTrinkets = AddCheck(alerts, "ForeverTrinketMenuOptEnemies", function(on) addon:SetEnemyTrinkets(on) end,
            "OPT_ENEMIES", "OPT_ENEMIES_DESC")
        frame.enemyTest = CreateFrame("Button", nil, panelAlerts, "UIPanelButtonTemplate")
        frame.enemyTest:SetSize(64, 22)
        frame.enemyTest:SetPoint("TOPRIGHT", panelAlerts, "TOPRIGHT", -20, alerts.lastY)
        frame.enemyTest:SetScript("OnClick", function() addon:TestEnemyTrinkets() end)
        AddTooltip(frame.enemyTest, "OPT_ENEMIES_TEST", "OPT_ENEMIES_TEST_DESC")

        general.y = general.y - 10
        frame.langLabel, frame.langButtons = AddChoiceRow(general, { "auto", "en", "es" }, 90,
            function(code) addon:SetLanguage(code) end)

        -- BAR: the trinket buttons and how they look.
        local bar = NewStack(frame.panelBar)
        frame.headBar = StackHeader(bar)
        frame.slot1 = AddCheck(bar, "ForeverTrinketMenuOptSlot1", function(on)
            TrinketMenuDB.showSlot13 = on
            addon:ApplyLayout()
            addon:UpdateOptionsText() -- hiding both shows both again
        end)
        frame.slot2 = AddCheck(bar, "ForeverTrinketMenuOptSlot2", function(on)
            TrinketMenuDB.showSlot14 = on
            addon:ApplyLayout()
            addon:UpdateOptionsText() -- hiding both shows both again
        end, nil, nil, 230)
        frame.horizontal = AddCheck(bar, "ForeverTrinketMenuOptHorizontal", function(on)
            TrinketMenuDB.horizontal = on
            addon:ApplyLayout()
            addon:UpdateOptionsText()
        end)
        frame.hideCooldownText = AddCheck(bar, "ForeverTrinketMenuOptHideCooldownText",
            function(on) addon:SetHideCooldownText(on) end, "OPT_HIDE_CD_TEXT", "OPT_HIDE_CD_TEXT_DESC")
        frame.showKeybinds = AddCheck(bar, "ForeverTrinketMenuOptShowKeybinds",
            function(on) addon:SetShowKeybinds(on) end, "OPT_SHOW_KEYBINDS", "OPT_SHOW_KEYBINDS_DESC")
        -- keys for every gear slot, on the same row (1.9.6)
        frame.slotKeybinds = AddCheck(bar, "ForeverTrinketMenuOptSlotKeybinds",
            function(on) addon:SetSlotKeybinds(on) end, "OPT_SLOT_KEYS", "OPT_SLOT_KEYS_DESC", 250)
        frame.gearBar = AddCheck(bar, "ForeverTrinketMenuOptGearBar", function(on) addon:SetGearBar(on) end,
            "OPT_GEAR_BAR", "OPT_GEAR_BAR_DESC")
        -- which slots it shows, on the same row
        frame.gearSlots = CreateFrame("Button", nil, frame.panelBar, "UIPanelButtonTemplate")
        frame.gearSlots:SetSize(96, 22)
        frame.gearSlots:SetPoint("TOPRIGHT", frame.panelBar, "TOPRIGHT", -20, bar.lastY)
        frame.gearSlots:SetScript("OnClick", function() addon:ToggleGearSlotPicker() end)
        AddTooltip(frame.gearSlots, "BTN_GEAR_SLOTS", "BTN_GEAR_SLOTS_DESC")
        frame.combatShowLabel, frame.combatShowButtons = AddChoiceRow(bar, { "always", "combat", "ooc" }, 122,
            function(mode) addon:SetCombatShow(mode) end, true)
        for _, button in pairs(frame.combatShowButtons) do
            AddTooltip(button, "OPT_COMBAT_SHOW", "OPT_COMBAT_SHOW_DESC")
        end

        frame.headLook = StackHeader(bar)
        local scaleY = StackY(bar, ROW_BUTTONS)
        frame.scaleLabel = frame.panelBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        frame.scaleLabel:SetPoint("TOPLEFT", frame.panelBar, "TOPLEFT", LABEL_X, scaleY - 5)
        frame.scaleMinus = CreateFrame("Button", nil, frame.panelBar, "UIPanelButtonTemplate")
        frame.scaleMinus:SetSize(36, 22)
        frame.scaleMinus:SetText("-")
        frame.scaleMinus:SetPoint("TOPLEFT", frame.panelBar, "TOPLEFT", CONTROL_X, scaleY)
        frame.scalePlus = CreateFrame("Button", nil, frame.panelBar, "UIPanelButtonTemplate")
        frame.scalePlus:SetSize(36, 22)
        frame.scalePlus:SetText("+")
        frame.scalePlus:SetPoint("LEFT", frame.scaleMinus, "RIGHT", 4, 0)
        for button, step in pairs({ [frame.scaleMinus] = -0.1, [frame.scalePlus] = 0.1 }) do
            button:SetScript("OnClick", function()
                local s = math.min(1.5, math.max(0.7, (TrinketMenuDB.scale or 1.0) + step))
                TrinketMenuDB.scale = math.floor(s * 10 + 0.5) / 10
                addon:ApplyScale()
                addon:UpdateOptionsText()
            end)
        end
        -- Opacity (1.9.0): "Opacity:", then two indented rows (in combat, out of combat) with - and + (by 10%) in
        -- the same column as the scale's.
        frame.opacityLabel = frame.panelBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        frame.opacityLabel:SetPoint("TOPLEFT", frame.panelBar, "TOPLEFT", LABEL_X, StackY(bar, 20) - 5)
        frame.opacity = {}
        for _, inFight in ipairs({ true, false }) do
            local row = { y = StackY(bar, ROW_BUTTONS) }
            row.label = frame.panelBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.label:SetPoint("TOPLEFT", frame.panelBar, "TOPLEFT", LABEL_X + 12, row.y - 5)
            row.minus = CreateFrame("Button", nil, frame.panelBar, "UIPanelButtonTemplate")
            row.minus:SetSize(36, 22)
            row.minus:SetText("-")
            row.minus:SetPoint("TOPLEFT", frame.panelBar, "TOPLEFT", CONTROL_X, row.y)
            row.plus = CreateFrame("Button", nil, frame.panelBar, "UIPanelButtonTemplate")
            row.plus:SetSize(36, 22)
            row.plus:SetText("+")
            row.plus:SetPoint("LEFT", row.minus, "RIGHT", 4, 0)
            for button, step in pairs({ [row.minus] = -10, [row.plus] = 10 }) do
                button:SetScript("OnClick", function() addon:SetBarOpacity(inFight, addon:BarOpacity(inFight) + step) end)
                AddTooltip(button, "OPT_OPACITY_TIP", "OPT_OPACITY_DESC")
            end
            frame.opacity[inFight and "combat" or "idle"] = row
        end
        frame.skinLabel, frame.skinButtons = AddChoiceRow(bar, SKINS, 74, function(skin) addon:SetSkin(skin) end)
        frame.barBorderLabel, frame.barBorderButtons = AddChoiceRow(bar, MENU_BORDERS, 86,
            function(mode) addon:SetBarBorder(mode) end)
        for _, button in pairs(frame.barBorderButtons) do AddTooltip(button, "OPT_BAR_BORDER_TIP", "OPT_BAR_BORDER_DESC") end
        -- the texts on the buttons: font, size and outline
        frame.textFontLabel, frame.textFontButtons = AddChoiceRow(bar, addon.TEXT_FONT_ORDER, 74,
            function(key) addon:SetTextFont(key) end)
        for _, button in pairs(frame.textFontButtons) do AddTooltip(button, "OPT_TEXT_FONT_TIP", "OPT_TEXT_DESC") end
        local textSizeY = StackY(bar, ROW_BUTTONS)
        frame.textSizeLabel = frame.panelBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        frame.textSizeLabel:SetPoint("TOPLEFT", frame.panelBar, "TOPLEFT", LABEL_X, textSizeY - 5)
        frame.textSizeMinus = CreateFrame("Button", nil, frame.panelBar, "UIPanelButtonTemplate")
        frame.textSizeMinus:SetSize(36, 22)
        frame.textSizeMinus:SetText("-")
        frame.textSizeMinus:SetPoint("TOPLEFT", frame.panelBar, "TOPLEFT", CONTROL_X, textSizeY)
        frame.textSizePlus = CreateFrame("Button", nil, frame.panelBar, "UIPanelButtonTemplate")
        frame.textSizePlus:SetSize(36, 22)
        frame.textSizePlus:SetText("+")
        frame.textSizePlus:SetPoint("LEFT", frame.textSizeMinus, "RIGHT", 4, 0)
        for button, step in pairs({ [frame.textSizeMinus] = -10, [frame.textSizePlus] = 10 }) do
            button:SetScript("OnClick", function() addon:SetTextSize((TrinketMenuDB.textSize or 100) + step) end)
            AddTooltip(button, "OPT_TEXT_SIZE_TIP", "OPT_TEXT_DESC")
        end
        frame.textOutlineLabel, frame.textOutlineButtons = AddChoiceRow(bar, addon.TEXT_OUTLINE_ORDER, 74,
            function(key) addon:SetTextOutline(key) end)
        for _, button in pairs(frame.textOutlineButtons) do AddTooltip(button, "OPT_TEXT_OUTLINE_TIP", "OPT_TEXT_DESC") end
        -- (1.9.5) and their colour
        frame.textColorLabel, frame.textColorButtons = AddChoiceRow(bar, addon.TEXT_COLOR_ORDER, 74,
            function(key) addon:SetTextColor(key) end, true)
        for _, button in pairs(frame.textColorButtons) do AddTooltip(button, "OPT_TEXT_COLOR_TIP", "OPT_TEXT_COLOR_DESC") end

        frame.hint = frame.panelBar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        frame.hint:SetPoint("TOPLEFT", frame.panelBar, "TOPLEFT", LABEL_X, StackY(bar, 30) - 8)
        frame.hint:SetWidth(OPTIONS_WIDTH - 2 * LABEL_X)
        frame.hint:SetJustifyH("LEFT")

        -- LIST: the trinket list that opens from the bar (and the one that stays open).
        local list = NewStack(frame.panelList)
        frame.headList = StackHeader(list)
        frame.hover = AddCheck(list, "ForeverTrinketMenuOptHover", function(on)
            TrinketMenuDB.menuOnHover = on
            addon:UpdateOptionsText() -- "only with Shift" depends on it
        end)
        -- under it, indented: only while Shift is held (1.9.0, like the original's "Menu On Shift")
        frame.menuOnShift = AddCheck(list, "ForeverTrinketMenuOptMenuShift", function(on) addon:SetMenuOnShift(on) end,
            "OPT_MENU_SHIFT", "OPT_MENU_SHIFT_DESC")
        frame.menuOnShift:ClearAllPoints()
        frame.menuOnShift:SetPoint("TOPLEFT", frame.panelList, "TOPLEFT", 40, list.lastY)
        frame.menuFixed = AddCheck(list, "ForeverTrinketMenuOptMenuFixed", function(on) addon:SetMenuFixed(on) end,
            "OPT_MENU_FIXED", "OPT_MENU_FIXED_DESC")
        frame.classicClicks = AddCheck(list, "ForeverTrinketMenuOptClassicClicks",
            function(on) addon:SetClassicClicks(on) end, "OPT_CLASSIC_CLICKS", "OPT_CLASSIC_CLICKS_DESC")
        frame.pinnedList = AddCheck(list, "ForeverTrinketMenuOptPinned", function(on) addon:SetPinnedList(on) end,
            "OPT_PINNED", "OPT_PINNED_DESC")
        frame.pinnedGear = AddCheck(list, "ForeverTrinketMenuOptPinnedGear", function(on) addon:SetPinnedGear(on) end,
            "OPT_PIN_GEAR", "OPT_PIN_GEAR_DESC")
        frame.hideEquipped = AddCheck(list, "ForeverTrinketMenuOptHideEquipped",
            function(on) addon:SetHideEquipped(on) end, "OPT_HIDE_EQUIPPED", "OPT_HIDE_EQUIPPED_DESC")
        frame.shiftHide = AddCheck(list, "ForeverTrinketMenuOptShiftHide", function(on) addon:SetShiftHide(on) end,
            "OPT_SHIFT_HIDE", "OPT_SHIFT_HIDE_DESC")
        frame.shiftHidden = AddCheck(list, "ForeverTrinketMenuOptShiftHidden",
            function(on) addon:SetShiftShowsHidden(on) end, "OPT_SHIFT_HIDDEN", "OPT_SHIFT_HIDDEN_DESC")
        frame.hidePerSlot = AddCheck(list, "ForeverTrinketMenuOptHidePerSlot",
            function(on) addon:SetHidePerSlot(on) end, "OPT_HIDE_PER_SLOT", "OPT_HIDE_PER_SLOT_DESC")
        frame.hideTooltips = AddCheck(list, "ForeverTrinketMenuOptHideTooltips",
            function(on) addon:SetHideTooltips(on) end, "OPT_HIDE_TOOLTIPS", "OPT_HIDE_TOOLTIPS_DESC")
        list.y = list.y - 4
        frame.listOrderLabel, frame.listOrderButtons = AddChoiceRow(list, { "name", "keep" }, 130,
            function(mode) addon:SetListOrder(mode) end)
        for _, button in pairs(frame.listOrderButtons) do AddTooltip(button, "OPT_LIST_ORDER", "OPT_LIST_ORDER_DESC") end

        frame.headListLayout = StackHeader(list)
        -- List size, separate from the bar's scale ("Like the bar" follows the bar again).
        local listScaleY = StackY(list, ROW_BUTTONS)
        frame.listScaleLabel = frame.panelList:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        frame.listScaleLabel:SetPoint("TOPLEFT", frame.panelList, "TOPLEFT", LABEL_X, listScaleY - 5)
        frame.listScaleMinus = CreateFrame("Button", nil, frame.panelList, "UIPanelButtonTemplate")
        frame.listScaleMinus:SetSize(36, 22)
        frame.listScaleMinus:SetText("-")
        frame.listScaleMinus:SetPoint("TOPLEFT", frame.panelList, "TOPLEFT", CONTROL_X, listScaleY)
        frame.listScalePlus = CreateFrame("Button", nil, frame.panelList, "UIPanelButtonTemplate")
        frame.listScalePlus:SetSize(36, 22)
        frame.listScalePlus:SetText("+")
        frame.listScalePlus:SetPoint("LEFT", frame.listScaleMinus, "RIGHT", 4, 0)
        frame.listScaleBar = CreateFrame("Button", nil, frame.panelList, "UIPanelButtonTemplate")
        frame.listScaleBar:SetSize(120, 22)
        frame.listScaleBar:SetPoint("LEFT", frame.listScalePlus, "RIGHT", 4, 0)
        frame.listScaleBar:SetScript("OnClick", function() addon:SetListScale(nil) end)
        for button, step in pairs({ [frame.listScaleMinus] = -0.1, [frame.listScalePlus] = 0.1 }) do
            button:SetScript("OnClick", function() addon:SetListScale(addon:ListScale() + step) end)
        end
        for _, button in ipairs({ frame.listScaleMinus, frame.listScalePlus, frame.listScaleBar }) do
            AddTooltip(button, "OPT_LIST_SCALE_TIP", "OPT_LIST_SCALE_DESC")
        end
        frame.menuBorderLabel, frame.menuBorderButtons = AddChoiceRow(list, MENU_BORDERS, 80,
            function(mode) addon:SetMenuBorder(mode) end)
        for _, button in pairs(frame.menuBorderButtons) do AddTooltip(button, "OPT_MENU_BORDER_TIP", "OPT_MENU_BORDER_DESC") end
        frame.colsLabel, frame.colButtons = AddChoiceRow(list, { 2, 3, 4, 6 }, 36, function(num)
            TrinketMenuDB.columns = num
            addon:UpdateOptionsText()
            addon:RefreshItemMenu()
        end)
        frame.tipLabel, frame.tipButtons = AddChoiceRow(list, TIP_POSITIONS, 70,
            function(pos) addon:SetTooltipPosition(pos) end)
        for _, button in pairs(frame.tipButtons) do AddTooltip(button, "OPT_TIP_POS", "OPT_TIP_POS_DESC") end
        frame.sideLabel, frame.sideButtons = AddChoiceRow(list, MENU_SIDES, 80,
            function(side) addon:SetMenuSide(side) end, true)

        -- Each tab is as tall as what it holds (since 1.9.0 General is much shorter than Bar and List, and one height
        -- for all left a big empty space under it). The Auto-queue tab keeps the full height for its list.
        frame.tabHeights = { queue = OPTIONS_HEIGHT }
        for key, stack in pairs({ general = general, bar = bar, list = list, alerts = alerts }) do
            -- (1.9.5) up to 60 more than the Auto-queue tab: the Bar tab's colour row took it past 596 (the window
            -- is clamped to the screen)
            frame.tabHeights[key] = math.min(OPTIONS_HEIGHT + 60, 72 - stack.y + 16)
        end

        -- QUEUE PANEL CONTENT
        frame.selectedQueueSlot = 13

        -- One button per slot with a rotation: the two trinkets and (1.9.2) the two rings.
        frame.queueSlotButtons = {}
        local previousSlotButton
        for _, slotID in ipairs(addon.ROTATION_SLOTS) do
            local button = CreateFrame("Button", nil, panelQueue, "UIPanelButtonTemplate")
            button:SetSize(math.floor((OPTIONS_WIDTH - 36 - 3 * 6) / 4), 24)
            if previousSlotButton then
                button:SetPoint("LEFT", previousSlotButton, "RIGHT", 6, 0)
            else
                button:SetPoint("TOPLEFT", panelQueue, "TOPLEFT", 18, -4)
            end
            button:SetScript("OnClick", function()
                frame.selectedQueueSlot = slotID
                addon:RefreshQueuePanel()
            end)
            frame.queueSlotButtons[slotID] = button
            previousSlotButton = button
        end
        frame.btnSlot1, frame.btnSlot2 = frame.queueSlotButtons[13], frame.queueSlotButtons[14]

        -- The rotation of the slot shown can be switched off on its own.
        frame.slotQueue = CreateFrame("CheckButton", "ForeverTrinketMenuOptSlotQueue", panelQueue, "UICheckButtonTemplate")
        frame.slotQueue:SetPoint("TOPLEFT", panelQueue, "TOPLEFT", 16, -32)
        frame.slotQueue.text = frame.slotQueue.Text or _G["ForeverTrinketMenuOptSlotQueueText"]
        frame.slotQueue:SetScript("OnClick", function(self)
            addon:SetSlotQueue(frame.selectedQueueSlot or 13, self:GetChecked() and true or false)
        end)
        AddTooltip(frame.slotQueue, "OPT_AUTOQUEUE", "QUEUE_PANEL_DESC")
        -- Rings too (1.9.2, off by default): shows the Ring 1 and Ring 2 buttons and lets their rotation run.
        frame.ringRotation = CreateFrame("CheckButton", "ForeverTrinketMenuOptRingRotation", panelQueue, "UICheckButtonTemplate")
        frame.ringRotation:SetPoint("TOPLEFT", panelQueue, "TOPLEFT", 270, -32)
        frame.ringRotation.text = frame.ringRotation.Text or _G["ForeverTrinketMenuOptRingRotationText"]
        frame.ringRotation:SetScript("OnClick", function(self) addon:SetRingRotation(self:GetChecked() and true or false) end)
        AddTooltip(frame.ringRotation, "OPT_RING_ROTATION", "OPT_RING_ROTATION_DESC")

        -- ScrollFrame for trinket list
        local scroll = CreateFrame("ScrollFrame", "ForeverTrinketMenuQueueScroll", panelQueue, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", panelQueue, "TOPLEFT", 14, -62)
        scroll:SetPoint("BOTTOMRIGHT", panelQueue, "BOTTOMRIGHT", -36, 124)

        local queueContent = CreateFrame("Frame", nil, scroll)
        queueContent:SetSize(QUEUE_ROW_WIDTH, 1)
        scroll:SetScrollChild(queueContent)
        frame.queueContent = queueContent

        -- Rotation: leave a used trinket on while its effect lasts, plus an optional delay in seconds.
        frame.waitEffect = CreateFrame("CheckButton", "ForeverTrinketMenuOptWaitEffect", panelQueue, "UICheckButtonTemplate")
        frame.waitEffect:SetPoint("BOTTOMLEFT", panelQueue, "BOTTOMLEFT", 16, 68)
        frame.waitEffect.text = frame.waitEffect.Text or _G["ForeverTrinketMenuOptWaitEffectText"]
        frame.waitEffect:SetScript("OnClick", function(self)
            addon:SetWaitForEffect(self:GetChecked())
        end)
        AddTooltip(frame.waitEffect, "OPT_WAIT_EFFECT", "OPT_WAIT_EFFECT_DESC")

        frame.swapDelay = CreateFrame("EditBox", "ForeverTrinketMenuOptSwapDelay", panelQueue, "InputBoxTemplate")
        frame.swapDelay:SetSize(34, 20)
        frame.swapDelay:SetPoint("BOTTOMRIGHT", panelQueue, "BOTTOMRIGHT", -22, 71)
        frame.swapDelay:SetAutoFocus(false)
        frame.swapDelay:SetNumeric(true)
        frame.swapDelay:SetMaxLetters(3)
        frame.swapDelay:SetJustifyH("CENTER")
        local function CommitDelay(self)
            self:ClearFocus()
            local text = self:GetText()
            if text == "" then text = "0" end
            if tonumber(text) ~= (tonumber(TrinketMenuDB.swapDelay) or 0) then
                addon:SetSwapDelay(text)
            else
                addon:UpdateOptionsText()
            end
        end
        frame.swapDelay:SetScript("OnEnterPressed", CommitDelay)
        frame.swapDelay:SetScript("OnEditFocusLost", function(self)
            if self.committing then return end
            self.committing = true
            CommitDelay(self)
            self.committing = nil
        end)
        frame.swapDelay:SetScript("OnEscapePressed", function(self)
            self:ClearFocus()
            addon:UpdateOptionsText()
        end)
        frame.swapDelay:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L("OPT_SWAP_DELAY"))
            GameTooltip:AddLine(L("OPT_SWAP_DELAY_DESC", MAX_SWAP_DELAY), 0.85, 0.85, 0.85, true)
            GameTooltip:Show()
        end)
        frame.swapDelay:SetScript("OnLeave", function() GameTooltip:Hide() end)
        frame.swapDelayLabel = panelQueue:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        frame.swapDelayLabel:SetPoint("RIGHT", frame.swapDelay, "LEFT", -8, 0)
        frame.swapDelayLabel:SetJustifyH("RIGHT")

        -- Trinkets you put on yourself stay until used; the ones the rotation put on give way to higher ones.
        frame.holdHand = CreateFrame("CheckButton", "ForeverTrinketMenuOptHoldHand", panelQueue, "UICheckButtonTemplate")
        frame.holdHand:SetPoint("BOTTOMLEFT", panelQueue, "BOTTOMLEFT", 16, 94)
        frame.holdHand.text = frame.holdHand.Text or _G["ForeverTrinketMenuOptHoldHandText"]
        frame.holdHand:SetScript("OnClick", function(self) addon:SetHoldHandPicked(self:GetChecked()) end)
        AddTooltip(frame.holdHand, "OPT_HOLD_HAND", "OPT_HOLD_HAND_DESC")

        -- A swap you make yourself switches that slot's rotation off.
        frame.stopOnSwap = CreateFrame("CheckButton", "ForeverTrinketMenuOptStopOnSwap", panelQueue, "UICheckButtonTemplate")
        frame.stopOnSwap:SetPoint("BOTTOMLEFT", panelQueue, "BOTTOMLEFT", 16, 42)
        frame.stopOnSwap.text = frame.stopOnSwap.Text or _G["ForeverTrinketMenuOptStopOnSwapText"]
        frame.stopOnSwap:SetScript("OnClick", function(self) addon:SetStopOnSwap(self:GetChecked()) end)
        AddTooltip(frame.stopOnSwap, "OPT_STOP_ON_SWAP", "OPT_STOP_ON_SWAP_DESC")

        -- The mount checkbox and text live in the General tab now; the old names point there.
        frame.mountSwap = frame.mountSwapGeneral

        -- Clear queue and saved queues
        local half = (OPTIONS_WIDTH - 38 - 6) / 2
        frame.btnClearQueue = CreateFrame("Button", nil, panelQueue, "UIPanelButtonTemplate")
        frame.btnClearQueue:SetSize(half, 22)
        frame.btnClearQueue:SetPoint("BOTTOMLEFT", panelQueue, "BOTTOMLEFT", 18, 10)
        frame.btnClearQueue:SetScript("OnClick", function()
            local sID = frame.selectedQueueSlot or 13
            TrinketMenuDB.autoQueue = TrinketMenuDB.autoQueue or {}
            TrinketMenuDB.autoQueue[sID] = {}
            Print(L("QUEUE_CLEARED", L(sID == 14 and "TRINKET2" or "TRINKET1")))
            addon:RefreshQueuePanel()
            addon:RefreshItemMenu()
        end)
        frame.btnProfiles = CreateFrame("Button", nil, panelQueue, "UIPanelButtonTemplate")
        frame.btnProfiles:SetSize(half, 22)
        frame.btnProfiles:SetPoint("LEFT", frame.btnClearQueue, "RIGHT", 6, 0)
        frame.btnProfiles:SetScript("OnClick", function() addon:ToggleProfiles() end)
        AddTooltip(frame.btnProfiles, "BTN_PROFILES", "PROFILES_DESC")
        panelQueue:SetScript("OnHide", function()
            if frame.itemOptions then frame.itemOptions:Hide() end
            if frame.profiles then frame.profiles:Hide() end
        end)

        frame:SetScript("OnShow", function()
            addon:UpdateOptionsText()
            addon:ShowOptionsTab(frame.currentTab or "general")
            addon:ApplyVisibility() -- the bars are shown while the options are open
        end)
        frame:SetScript("OnHide", function()
            addon:ApplyVisibility()
        end)
        self.options = frame
    end
    if self.options:IsShown() then
        self.options:Hide()
    else
        self.options:Show()
    end
end

(function() -- enemy trinkets: own function (the file's main chunk is at Lua's 200 locals limit)
-- ============================================================
-- ENEMY TRINKETS (optional, off by default)
-- ============================================================
-- When an enemy player uses a trinket (PvP insignia, Transformative Cocoon...), its icon shows next to their nameplate
-- (or your target's frame): while its effect lasts (the cocoon, an immunity) with a bright border and the seconds
-- left, then with the time until they can use it again. Forever gives addons no combat log, so this only sees what
-- the game tells about casts (UNIT_SPELLCAST_SUCCEEDED of nameplates, target and focus); a cast the game hides
-- (secret) cannot be seen, and /trinketmenu enemies status says how many were.
-- Enemy trinkets: [itemID] = { cooldown s (0 = read in game), effect s, kind } (kind: free = breaks crowd
-- control, immune, shield). Generated by ftm_enemy_gen.py from wow-classic-items (Wowhead Classic data, MIT)
-- and Forever's own trinkets.
local ENEMY_TRINKETS = {
    [744] = { 1800, 5, nil },
    [833] = { 1800, 0, nil },
    [1404] = { 900, 3, nil },
    [1713] = { 300, 0, nil },
    [1973] = { 1800, 0, nil },
    [2802] = { 600, 15, nil },
    [2820] = { 1800, 10, nil },
    [4381] = { 300, 0, nil },
    [4396] = { 300, 60, nil },
    [4397] = { 3600, 10, nil },
    [5079] = { 300, 15, nil },
    [7506] = { 180, 0, nil },
    [7734] = { 180, 0, nil },
    [8703] = { 0, 0, nil },
    [10418] = { 1200, 30, "immune" },
    [10455] = { 900, 45, nil },
    [10576] = { 300, 60, nil },
    [10577] = { 600, 3, nil },
    [10587] = { 1800, 0, nil },
    [10645] = { 300, 0, nil },
    [10716] = { 300, 0, nil },
    [10720] = { 600, 20, nil },
    [10725] = { 1200, 90, nil },
    [10727] = { 300, 10, nil },
    [11819] = { 900, 10, nil },
    [11832] = { 900, 10, nil },
    [11905] = { 180, 0, nil },
    [13164] = { 1800, 300, nil },
    [13171] = { 300, 0, nil },
    [13213] = { 120, 20, nil },
    [13379] = { 60, 0, nil },
    [13382] = { 300, 0, nil },
    [13515] = { 300, 0, nil },
    [14022] = { 600, 0, nil },
    [14023] = { 600, 0, nil },
    [15867] = { 1800, 30, nil },
    [15873] = { 1800, 600, nil },
    [16022] = { 300, 60, nil },
    [17690] = { 120, 0, nil },
    [17691] = { 120, 0, nil },
    [17744] = { 300, 0, nil },
    [17759] = { 300, 0, "shield" },
    [17900] = { 120, 0, nil },
    [17901] = { 120, 0, nil },
    [17902] = { 120, 0, nil },
    [17903] = { 120, 0, nil },
    [17904] = { 0, 0, nil },
    [17905] = { 120, 0, nil },
    [17906] = { 120, 0, nil },
    [17907] = { 120, 0, nil },
    [17908] = { 120, 0, nil },
    [17909] = { 0, 0, nil },
    [18438] = { 180, 0, nil },
    [18634] = { 300, 5, nil },
    [18637] = { 300, 0, nil },
    [18638] = { 300, 5, nil },
    [18639] = { 300, 5, nil },
    [18820] = { 0, 15, nil },
    [18834] = { 300, 0, "free" },
    [18845] = { 300, 0, "free" },
    [18846] = { 300, 0, "free" },
    [18849] = { 300, 0, "free" },
    [18850] = { 300, 0, "free" },
    [18851] = { 300, 0, "free" },
    [18852] = { 300, 0, "free" },
    [18853] = { 300, 0, "free" },
    [18854] = { 300, 0, "free" },
    [18856] = { 300, 0, "free" },
    [18857] = { 300, 0, "free" },
    [18858] = { 300, 0, "free" },
    [18859] = { 300, 0, "free" },
    [18862] = { 300, 0, "free" },
    [18863] = { 300, 0, "free" },
    [18864] = { 300, 0, "free" },
    [19024] = { 900, 0, "shield" },
    [19141] = { 180, 0, nil },
    [19336] = { 120, 0, nil },
    [19337] = { 300, 30, nil },
    [19339] = { 300, 20, nil },
    [19340] = { 300, 20, nil },
    [19341] = { 300, 20, nil },
    [19342] = { 300, 20, nil },
    [19343] = { 300, 20, nil },
    [19344] = { 300, 20, nil },
    [19345] = { 300, 20, nil },
    [19930] = { 180, 30, nil },
    [19947] = { 0, 15, nil },
    [19948] = { 120, 20, nil },
    [19949] = { 120, 20, nil },
    [19950] = { 120, 20, nil },
    [19951] = { 180, 0, nil },
    [19952] = { 180, 15, nil },
    [19953] = { 180, 0, nil },
    [19954] = { 180, 0, nil },
    [19955] = { 180, 15, nil },
    [19956] = { 180, 20, nil },
    [19957] = { 180, 20, nil },
    [19958] = { 180, 15, nil },
    [19959] = { 180, 20, nil },
    [19979] = { 0, 0, nil },
    [19990] = { 120, 20, nil },
    [19991] = { 120, 20, nil },
    [19992] = { 120, 20, nil },
    [20036] = { 180, 60, nil },
    [20071] = { 180, 0, "shield" },
    [20072] = { 180, 0, "shield" },
    [20084] = { 180, 10, nil },
    [20130] = { 360, 0, nil },
    [20503] = { 180, 24, nil },
    [20512] = { 180, 0, nil },
    [20525] = { 180, 0, nil },
    [20534] = { 1800, 0, nil },
    [20636] = { 0, 15, nil },
    [21115] = { 180, 0, "shield" },
    [21116] = { 180, 0, "shield" },
    [21117] = { 180, 0, "shield" },
    [21118] = { 180, 0, "shield" },
    [21119] = { 180, 0, "shield" },
    [21120] = { 180, 0, "shield" },
    [21180] = { 120, 20, nil },
    [21181] = { 300, 0, nil },
    [21326] = { 600, 0, nil },
    [21473] = { 180, 30, nil },
    [21488] = { 180, 0, nil },
    [21579] = { 180, 30, nil },
    [21625] = { 180, 30, "shield" },
    [21647] = { 180, 20, nil },
    [21670] = { 180, 30, nil },
    [21685] = { 180, 60, nil },
    [21748] = { 300, 12, nil },
    [21756] = { 1200, 6, nil },
    [21758] = { 300, 15, nil },
    [21760] = { 300, 20, nil },
    [21763] = { 900, 30, nil },
    [21769] = { 300, 20, nil },
    [21777] = { 300, 12, nil },
    [21784] = { 300, 20, nil },
    [21789] = { 300, 20, nil },
    [21891] = { 180, 0, nil },
    [22268] = { 0, 15, nil },
    [22678] = { 60, 0, nil },
    [22954] = { 120, 15, nil },
    [23001] = { 120, 20, nil },
    [23027] = { 180, 0, nil },
    [23040] = { 120, 40, nil },
    [23041] = { 120, 20, nil },
    [23042] = { 120, 20, nil },
    [23046] = { 120, 20, nil },
    [23047] = { 120, 30, nil },
    [23558] = { 120, 0, "shield" },
    [23570] = { 120, 0, nil },
    [23714] = { 30, 0, nil },
    [23716] = { 600, 0, nil },
    [23835] = { 300, 15, nil },
    [23836] = { 120, 3, nil },
    [24124] = { 300, 30, nil },
    [24125] = { 120, 20, nil },
    [24126] = { 300, 20, nil },
    [24127] = { 300, 0, nil },
    [24128] = { 180, 12, nil },
    [24376] = { 120, 0, "shield" },
    [24390] = { 180, 0, nil },
    [24551] = { 120, 0, nil },
    [25619] = { 120, 20, nil },
    [25620] = { 120, 20, nil },
    [25628] = { 120, 15, nil },
    [25633] = { 120, 15, nil },
    [25634] = { 120, 20, nil },
    [25786] = { 300, 0, nil },
    [25787] = { 0, 10, nil },
    [25829] = { 120, 0, nil },
    [25936] = { 0, 15, nil },
    [25937] = { 0, 15, nil },
    [25994] = { 120, 15, nil },
    [25995] = { 120, 15, nil },
    [25996] = { 120, 15, nil },
    [26055] = { 120, 0, nil },
    [27416] = { 120, 0, nil },
    [27529] = { 120, 0, nil },
    [27770] = { 120, 0, "shield" },
    [27828] = { 120, 20, nil },
    [27891] = { 120, 20, nil },
    [27900] = { 300, 0, nil },
    [28040] = { 0, 15, nil },
    [28041] = { 0, 15, nil },
    [28042] = { 300, 15, nil },
    [28121] = { 120, 0, nil },
    [28223] = { 120, 20, nil },
    [28234] = { 120, 0, "free" },
    [28235] = { 120, 0, "free" },
    [28236] = { 120, 0, "free" },
    [28237] = { 120, 0, "free" },
    [28238] = { 120, 0, "free" },
    [28239] = { 120, 0, "free" },
    [28240] = { 120, 0, "free" },
    [28241] = { 120, 0, "free" },
    [28242] = { 120, 0, "free" },
    [28243] = { 120, 0, "free" },
    [28288] = { 120, 10, nil },
    [28370] = { 120, 20, nil },
    [28528] = { 120, 10, nil },
    [28590] = { 120, 0, nil },
    [28727] = { 120, 0, nil },
    [28798] = { 300, 0, nil },
    [29132] = { 0, 15, nil },
    [29179] = { 0, 15, nil },
    [29181] = { 120, 0, nil },
    [29370] = { 120, 20, nil },
    [29376] = { 120, 20, nil },
    [29383] = { 120, 20, nil },
    [29387] = { 120, 40, nil },
    [29592] = { 300, 0, "free" },
    [29593] = { 300, 0, "free" },
    [29776] = { 120, 20, nil },
    [30293] = { 0, 15, nil },
    [30300] = { 0, 15, nil },
    [30340] = { 0, 15, nil },
    [30343] = { 120, 0, "free" },
    [30344] = { 120, 0, "free" },
    [30345] = { 120, 0, "free" },
    [30346] = { 120, 0, "free" },
    [30348] = { 120, 0, "free" },
    [30349] = { 120, 0, "free" },
    [30350] = { 120, 0, "free" },
    [30351] = { 120, 0, "free" },
    [30620] = { 120, 0, nil },
    [30629] = { 180, 15, nil },
    [30665] = { 120, 20, nil },
    [30696] = { 1800, 0, nil },
    [30841] = { 60, 0, nil },
    [31360] = { 0, 0, nil },
    [31615] = { 0, 15, nil },
    [31617] = { 0, 15, nil },
    [32483] = { 120, 20, nil },
    [32501] = { 180, 20, nil },
    [32534] = { 300, 15, nil },
    [32654] = { 60, 10, nil },
    [32658] = { 120, 20, nil },
    [32694] = { 600, 0, nil },
    [32695] = { 600, 0, nil },
    [32782] = { 1800, 0, nil },
    [32864] = { 600, 0, nil },
    [33046] = { 120, 0, "free" },
    [33828] = { 120, 20, nil },
    [33829] = { 120, 20, nil },
    [33830] = { 120, 20, nil },
    [33831] = { 120, 20, nil },
    [33832] = { 180, 15, nil },
    [34029] = { 600, 0, nil },
    [34049] = { 180, 15, nil },
    [34050] = { 180, 15, nil },
    [34162] = { 180, 15, nil },
    [34163] = { 180, 15, nil },
    [34428] = { 300, 15, nil },
    [34429] = { 0, 15, nil },
    [34430] = { 300, 8, nil },
    [34471] = { 120, 0, nil },
    [34576] = { 180, 15, nil },
    [34577] = { 180, 15, nil },
    [34578] = { 180, 15, nil },
    [34579] = { 180, 15, nil },
    [34580] = { 180, 15, nil },
    [34626] = { 30, 0, nil },
    [35326] = { 180, 15, nil },
    [35327] = { 180, 15, nil },
    [35693] = { 120, 20, nil },
    [35694] = { 300, 30, nil },
    [35700] = { 120, 20, nil },
    [35702] = { 0, 15, nil },
    [35703] = { 180, 0, nil },
    [35935] = { 120, 20, nil },
    [35937] = { 120, 20, nil },
    [36871] = { 0, 20, nil },
    [36872] = { 120, 20, nil },
    [36874] = { 120, 20, nil },
    [36972] = { 120, 20, nil },
    [36993] = { 120, 20, nil },
    [37127] = { 600, 0, nil },
    [37128] = { 600, 0, nil },
    [37166] = { 120, 20, nil },
    [37254] = { 3600, 300, nil },
    [37555] = { 120, 20, nil },
    [37556] = { 120, 20, nil },
    [37557] = { 120, 20, nil },
    [37558] = { 120, 20, nil },
    [37560] = { 120, 20, nil },
    [37561] = { 120, 20, nil },
    [37562] = { 120, 20, nil },
    [37563] = { 120, 20, nil },
    [37578] = { 120, 20, nil },
    [37638] = { 180, 15, nil },
    [37723] = { 120, 20, nil },
    [37734] = { 120, 0, nil },
    [37844] = { 120, 20, nil },
    [37864] = { 120, 0, "free" },
    [37865] = { 120, 0, "free" },
    [37872] = { 120, 40, nil },
    [37873] = { 120, 20, nil },
    [38070] = { 120, 20, nil },
    [38073] = { 120, 15, nil },
    [38074] = { 120, 20, nil },
    [38075] = { 120, 20, nil },
    [38076] = { 120, 20, nil },
    [38077] = { 120, 20, nil },
    [38078] = { 120, 20, nil },
    [38079] = { 120, 20, nil },
    [38080] = { 120, 20, nil },
    [38081] = { 120, 20, nil },
    [38213] = { 120, 20, nil },
    [38257] = { 120, 20, nil },
    [38258] = { 120, 20, nil },
    [38259] = { 120, 20, nil },
    [38287] = { 120, 20, nil },
    [38288] = { 120, 20, nil },
    [38289] = { 120, 40, nil },
    [38290] = { 120, 20, nil },
    [38526] = { 120, 20, nil },
    [38588] = { 120, 0, "free" },
    [38589] = { 120, 0, "free" },
    [38760] = { 120, 20, nil },
    [38761] = { 120, 20, nil },
    [38762] = { 120, 20, nil },
    [38763] = { 120, 20, nil },
    [38764] = { 120, 20, nil },
    [38765] = { 120, 20, nil },
    [39257] = { 120, 20, nil },
    [39292] = { 180, 15, nil },
    [39388] = { 120, 20, nil },
    [39811] = { 120, 20, nil },
    [39819] = { 120, 20, nil },
    [39821] = { 120, 20, nil },
    [40257] = { 120, 20, nil },
    [40354] = { 60, 0, nil },
    [40372] = { 120, 20, nil },
    [40476] = { 300, 0, "free" },
    [40477] = { 300, 0, "free" },
    [40483] = { 300, 0, "free" },
    [40492] = { 600, 0, nil },
    [40531] = { 120, 20, nil },
    [40532] = { 60, 0, nil },
    [40593] = { 60, 0, nil },
    [40601] = { 60, 0, nil },
    [40683] = { 120, 20, nil },
    [41121] = { 60, 0, nil },
    [41587] = { 180, 15, nil },
    [41588] = { 180, 15, nil },
    [41589] = { 180, 15, nil },
    [41590] = { 180, 15, nil },
    [42122] = { 120, 0, "free" },
    [42123] = { 120, 0, "free" },
    [42124] = { 120, 0, "free" },
    [42126] = { 120, 0, "free" },
    [42128] = { 180, 15, nil },
    [42129] = { 180, 15, nil },
    [42130] = { 180, 15, nil },
    [42131] = { 180, 15, nil },
    [42132] = { 180, 15, nil },
    [42133] = { 180, 15, nil },
    [42134] = { 180, 15, nil },
    [42135] = { 180, 15, nil },
    [42136] = { 180, 15, nil },
    [42137] = { 180, 15, nil },
    [42341] = { 180, 6, nil },
    [42395] = { 120, 20, nil },
    [42413] = { 300, 0, nil },
    [42418] = { 300, 30, nil },
    [42988] = { 300, 6, "shield" },
    [43836] = { 120, 20, nil },
    [43837] = { 120, 20, nil },
    [44013] = { 120, 20, nil },
    [44014] = { 120, 15, nil },
    [44015] = { 120, 20, nil },
    [44063] = { 60, 10, nil },
    [44097] = { 300, 0, "free" },
    [44098] = { 300, 0, "free" },
    [44579] = { 120, 0, nil },
    [44597] = { 120, 0, nil },
    [45148] = { 120, 20, nil },
    [45158] = { 120, 20, nil },
    [45263] = { 120, 20, nil },
    [45292] = { 120, 20, nil },
    [45313] = { 120, 20, nil },
    [45466] = { 120, 20, nil },
    [45631] = { 600, 180, nil },
    [46021] = { 120, 20, nil },
    [46051] = { 120, 0, nil },
    [46081] = { 120, 0, "free" },
    [46082] = { 120, 0, "free" },
    [46083] = { 120, 0, "free" },
    [46084] = { 120, 0, "free" },
    [46085] = { 120, 0, "free" },
    [46086] = { 120, 20, nil },
    [46087] = { 120, 20, nil },
    [46088] = { 120, 20, nil },
    [46312] = { 120, 0, nil },
    [46839] = { 0, 0, nil },
    [46840] = { 0, 0, nil },
    [47080] = { 180, 15, nil },
    [47088] = { 180, 15, nil },
    [47290] = { 180, 15, nil },
    [47451] = { 180, 15, nil },
    [47725] = { 120, 0, nil },
    [47726] = { 120, 0, nil },
    [47727] = { 120, 0, nil },
    [47728] = { 120, 0, nil },
    [47734] = { 120, 20, nil },
    [47735] = { 120, 20, nil },
    [47879] = { 120, 0, nil },
    [47880] = { 120, 0, nil },
    [47881] = { 120, 0, nil },
    [47882] = { 120, 0, nil },
    [47946] = { 120, 0, nil },
    [47947] = { 120, 0, nil },
    [47948] = { 120, 0, nil },
    [47949] = { 120, 0, nil },
    [48018] = { 120, 0, nil },
    [48019] = { 120, 0, nil },
    [48020] = { 120, 0, nil },
    [48021] = { 120, 0, nil },
    [48722] = { 120, 20, nil },
    [48724] = { 120, 20, nil },
    [49080] = { 120, 20, nil },
    [49116] = { 600, 0, nil },
    [49118] = { 600, 0, nil },
    [50235] = { 180, 15, nil },
    [50259] = { 180, 20, nil },
    [50260] = { 120, 20, nil },
    [50339] = { 120, 0, nil },
    [50346] = { 120, 0, nil },
    [50354] = { 120, 0, nil },
    [50356] = { 120, 0, "shield" },
    [50357] = { 120, 20, nil },
    [50361] = { 60, 10, nil },
    [50364] = { 60, 10, nil },
    [50726] = { 120, 0, nil },
    [51377] = { 120, 0, "free" },
    [51378] = { 120, 0, "free" },
    [54573] = { 120, 6, nil },
    [54589] = { 120, 6, nil },
    [270225] = { 0, 0, nil },
    [270276] = { 0, 0, nil },
    [271903] = { 0, 0, nil },
    [271904] = { 0, 0, nil },
    [271905] = { 0, 0, nil },
    [271906] = { 0, 0, nil },
    [272059] = { 0, 0, nil },
    [272060] = { 0, 0, nil },
    [272061] = { 0, 0, nil },
    [272062] = { 0, 0, nil },
    [272438] = { 0, 0, nil },
    [272439] = { 0, 0, nil },
    [273298] = { 0, 0, nil },
    [273643] = { 0, 0, nil },
    [273840] = { 0, 0, nil },
    [274152] = { 0, 0, nil },
    [274641] = { 0, 0, nil },
    [276895] = { 0, 5, "shield" },
    [280766] = { 0, 0, nil },
}
local ENEMY_ICON = 26
local ENEMY_UNKNOWN_KEEP = 600 -- cooldown not known: the icon stays this long, counting the time since it was used
local ENEMY_BORDER = { free = { 1, 1, 1 }, immune = { 1, 0.82, 0 }, shield = { 0.35, 0.75, 1 } }

local enemy = { bySpell = nil, waiting = {}, records = {}, holders = {}, seen = 0, hidden = 0, used = 0,
    gear = {} } -- gear[key] = { [13] = itemID, [14] = itemID, time = when inspected }
local ENEMY_GEAR_KEEP = 900 -- an inspection is trusted for 15 minutes
addon.enemy = enemy

local function EnemyOn()
    return TrinketMenuDB ~= nil and TrinketMenuDB.enemyTrinkets == true
end

-- spell -> trinket, from the items themselves (each trinket's Use: spell)
local function MapEnemySpells()
    enemy.bySpell = enemy.bySpell or {}
    local getItemSpell = (C_Item and C_Item.GetItemSpell) or _G.GetItemSpell
    if not getItemSpell then return end
    for itemID in pairs(ENEMY_TRINKETS) do
        if not enemy.waiting[itemID] or enemy.waiting[itemID] == "ask" then
            local ok, _, spellID = pcall(getItemSpell, itemID)
            if ok and spellID and not IsSecret(spellID) then
                enemy.bySpell[spellID] = itemID
                enemy.waiting[itemID] = "done"
            elseif not enemy.waiting[itemID] then
                enemy.waiting[itemID] = "ask"
                if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
            end
        end
    end
end

-- Seconds from a tooltip line's "(2 Min Cooldown)", "(Reutilizacion de 15 min)", "(15 Min. Abklingzeit)".
local function SecondsIn(text, wantCooldown)
    if type(text) ~= "string" or IsSecret(text) then return nil end
    local lower = text:lower()
    local total, found = 0, false
    for number, unit in lower:gmatch("(%d+%.?%d*)%s*(%a+)") do
        local value = tonumber(number)
        local scale = (unit:find("^h") or unit:find("^st")) and 3600 or (unit:find("^m") and 60)
            or ((unit:find("^s") or unit:find("^seg")) and 1) or nil
        if value and scale then
            total = total + value * scale
            found = true
            if not wantCooldown then break end
        end
    end
    return found and total or nil
end

-- Cooldown and effect of a trinket: our table, else its tooltip ("Use: ... for 5 sec ... (15 Min Cooldown)"),
-- else the spell's base cooldown.
local function EnemyTrinketInfo(itemID, spellID)
    local row = ENEMY_TRINKETS[itemID] or { 0, 0 }
    local cooldown, effect, kind = row[1], row[2], row[3]
    if cooldown == 0 and C_TooltipInfo and C_TooltipInfo.GetItemByID then
        local ok, data = pcall(C_TooltipInfo.GetItemByID, itemID)
        local useText = _G.ITEM_SPELL_TRIGGER_ONUSE
        if ok and type(data) == "table" and type(data.lines) == "table" then
            for _, line in ipairs(data.lines) do
                local text = line.leftText
                if type(text) == "string" and not IsSecret(text) and useText and text:sub(1, #useText) == useText then
                    local last = text:match("%(([^%(%)]*)%)%s*$")
                    cooldown = (last and SecondsIn(last, true)) or cooldown
                    if effect == 0 then effect = SecondsIn(text:gsub("%b()", ""), false) or 0 end
                end
            end
        end
    end
    if cooldown == 0 and spellID and GetSpellBaseCooldown then
        local ok, ms = pcall(GetSpellBaseCooldown, spellID)
        if ok and type(ms) == "number" and not IsSecret(ms) and ms > 1500 then cooldown = ms / 1000 end
    end
    return cooldown, effect, kind
end

local function UnitKey(unit)
    local ok, guid = pcall(UnitGUID, unit)
    if ok and type(guid) == "string" and not IsSecret(guid) then return guid end
    local okName, name = pcall(UnitName, unit)
    if okName and type(name) == "string" and not IsSecret(name) then return "name:" .. name end
end

local function IsEnemyPlayer(unit)
    local okPlayer, isPlayer = pcall(UnitIsPlayer, unit)
    if not okPlayer or IsSecret(isPlayer) or not isPlayer then return false end
    local okAttack, canAttack = pcall(UnitCanAttack, "player", unit)
    if not okAttack or IsSecret(canAttack) then return false end
    return canAttack == true
end

-- An enemy used a trinket: remembered by who it was (also when their nameplate is not shown right now).
function addon:EnemyUsedTrinket(key, itemID, spellID, who)
    local cooldown, effect, kind = EnemyTrinketInfo(itemID, spellID)
    enemy.records[key] = enemy.records[key] or {}
    enemy.records[key][itemID] = { item = itemID, start = GetTime(), cooldown = cooldown, effect = effect, kind = kind }
    enemy.used = enemy.used + 1
    local name = GetItemInfo(itemID) or L("ITEM_N", itemID)
    if who then Print(L("ENEMY_USED", who, name)) else Print(L("ENEMY_USED_SOMEONE", name)) end
    self:UpdateEnemyIcons()
end

local enemyFrame = CreateFrame("Frame")
enemy.frame = enemyFrame
local function EnemyCast(unit, spellID)
    if type(unit) ~= "string" or IsSecret(unit) then return end
    if not (unit:find("^nameplate") or unit == "target" or unit == "focus" or unit:find("^arena")) then return end
    if not IsEnemyPlayer(unit) then return end
    enemy.seen = enemy.seen + 1
    if IsSecret(spellID) then
        enemy.hidden = enemy.hidden + 1
        return
    end
    if not enemy.bySpell then MapEnemySpells() end
    local itemID = spellID and enemy.bySpell[spellID]
    if not itemID then return end
    local key = UnitKey(unit)
    if not key then return end
    local okName, who = pcall(UnitName, unit)
    if not okName or IsSecret(who) then who = nil end
    addon:EnemyUsedTrinket(key, itemID, spellID, who)
end

enemyFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        local unit, _, spellID = ...
        EnemyCast(unit, spellID)
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        local itemID = ...
        if ENEMY_TRINKETS[itemID] and enemy.waiting[itemID] == "ask" then MapEnemySpells() end
        -- (1.9.4) the name of a mount trinket arriving while the options are open ("Item 11122" before)
        -- (this is the enemy trinkets' frame: the addon is `addon` here, not `self`)
        if addon.options and addon.options:IsShown() and not IsSecret(itemID) then
            local mounts = addon:GetMountTrinkets()
            if itemID == mounts[13] or itemID == mounts[14] then addon:UpdateOptionsText() end
        end
    elseif event == "INSPECT_READY" then
        if enemy.ReadInspection then enemy.ReadInspection() end
    elseif event == "PLAYER_TARGET_CHANGED" then
        if IsEnemyPlayer("target") then addon:InspectEnemy("target") end
        addon:UpdateEnemyIcons()
    else
        addon:UpdateEnemyIcons()
    end
end)

-- One small icon: the trinket, a sweep for its cooldown, a bright border while its effect lasts, the time in it.
local function NewEnemyIcon(parent)
    local button = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    button:SetSize(ENEMY_ICON, ENEMY_ICON)
    button.border = button:CreateTexture(nil, "BACKGROUND")
    button.border:SetPoint("TOPLEFT", -2, 2)
    button.border:SetPoint("BOTTOMRIGHT", 2, -2)
    button.border:SetColorTexture(0, 0, 0, 1)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    button.cooldown:SetAllPoints()
    button.cooldown.noCooldownCount = true -- Forever OmniCC and others: the number is ours
    if button.cooldown.SetHideCountdownNumbers then button.cooldown:SetHideCountdownNumbers(true) end
    local over = CreateFrame("Frame", nil, button)
    over:SetAllPoints()
    over:SetFrameLevel(button.cooldown:GetFrameLevel() + 1)
    button.time = over:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    button.time:SetPoint("CENTER", 0, 0)
    return button
end

local function EnemyHolder(index)
    local holder = enemy.holders[index]
    if not holder then
        holder = CreateFrame("Frame", nil, UIParent)
        holder:SetSize(ENEMY_ICON * 2 + 4, ENEMY_ICON)
        holder:SetFrameStrata("MEDIUM")
        holder.icons = { NewEnemyIcon(holder), NewEnemyIcon(holder) }
        holder.icons[1]:SetPoint("LEFT", holder, "LEFT", 0, 0)
        holder.icons[2]:SetPoint("LEFT", holder.icons[1], "RIGHT", 4, 0)
        enemy.holders[index] = holder
    end
    return holder
end

-- Short enough for a small icon: 15m, 45, 4.2 (like the cooldown numbers of the game and OmniCC).
local function FormatEnemyTime(seconds)
    if seconds >= 3600 then return string.format("%dh", math.ceil(seconds / 3600)) end
    if seconds >= 60 then return string.format("%dm", math.ceil(seconds / 60)) end
    if seconds < 10 then return string.format("%.1f", seconds) end
    return tostring(math.floor(seconds + 0.5))
end

-- Draws one trinket of an enemy; false when it is over (ready again, or forgotten).
local function DrawEnemyIcon(button, record, now)
    local since = now - record.start
    local effectLeft = record.effect - since
    if record.cooldown > 0 and since >= record.cooldown then return false end
    if record.cooldown <= 0 and since >= ENEMY_UNKNOWN_KEEP then return false end
    button.icon:SetTexture((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(record.item))
        or "Interface\\Icons\\INV_Misc_QuestionMark")
    if button.drawnStart ~= record.start then
        button.drawnStart = record.start
        if record.cooldown > 0 then button.cooldown:SetCooldown(record.start, record.cooldown) else button.cooldown:Clear() end
    end
    if effectLeft > 0 then
        local color = ENEMY_BORDER[record.kind or "free"] or ENEMY_BORDER.free
        button.border:SetColorTexture(color[1], color[2], color[3], 1)
        button.time:SetTextColor(1, 0.82, 0)
        button.time:SetText(FormatEnemyTime(effectLeft))
        button.icon:SetDesaturated(false)
    else
        button.border:SetColorTexture(0, 0, 0, 1)
        button.icon:SetDesaturated(true)
        if record.cooldown > 0 then
            button.time:SetTextColor(1, 1, 1)
            button.time:SetText(FormatEnemyTime(record.cooldown - since))
        else
            button.time:SetTextColor(0.7, 0.7, 0.7)
            button.time:SetText("+" .. FormatEnemyTime(since))
        end
    end
    button:Show()
    return true
end

-- A trinket they wear and have not used (seen by inspecting them): in colour, no time, ready.
local function DrawEnemyReady(button, itemID)
    button.icon:SetTexture((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID))
        or "Interface\\Icons\\INV_Misc_QuestionMark")
    button.icon:SetDesaturated(false)
    button.border:SetColorTexture(0.2, 0.8, 0.2, 1)
    if button.drawnStart then
        button.drawnStart = nil
        button.cooldown:Clear()
    end
    button.time:SetText("")
    button:Show()
end

-- Their worn trinkets with a "Use:" effect, from the last inspection (none when not inspected).
local function ReadyTrinkets(key, records)
    local gear = key and enemy.gear[key]
    local list = {}
    if not gear then return list end
    for _, slot in ipairs({ 13, 14 }) do
        local itemID = gear[slot]
        if itemID and not (records and records[itemID]) and (ENEMY_TRINKETS[itemID] or ItemHasUse(itemID)) then
            list[#list + 1] = itemID
        end
    end
    return list
end

-- The enemies on screen with a trinket used: their nameplates (or your target's frame when it has no nameplate).
function addon:UpdateEnemyIcons()
    local now = GetTime()
    -- the test is over: its made-up trinkets go
    if enemy.testUntil and now >= enemy.testUntil then
        enemy.testUntil = nil
        if enemy.testKey then enemy.records[enemy.testKey] = nil end
        enemy.testKey = nil
    end
    local used = 0
    local function Place(key, unit, anchor, point, relative, x)
        if not key then return end
        if unit and key ~= enemy.testKey and not IsEnemyPlayer(unit) then return end
        local records = enemy.records[key]
        local ready = ReadyTrinkets(key, records)
        if not ((records and next(records)) or #ready > 0) then return end
        used = used + 1
        local holder = EnemyHolder(used)
        holder:ClearAllPoints()
        if not pcall(holder.SetPoint, holder, point, anchor, relative, x, 0) then
            holder:Hide()
            used = used - 1
            return
        end
        local index = 0
        for itemID, record in pairs(records or {}) do
            if index < 2 then
                index = index + 1
                if not DrawEnemyIcon(holder.icons[index], record, now) then
                    records[itemID] = nil
                    index = index - 1
                end
            end
        end
        for _, itemID in ipairs(ready) do
            if index < 2 then
                index = index + 1
                DrawEnemyReady(holder.icons[index], itemID)
            end
        end
        for i = index + 1, 2 do holder.icons[i]:Hide() end
        if index == 0 then
            holder:Hide()
            used = used - 1
        else
            holder:Show()
        end
    end
    if EnemyOn() or enemy.testUntil then
        local targetPlate
        if C_NamePlate and C_NamePlate.GetNamePlateForUnit then
            for i = 1, 40 do
                local unit = "nameplate" .. i
                local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
                if ok and plate and UnitExists(unit) then
                    local key = UnitKey(unit)
                    if key and key == UnitKey("target") then targetPlate = true end
                    Place(key, unit, plate, "LEFT", "RIGHT", 2)
                end
            end
        end
        if not targetPlate and TargetFrame and TargetFrame:IsShown() and UnitExists("target") then
            Place(UnitKey("target"), "target", TargetFrame, "LEFT", "RIGHT", -2)
        end
        if enemy.testUntil and not UnitExists("target") then
            Place("test", nil, UIParent, "CENTER", "CENTER", 0)
        end
    end
    for i = used + 1, #enemy.holders do enemy.holders[i]:Hide() end
    -- forget enemies whose trinkets are ready again, even when they are not on screen
    for key, records in pairs(enemy.records) do
        for itemID, record in pairs(records) do
            local since = now - record.start
            if (record.cooldown > 0 and since >= record.cooldown) or (record.cooldown <= 0 and since >= ENEMY_UNKNOWN_KEEP) then
                records[itemID] = nil
            end
        end
        if not next(records) then enemy.records[key] = nil end
    end
    for key, gear in pairs(enemy.gear) do
        if now - gear.time > ENEMY_GEAR_KEEP then enemy.gear[key] = nil end
    end
end

local enemyTicker = CreateFrame("Frame")
enemy.ticker = enemyTicker
enemyTicker:SetScript("OnUpdate", function(self, elapsed)
    self.elapsed = (self.elapsed or 0) + elapsed
    if self.elapsed < 0.1 then return end
    self.elapsed = 0
    if next(enemy.records) or enemy.testUntil or next(enemy.gear) then
        addon:UpdateEnemyIcons()
    else
        for _, holder in ipairs(enemy.holders) do holder:Hide() end
    end
end)

-- Inspects a player (like the game's Inspect) to see the trinkets they wear. The game answers with INSPECT_READY.
-- Not while the game's own inspect window is open (it uses the same inspection), and once every 15 minutes per player.
function addon:InspectEnemy(unit, forTest)
    if not (UnitExists(unit) and UnitIsPlayer(unit)) then return false end
    local key = UnitKey(unit)
    if not key then return false end
    local known = enemy.gear[key]
    if known and GetTime() - known.time < ENEMY_GEAR_KEEP then
        if forTest then self:BuildEnemyTest(key) end
        return true
    end
    if InspectFrame and InspectFrame:IsShown() then return false end
    if not (CanInspect and NotifyInspect) then return false end
    local okCan, can = pcall(CanInspect, unit)
    if not okCan or IsSecret(can) or not can then return false end
    enemy.inspecting = { key = key, unit = unit, test = forTest, since = GetTime() }
    pcall(NotifyInspect, unit)
    return true
end

local function ReadInspection()
    local job = enemy.inspecting
    if not job then return end
    enemy.inspecting = nil
    if UnitKey(job.unit) ~= job.key then return end -- target changed meanwhile
    local gear = { time = GetTime() }
    for _, slot in ipairs({ 13, 14 }) do
        local ok, itemID = pcall(GetInventoryItemID, job.unit, slot)
        if ok and itemID and not IsSecret(itemID) then gear[slot] = itemID end
    end
    enemy.gear[job.key] = gear
    if job.test then addon:BuildEnemyTest(job.key) end
    addon:UpdateEnemyIcons()
end
enemy.ReadInspection = ReadInspection

function addon:ApplyEnemyTrinkets()
    enemyFrame:UnregisterAllEvents()
    if EnemyOn() then
        for _, event in ipairs({ "UNIT_SPELLCAST_SUCCEEDED", "GET_ITEM_INFO_RECEIVED", "NAME_PLATE_UNIT_ADDED",
            "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED", "INSPECT_READY" }) do
            pcall(enemyFrame.RegisterEvent, enemyFrame, event)
        end
        MapEnemySpells()
    else
        enemy.records = {}
    end
    self:UpdateEnemyIcons()
end

function addon:SetEnemyTrinkets(enabled)
    TrinketMenuDB.enemyTrinkets = enabled and true or false
    Print(L(enabled and "ENEMY_ON" or "ENEMY_OFF"))
    self:ApplyEnemyTrinkets()
    self:UpdateOptionsText()
end

-- Test: 20 seconds of your target's own trinkets (inspected) as if just used, or two made-up ones (an insignia and a
-- Transformative Cocoon) when it is not a player you can inspect (or in the middle of the screen with no target).
function addon:BuildEnemyTest(key)
    local now = GetTime()
    local records = {}
    local gear = key and enemy.gear[key]
    local names = {}
    for _, slot in ipairs({ 13, 14 }) do
        local itemID = gear and gear[slot]
        if itemID and (ENEMY_TRINKETS[itemID] or ItemHasUse(itemID)) then
            local cooldown, effect, kind = EnemyTrinketInfo(itemID)
            records[itemID] = { item = itemID, start = now, cooldown = cooldown, effect = effect, kind = kind }
            names[#names + 1] = GetItemInfo(itemID) or L("ITEM_N", itemID)
        end
    end
    if next(records) then
        Print(L("ENEMY_TEST_REAL", table.concat(names, ", ")), true)
    else
        if gear then Print(L("ENEMY_TEST_NONE"), true) end
        records = {
            [18834] = { item = 18834, start = now, cooldown = 300, effect = 0, kind = "free" },
            [276895] = { item = 276895, start = now, cooldown = 900, effect = 5, kind = "shield" },
        }
        Print(L("ENEMY_TEST"), true)
    end
    if enemy.testKey and enemy.testKey ~= key and enemy.testKey ~= "test" then enemy.records[enemy.testKey] = nil end
    enemy.testKey = key or "test"
    enemy.testUntil = now + 20
    enemy.records[enemy.testKey] = records
    self:UpdateEnemyIcons()
end

function addon:TestEnemyTrinkets()
    local key = UnitExists("target") and UnitKey("target") or nil
    if key and UnitIsPlayer("target") and self:InspectEnemy("target", true) then
        if enemy.inspecting then Print(L("ENEMY_INSPECTING"), true) end
        return
    end
    self:BuildEnemyTest(key)
end

function addon:EnemyTrinketStatus()
    if not enemy.bySpell then MapEnemySpells() end
    local known = 0
    for _ in pairs(enemy.bySpell or {}) do known = known + 1 end
    Print(L("ENEMY_STATUS", L(EnemyOn() and "STATUS_ENABLED" or "STATUS_DISABLED"), known, enemy.seen, enemy.hidden,
        enemy.used), true)
end
end)()

addon:SetScript("OnEvent", function(self, event, ...)
    if event == "PLAYER_LOGIN" then
        TrinketMenuDB = TrinketMenuDB or {}
        self.loginAt = GetTime()
        self:LoadCharacterRestores()
        self:LoadCharacterPositions() -- before the bars are made: they open where this character left them
        self:CreateWindow()
        self:UpdateHotkeys()
        self:ApplyVisibility()
        self:CreateMinimapButton()
        self:RegisterSettingsPanel()
        self:ApplyMinimapVisibility()
        self:HookCharacterSlots()
        self:ApplyEnemyTrinkets()
        if CharacterFrame and CharacterFrame.HookScript then
            CharacterFrame:HookScript("OnShow", function() addon:HookCharacterSlots() end)
        end
        -- Mount trinket: mounting and dismounting are checked twice a second (cheap until one happens).
        local mountWatcher = CreateFrame("Frame")
        mountWatcher:SetScript("OnUpdate", function(watcher, elapsed)
            watcher.elapsed = (watcher.elapsed or 0) + elapsed
            if watcher.elapsed >= 0.5 then
                watcher.elapsed = 0
                addon:CheckGather() -- before the mount trinket: mounting puts your gear back first
                addon:CheckDawn() -- also before it: leaving Stratholme, your own trinket comes back first
                addon:CheckMount()
                addon:FlushQueuedSwaps()
                if addon.swapsSent and next(addon.swapsSent) then addon:UpdateQueueIndicators() end
                -- The trinket bar runs the rotation while it is shown; hidden, it has to go on from here.
                if not (addon.window and addon.window:IsShown()) then addon:CheckAutoQueue() end
            end
        end)

        -- Migrate legacy keybindings (FOREVERTRINKET1 / FOREVERTRINKET2 -> CLICK ForeverTrinketMenuSlot...)
        if GetBindingKey and SetBinding then
            local changed = false
            local function MigrateOldBinding(oldToken, newToken)
                local key1, key2 = GetBindingKey(oldToken)
                if key1 then
                    SetBinding(key1, newToken)
                    changed = true
                end
                if key2 then
                    SetBinding(key2, newToken)
                    changed = true
                end
            end
            MigrateOldBinding("FOREVERTRINKET1", "CLICK ForeverTrinketMenuSlot1:LeftButton")
            MigrateOldBinding("FOREVERTRINKET2", "CLICK ForeverTrinketMenuSlot2:LeftButton")
            if changed and SaveBindings and GetCurrentBindingSet then
                pcall(SaveBindings, GetCurrentBindingSet())
            end
        end

        SLASH_FOREVERTRINKETMENU1 = "/trinketmenu"
        local function SlashCommand(msg)
            local rawMsg = (msg or ""):match("^%s*(.-)%s*$")  -- profile names keep their capitals
            msg = rawMsg:lower()
            local cmd, arg = msg:match("^(%S*)%s*(.-)$")
            if cmd == "options" or cmd == "opt" or cmd == "config" then
                self:ToggleOptions()
            elseif cmd == "test" then
                local testID = GetInventoryItemID("player", 13) or GetInventoryItemID("player", 14) or 280766
                self:ShowCenterAlert(testID)
                self:PlayReadySound()
                Print(L("TEST_ALERT_SHOWN"))
            elseif (cmd == "auto" or cmd == "autoqueue" or cmd == "queue") and (arg == "1" or arg == "2") then
                local slotID = arg == "1" and 13 or 14
                self:SetSlotQueue(slotID, not self:IsSlotQueueOn(slotID))
            elseif (cmd == "auto" or cmd == "autoqueue" or cmd == "queue") and (arg == "pause" or arg:match("^pause [12]$")) then
                local n = arg:match("([12])$")
                self:SetQueuePaused(n and (n == "1" and 13 or 14), true)
            elseif (cmd == "auto" or cmd == "autoqueue" or cmd == "queue") and (arg == "resume" or arg:match("^resume [12]$")) then
                local n = arg:match("([12])$")
                self:SetQueuePaused(n and (n == "1" and 13 or 14), false)
            elseif cmd == "pause" or cmd == "resume" then
                local n = arg:match("^([12])$")
                self:SetQueuePaused(n and (n == "1" and 13 or 14), cmd == "pause")
            elseif cmd == "hideperslot" or cmd == "ocultarporranura" then
                self:SetHidePerSlot(TrinketMenuDB.hidePerSlot ~= true)
            elseif cmd == "rings" or cmd == "anillos" then
                self:SetRingRotation(not self:RingRotationOn())
            elseif cmd == "stoponswap" then
                self:SetStopOnSwap(not TrinketMenuDB.stopOnSwap)
            elseif cmd == "holdhand" or cmd == "handpicked" then
                self:SetHoldHandPicked(not TrinketMenuDB.holdHandPicked)
            elseif cmd == "enemies" or cmd == "enemy" or cmd == "enemigos" then
                if arg == "test" or arg == "prueba" then
                    self:TestEnemyTrinkets()
                elseif arg == "status" or arg == "estado" then
                    self:EnemyTrinketStatus()
                else
                    self:SetEnemyTrinkets(not TrinketMenuDB.enemyTrinkets)
                end
            elseif cmd == "charclick" or cmd == "altclick" then
                self:SetCharacterClick(TrinketMenuDB.charClick == false)
            elseif cmd == "profile" or cmd == "profiles" then
                -- profile save|load|delete <name> [1|2|r1|r2], profile list (r1/r2: the rings, 1.9.3)
                local action = arg:match("^(%S*)")
                local rest = rawMsg:match("^%S+%s+%S+%s*(.-)$") or ""
                local name, n = rest:match("^(.-)%s+([rR]?[12])$")
                if not name then name = rest end
                n = n and n:lower()
                local slotID = ({ ["1"] = 13, ["2"] = 14, r1 = 11, r2 = 12 })[n or "1"]
                if action == "save" and name ~= "" then
                    self:SaveQueueProfile(name, slotID)
                elseif action == "load" and name ~= "" then
                    self:LoadQueueProfile(name, slotID)
                elseif (action == "delete" or action == "del") and name ~= "" then
                    self:DeleteQueueProfile(name)
                elseif action == "list" or action == "" then
                    self:ListQueueProfiles()
                else
                    Print(L("PROFILE_USAGE"))
                end
            elseif cmd == "role" then
                -- role dps|tank|heal [1|2]
                local role, n = arg:match("^(%S*)%s*(%S*)")
                self:FillQueueForRole(role, n == "2" and 14 or 13)
            elseif cmd == "setqueue" or cmd == "setqueues" then
                -- setqueue link|forget <set name>, setqueue list
                local action = arg:match("^(%S*)")
                local name = rawMsg:match("^%S+%s+%S+%s*(.-)%s*$") or ""
                if action == "link" and name ~= "" then
                    self:LinkSetQueues(name)
                elseif (action == "forget" or action == "clear") and name ~= "" then
                    self:ForgetSetQueues(name)
                elseif action == "list" or action == "" then
                    self:ListSetQueues()
                else
                    Print(L("SET_QUEUES_USAGE"))
                end
            elseif cmd == "auto" or cmd == "autoqueue" or cmd == "queue" then
                TrinketMenuDB.autoQueueEnabled = not TrinketMenuDB.autoQueueEnabled
                local status = TrinketMenuDB.autoQueueEnabled and L("STATUS_ENABLED") or L("STATUS_DISABLED")
                Print(L("AUTOQUEUE_STATUS", status))
                self:UpdateOptionsText()
            elseif cmd == "scale" then
                local num = tonumber(arg)
                if num and num >= 0.5 and num <= 2.0 then
                    TrinketMenuDB.scale = num
                    self:ApplyScale()
                    self:UpdateOptionsText()
                    Print(L("SCALE_SET", tostring(num)))
                else
                    Print(L("SCALE_USAGE"))
                end
            elseif cmd == "cols" or cmd == "columns" then
                local num = tonumber(arg)
                if num and num >= 1 and num <= 10 and num == math.floor(num) then
                    TrinketMenuDB.columns = num
                    self:RefreshItemMenu()
                    self:UpdateOptionsText()
                    Print(L("COLUMNS_SET", num))
                else
                    Print(L("COLUMNS_USAGE"))
                end
            elseif cmd == "sound" then
                if arg == "" then
                    self:SetReadySound(TrinketMenuDB.soundReady == false)
                elseif arg == "list" then
                    self:ListReadySounds()
                else
                    self:SetReadySoundChoice(arg)
                end
            elseif cmd == "chat" then
                self:SetHideChat(not TrinketMenuDB.hideChat)
            elseif cmd == "minimap" then
                self:SetHideMinimap(not TrinketMenuDB.hideMinimapButton)
            elseif cmd == "pin" then
                self:SetPinnedList(not TrinketMenuDB.pinnedList)
            elseif cmd == "pingear" or cmd == "gearpin" then
                self:SetPinnedGear(not TrinketMenuDB.pinnedGear)
            elseif cmd == "mount" then
                self:SetMountSwap(not TrinketMenuDB.mountSwap)
            elseif cmd == "dawn" then
                if arg == "1" or arg == "2" then
                    self:SetDawnSlot(arg == "1" and 13 or 14)
                elseif arg == "auto" or self.DAWN_IDS[arg] then
                    self:SetDawnChoice(arg)
                elseif arg == "" then
                    self:SetDawnSwap(not TrinketMenuDB.dawnSwap)
                else
                    Print(L("DAWN_USAGE"))
                end
            elseif cmd == "listscale" then
                local num = tonumber(arg)
                if arg == "bar" then
                    self:SetListScale(nil)
                    Print(L("LIST_SCALE_BAR"))
                elseif num and num >= 0.5 and num <= 2.0 then
                    self:SetListScale(num)
                    Print(L("LIST_SCALE_SET", tostring(self:ListScale())))
                else
                    Print(L("LIST_SCALE_USAGE"))
                end
            elseif cmd == "mountpvp" then
                self:SetMountNoPvP(not TrinketMenuDB.mountNoPvP)
            elseif cmd == "biome" or cmd == "bioma" then
                self:SetMountBiome(not TrinketMenuDB.mountBiome)
            elseif cmd == "ride" then
                if arg == "clear" then
                    TrinketMenuDB.rideGear = nil
                    Print(L("RIDE_CLEARED"))
                    self:UpdateOptionsText()
                elseif arg == "" then
                    self:SetRideSwap(not TrinketMenuDB.rideSwap)
                    Print(self:RideSummary())
                else
                    Print(L("RIDE_USAGE"))
                end
            elseif cmd == "fixed" then
                self:SetMenuFixed(not TrinketMenuDB.menuFixed)
            elseif cmd == "soon" then
                -- alone: on/off; a number: those seconds (and on); off: off
                if arg == "" then
                    self:SetWarnSoon(not TrinketMenuDB.warnSoon)
                elseif arg == "off" then
                    self:SetWarnSoon(false)
                elseif tonumber(arg) then
                    self:SetWarnSeconds(arg)
                    self:SetWarnSoon(true)
                else
                    Print(L("SOON_USAGE"))
                end
            elseif cmd == "opacity" or cmd == "alpha" then
                -- in combat, then out of combat (one number: both)
                local inFight, idle = arg:match("^(%d+)%%?%s*(%d*)%%?$")
                if inFight then
                    self:SetBarOpacity(true, inFight)
                    self:SetBarOpacity(false, idle ~= "" and idle or inFight)
                    Print(L("OPACITY_SET", self:BarOpacity(true), self:BarOpacity(false)))
                else
                    Print(L("OPACITY_USAGE", self:BarOpacity(true), self:BarOpacity(false)))
                end
            elseif cmd == "shiftmenu" then
                self:SetMenuOnShift(not TrinketMenuDB.menuOnShift)
            elseif cmd == "mountinstance" then
                self:SetMountNoInstance(not TrinketMenuDB.mountNoInstance)
            elseif cmd == "craft" then
                if arg == "list" then
                    self:ListCraftItems()
                elseif arg == "" then
                    self:SetCraftSwap(not TrinketMenuDB.craftSwap)
                else
                    Print(L("CRAFT_USAGE"))
                end
            elseif cmd == "gather" then
                if arg == "list" then
                    self:ListGatherItems()
                elseif arg == "" then
                    self:SetGatherSwap(not TrinketMenuDB.gatherSwap)
                elseif arg == "near" or arg == "cerca" then
                    self:SetGatherNearby(not TrinketMenuDB.gatherNearby)
                else
                    Print(L("GATHER_USAGE"))
                end
            elseif cmd == "wait" then
                self:SetWaitForEffect(TrinketMenuDB.waitForEffect == false)
            elseif cmd == "delay" then
                if arg == "" then
                    Print(L("SWAP_DELAY_USAGE", MAX_SWAP_DELAY))
                else
                    self:SetSwapDelay(arg)
                end
            elseif cmd == "keybinds" or cmd == "keys" then
                self:SetShowKeybinds(TrinketMenuDB.showKeybinds == false)
            elseif cmd == "slotkeys" then
                self:SetSlotKeybinds(TrinketMenuDB.slotKeybinds == false)
            elseif cmd == "unhide" then
                self:UnhideAllTrinkets()
            elseif cmd == "shifthide" or cmd == "hiding" then
                self:SetShiftHide(TrinketMenuDB.shiftHide ~= true)
            elseif cmd == "shifthidden" then
                self:SetShiftShowsHidden(TrinketMenuDB.shiftShowsHidden == false)
            elseif cmd == "combat" then
                -- /trinketmenu combat [always|combat|ooc]; without a word it switches "only in combat" on and off
                if arg == "always" or arg == "combat" or arg == "ooc" then
                    self:SetCombatShow(arg)
                else
                    self:SetCombatShow(TrinketMenuDB.combatShow == "combat" and "always" or "combat")
                end
            elseif cmd == "cdtext" then
                self:SetHideCooldownText(not TrinketMenuDB.hideCooldownText)
            elseif cmd == "font" then
                self:SetTextFont(arg)
            elseif cmd == "textsize" then
                self:SetTextSize(arg)
            elseif cmd == "outline" then
                self:SetTextOutline(arg)
            elseif cmd == "textcolor" or cmd == "color" or cmd == "colour" then
                self:SetTextColor(arg)
            elseif cmd == "lang" then
                self:SetLanguage(arg)
            elseif cmd == "side" then
                self:SetMenuSide(arg)
            elseif cmd == "skin" then
                self:SetSkin(arg)
            elseif cmd == "clicks" then
                self:SetClassicClicks(not TrinketMenuDB.classicClicks)
            elseif cmd == "gear" then
                self:SetGearBar(not TrinketMenuDB.gearBar)
            elseif cmd == "charpos" then
                self:SetPositionsPerCharacter(not TrinketMenuDB.positionsPerCharacter)
            elseif cmd == "tooltips" then
                self:SetHideTooltips(not TrinketMenuDB.hideTooltips)
            elseif cmd == "equipped" then
                self:SetHideEquipped(not TrinketMenuDB.hideEquipped)
            elseif cmd == "omnicc" then
                self:SetHideOmniCCButton(not TrinketMenuDB.hideOmniCCButton)
            elseif cmd == "order" then
                if arg == "" then arg = KeepsPlaces() and "name" or "keep" end
                self:SetListOrder(arg)
            elseif cmd == "tooltip" then
                self:SetTooltipPosition(arg)
            elseif cmd == "help" or cmd == "?" then
                Print(L("HELP"))
            elseif cmd == "lock" or cmd == "unlock" then
                TrinketMenuDB.locked = (cmd == "lock")
                Print(TrinketMenuDB.locked and L("LOCKED") or L("UNLOCKED"))
                self:UpdateLockAppearance()
                self:UpdateOptionsText()
            elseif cmd == "border" then
                if arg ~= "" then
                    self:SetBarBorder(arg)
                else
                    -- alone, as before: shows or hides it
                    self:SetBarBorder(BarBorder() == "none" and "normal" or "none")
                end
            elseif cmd == "menuborder" then
                if arg ~= "" then
                    self:SetMenuBorder(arg)
                else
                    -- alone, as before: shows or hides it
                    self:SetMenuBorder(MenuBorder() == "none" and "normal" or "none")
                end
            elseif cmd == "" then
                self:Toggle()
            else
                -- An unknown word used to show/hide the frame, which looked like the command had done that.
                Print(L("UNKNOWN_CMD", cmd))
                Print(L("HELP"))
            end
        end
        -- What a command says always shows, even with chat messages hidden: you asked for it.
        SlashCmdList.FOREVERTRINKETMENU = function(msg)
            chatReply = true
            local ok, err = pcall(SlashCommand, msg)
            chatReply = false
            if not ok then
                error(err, 0)
            end
        end
        Print(L("LOADED"))
    elseif event == "EQUIPMENT_SWAP_FINISHED" then
        self:OnEquipmentSetEquipped(...)
    elseif event == "EQUIPMENT_SETS_CHANGED" then
        self:RefreshProfiles()
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- The last moment secure buttons can be changed before the fight.
        self:PrepareCombatLists()
        self.inFight = true
        self:ApplyBarAlpha()
    elseif event == "PLAYER_REGEN_ENABLED" then
        self.inFight = false
        self:ApplyBarAlpha()
        for _, list in pairs(self.combatLists or {}) do list:Hide() end
        self:PrepareCombatLists()
        -- Leave combat: process pending manual swaps and auto-queue check
        if not self:FlushQueuedSwaps() then self:CheckAutoQueue(true) end
        -- Layout changes made during combat (orientation, shown slots, skin, gear bar) are applied now.
        if self.layoutPending then self:ApplyLayout() end
        if self.visibilityPending then self:ApplyVisibility() end
        if self.slotKeybindsPending then self:ApplySlotKeybinds() end
        if self.window and self.window:IsShown() then
            self:Refresh()
            self:RefreshItemMenu()
        end
    elseif event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP"
        or event == "UNIT_SPELLCAST_INTERRUPTED" then
        local unit = ...
        if unit == "player" and self.queuedSwaps and next(self.queuedSwaps) then self:FlushQueuedSwaps() end
    elseif event == "UPDATE_BINDINGS" then
        if self.window then self:UpdateHotkeys() end
    elseif event == "ACTIONBAR_SLOT_CHANGED" or event == "ACTIONBAR_PAGE_CHANGED" or event == "UPDATE_MACROS" then
        self:ScheduleHotkeyUpdate()
    elseif event == "WORLD_CURSOR_TOOLTIP_UPDATE" or event == "PLAYER_SOFT_INTERACT_CHANGED" then
        self:OnWorldCursor()
    elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_CLOSE" then
        -- A profession window opened or closed: crafting gear goes on (or may come off) right away.
        self.tradeSkillOpen = event == "TRADE_SKILL_SHOW"
        self.focusLearnTries = nil
        if TrinketMenuDB and TrinketMenuDB.craftSwap then self:CheckGather() end
    elseif event == "ZONE_CHANGED_NEW_AREA" or event == "ZONE_CHANGED" then
        if TrinketMenuDB and TrinketMenuDB.mountSwap and IsMounted and IsMounted() then
            self.mountRetry, self.mountTries = true, nil
        end
    elseif event == "MODIFIER_STATE_CHANGED" then
        -- Pressing or releasing Shift over the bar or a list shows or hides the hidden trinkets there. Shift
        -- anywhere else (spells, other addons) changes nothing.
        local key = ...
        if (key == "LSHIFT" or key == "RSHIFT") and TrinketMenuDB then
            self:OpenListUnderMouse() -- "only with Shift": Shift pressed over a bar button
            local toggled = self.toggledWhileShift
            if not (IsShiftKeyDown and IsShiftKeyDown()) then self.toggledWhileShift = nil end
            local changed = self:ShiftShowsHidden() ~= (self.hiddenShown or false)
            if ((changed and next(TrinketMenuDB.hiddenTrinkets or {})) or (toggled and next(toggled)))
                and ((self.itemMenu and self.itemMenu:IsShown()) or (self.pinned and self.pinned:IsShown())) then
                self:RefreshItemMenu()
            end
        end
    elseif event == "SPELL_UPDATE_COOLDOWN" or event == "BAG_UPDATE_COOLDOWN" then
        if self.window and self.window:IsShown() then
            self:UpdateCooldowns()
        end
    else
        -- BAG_UPDATE, PLAYER_EQUIPMENT_CHANGED, GET_ITEM_INFO_RECEIVED
        if event == "GET_ITEM_INFO_RECEIVED" then self:ClearGatherCache() end
        self.craftOwned = nil -- bags or gear changed: which crafting gear you carry is worked out again
        if self.window and event == "PLAYER_EQUIPMENT_CHANGED" then self:ScheduleHotkeyUpdate() end -- the item on a bar
        self:ScheduleBagRefresh()
    end
end)

-- Bags, gear and item data changes come in bursts (a bag addon or the auction house can load hundreds of items in
-- a second, each one firing GET_ITEM_INFO_RECEIVED): the bar and the open lists are redone once for the whole
-- burst, a moment later, instead of once per event.
function addon:ScheduleBagRefresh()
    if self.bagRefreshQueued then return end
    if not (C_Timer and C_Timer.After) then return self:BagRefresh() end
    self.bagRefreshQueued = true
    C_Timer.After(0.1, function() addon:BagRefresh() end)
end

function addon:BagRefresh()
    self.bagRefreshQueued = nil
    if self.window then
        self:CheckOwnsTrinket()
        self:ScheduleGearUpdate()
        self:UpdateQueueIndicators() -- the new item's picture
    end
    if self.window and self.window:IsShown() then
        self:Refresh()
        self:RefreshItemMenu()
    end
end

-- Entry in Blizzard's AddOn compartment menu (declared in the .toc with AddonCompartmentFunc), like the minimap
-- button: left-click shows/hides the bar, right-click opens the options.
function ForeverTrinketMenu_OnAddonCompartmentClick(_, mouseButton)
    if not TrinketMenuDB then return end
    if mouseButton == "RightButton" then
        addon:OpenOptions()
    elseif addon.Toggle then
        addon:Toggle()
    end
end

-- Opens the options window (does nothing when it is already open).
function addon:OpenOptions()
    if not (self.options and self.options:IsShown()) then self:ToggleOptions() end
end

-- A page in the game's Options > AddOns, so the options can always be found (minimap button hidden, bar locked
-- or hidden): it opens our own window and can bring the minimap button and the bar back.
function addon:RegisterSettingsPanel()
    if self.settingsPanel then return end
    local panel = CreateFrame("Frame")
    panel.name = "Forever Trinket Menu"
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
    title:SetText("Forever Trinket Menu")
    local text = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    text:SetWidth(560)
    text:SetJustifyH("LEFT")
    local function NewButton(previous, onClick)
        local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        button:SetSize(220, 26)
        if previous then
            button:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -8)
        else
            button:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -16)
        end
        button:SetScript("OnClick", onClick)
        return button
    end
    local openButton = NewButton(nil, function()
        -- close the game's options first: our window would open under them
        if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then
            HideUIPanel(SettingsPanel)
        elseif InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() and HideUIPanel then
            HideUIPanel(InterfaceOptionsFrame)
        end
        addon:OpenOptions()
    end)
    local Refresh
    local minimapButton = NewButton(openButton, function()
        addon:SetHideMinimap(false)
        Refresh()
    end)
    local barButton = NewButton(minimapButton, function()
        if TrinketMenuDB.hidden then addon:Toggle() end
        if TrinketMenuDB.locked then
            TrinketMenuDB.locked = false
            Print(L("UNLOCKED"))
            addon:UpdateLockAppearance()
            addon:UpdateOptionsText()
        end
    end)
    Refresh = function()
        text:SetText(L("SETTINGS_PANEL_TEXT"))
        openButton:SetText(L("SETTINGS_OPEN"))
        minimapButton:SetText(L("SETTINGS_MINIMAP"))
        minimapButton:SetEnabled(TrinketMenuDB.hideMinimapButton == true)
        barButton:SetText(L("SETTINGS_BAR"))
    end
    panel.Refresh = Refresh
    -- a new frame already counts as shown, so the first OnShow never comes: fill it now, hide it, and
    -- refresh it every time the game shows it (language and minimap state may have changed)
    Refresh()
    panel:Hide()
    panel:SetScript("OnShow", Refresh)
    local ok = false
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        ok = pcall(function()
            local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
            Settings.RegisterAddOnCategory(category)
        end)
    end
    if not ok and InterfaceOptions_AddCategory then
        ok = pcall(InterfaceOptions_AddCategory, panel)
    end
    self.settingsPanel = panel
end

-- CludesUI: hand the addon to CludesUI's Trinket Menu options page.
if CludesUI then CludesUI._TrinketMenu = addon end
