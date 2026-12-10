if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_TrackingReminder.lua  (WoW Forever only)
--  Tracking Reminder: a row of icons for the tracking you know but have not
--  turned on (Find Treasure, the hunter tracks, Druid Track Humanoids, Sense
--  Undead, Sense Demons, and Find Herbs / Find Minerals unless turned off).
--  Click an icon to cast it. Forever can track several things at once, so
--  each one missing gets its own icon. Right-click one you never use to hide
--  it (the options page shows them all again).
--
--  The icons are secure spell buttons. They are laid out only out of
--  combat, and a state driver hides the row in combat, so nothing protected
--  changes while fighting. What is on comes from the minimap's tracking list
--  (C_Minimap.GetTrackingInfo); a spell missing from that list is checked
--  on the player's buffs instead.
-------------------------------------------------------------------------------
local _, module = ...

local DEFAULTS = { enabled = false, iconSize = 32, gathering = true }
local F =
    module.Feature("trackingReminder", DEFAULTS, { point = "CENTER", relPoint = "CENTER", x = 260, y = 170 })
local Get, Enabled = F.Get, F.Enabled

-- Spell IDs checked against the Forever spell table (wago.tools SpellName,
-- build 1.60.1.70888).
local SPELLS = {
    2481, -- Find Treasure (Dwarf)
    1494,
    19883,
    19884,
    19885,
    19880,
    19878,
    19882,
    19879, -- Hunter tracks
    5225, -- Track Humanoids (Druid, Cat Form only)
    5502, -- Sense Undead (Paladin)
    5500, -- Sense Demons (Warlock)
}
local GATHERING = { 2383, 2580 } -- Find Herbs, Find Minerals
local CAT_ONLY = { [5225] = true }
local CAT_FORM = 1 -- GetShapeshiftFormID() in Cat Form

local GAP = 4
local holderFrame
local buttons = {}
local dirty = true

local function Known(spellID)
    if C_SpellBook and C_SpellBook.IsSpellKnown then return C_SpellBook.IsSpellKnown(spellID) end
    return IsSpellKnown and IsSpellKnown(spellID) or false
end

-- [spellID] = true for each tracking that is on, and whether the list was read.
local function ActiveTracking()
    local on, listed = {}, {}
    local count = C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetNumTrackingTypes() or 0
    for index = 1, count do
        -- A table on newer clients; name, texture, active, category, nested, spellID on older ones.
        local info, _, active, _, _, legacyID = C_Minimap.GetTrackingInfo(index)
        local spellID, isActive
        if type(info) == "table" then
            spellID, isActive = info.spellID, info.active
        else
            spellID, isActive = legacyID, active
        end
        if spellID then
            listed[spellID] = true
            if isActive then on[spellID] = true end
        end
    end
    return on, listed
end

local function HasBuff(spellID)
    local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spellID)
    return ok and aura ~= nil
end

-- The spells to remind about now, in list order.
local function Missing()
    local on, listed = ActiveTracking()
    local inCat = GetShapeshiftFormID and GetShapeshiftFormID() == CAT_FORM
    local hidden = F.Read().hidden or {}
    local result = {}
    local function Consider(spellID)
        if not Known(spellID) or on[spellID] or hidden[spellID] then return end
        if CAT_ONLY[spellID] and not inCat then return end
        if not listed[spellID] and HasBuff(spellID) then return end
        result[#result + 1] = spellID
    end
    for _, spellID in ipairs(SPELLS) do
        Consider(spellID)
    end
    if Get("gathering") then
        for _, spellID in ipairs(GATHERING) do
            Consider(spellID)
        end
    end
    return result
end

local function Build()
    if holderFrame then return holderFrame end
    holderFrame = CreateFrame("Frame", "CludesUITrackingReminder", UIParent)
    holderFrame:SetSize(Get("iconSize"), Get("iconSize"))
    RegisterStateDriver(holderFrame, "visibility", "[combat] hide; show")
    return holderFrame
end

local function Button(index)
    local button = buttons[index]
    if button then return button end
    button = CreateFrame("Button", nil, holderFrame, "SecureActionButtonTemplate")
    button:RegisterForClicks("LeftButtonUp", "LeftButtonDown")
    button:SetAttribute("type", "spell")
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local border = button:CreateTexture(nil, "BACKGROUND")
    border:SetPoint("TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", 1, -1)
    border:SetColorTexture(0, 0, 0, 1)
    button:SetScript("OnEnter", function(self)
        if not self.spellID then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetSpellByID(self.spellID)
        GameTooltip:AddLine(CUI.L("Click to turn this tracking on."), 0.6, 0.8, 1)
        GameTooltip:AddLine(CUI.L("Right-click to stop reminding you of it."), 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Right-click hides this tracking. Only left clicks reach the secure
    -- action (RegisterForClicks), so a right-click never casts; the row is
    -- hidden in combat, and the layout waits for combat to end anyway.
    button:SetScript("OnMouseUp", function(self, mouseButton)
        if mouseButton ~= "RightButton" or not self.spellID then return end
        local cfg = F.Cfg()
        cfg.hidden = cfg.hidden or {}
        cfg.hidden[self.spellID] = true
        GameTooltip:Hide()
        module.TrackingRefresh()
    end)
    buttons[index] = button
    return button
end

-- Lays the row out again. Out of combat only: the buttons are secure.
local function Refresh()
    if not holderFrame then return end
    if InCombatLockdown() then
        dirty = true
        return
    end
    dirty = false
    local size = Get("iconSize")
    local entries = Enabled() and Missing() or {}
    for index, spellID in ipairs(entries) do
        local button = Button(index)
        button.spellID = spellID
        button:SetAttribute("spell", spellID)
        button.icon:SetTexture(C_Spell.GetSpellTexture(spellID))
        button:SetSize(size, size)
        button:ClearAllPoints()
        button:SetPoint("LEFT", holderFrame, "LEFT", (index - 1) * (size + GAP), 0)
        button:Show()
    end
    for index = #entries + 1, #buttons do
        buttons[index]:Hide()
        buttons[index].spellID = nil
    end
    holderFrame:SetSize(math.max(1, #entries) * (size + GAP) - GAP, size)
end
module.TrackingRefresh = Refresh

-- Options page: how many are hidden, and showing them all again.
local function HiddenCount()
    local count = 0
    for _ in pairs(F.Read().hidden or {}) do
        count = count + 1
    end
    return count
end

local function ShowAll()
    F.Cfg().hidden = nil
    Refresh()
end

local eventFrame = CreateFrame("Frame")
local EVENTS = {
    "MINIMAP_UPDATE_TRACKING",
    "SPELLS_CHANGED",
    "UPDATE_SHAPESHIFT_FORM",
    "PLAYER_REGEN_ENABLED",
    "PLAYER_ENTERING_WORLD",
}
local queued
eventFrame:SetScript("OnEvent", function(_, evt)
    if evt == "PLAYER_REGEN_ENABLED" and not dirty then return end
    -- Aura and spell events come in bursts: one layout once they settle.
    if queued then return end
    queued = true
    C_Timer.After(0.3, function()
        queued = nil
        Refresh()
    end)
end)

local function Apply()
    if Enabled() then
        Build()
        for _, event in ipairs(EVENTS) do
            eventFrame:RegisterEvent(event)
        end
        eventFrame:RegisterUnitEvent("UNIT_AURA", "player")
        if not CUI._unlockActive and not InCombatLockdown() then F.Place(holderFrame) end
    else
        eventFrame:UnregisterAllEvents()
    end
    Refresh()
end

-- Entry points for the options page.
CUI._TrackingReminder = {
    Get = Get,
    Read = F.Read,
    Cfg = F.Cfg,
    Apply = Apply,
    HiddenCount = HiddenCount,
    ShowAll = ShowAll,
}

F.Start(Apply, {
    key = "CUI_TrackingReminder",
    label = "Tracking Reminder",
    order = 735,
    frame = function(build)
        if build then Build() end
        return holderFrame
    end,
    size = function()
        local size = Get("iconSize")
        return size * 3 + GAP * 2, size
    end,
    noAnchorTarget = true,
    noSizeMatchTarget = true,
})
