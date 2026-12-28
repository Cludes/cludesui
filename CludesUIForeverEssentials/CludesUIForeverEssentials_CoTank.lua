if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_CoTank.lua  (WoW Forever only)
--  Co-Tank Panel: the other tank's health and every debuff on them, in one
--  small movable panel, so a swap is easy to call. Click it to target them.
--
--  Who: a name you pin, else the raid's Main Tank (not you), else the group
--  member with the Tank role. Worked out out of combat; a roster change in a
--  fight waits for it to end (the click target is a secure button).
--
--  How: WoW Forever gives addons no aura data in combat, so the debuff row is
--  Blizzard's aura container on the co-tank, one HARMFUL group; the engine
--  fills it and runs the time left. The health bar and its percent take the
--  engine's own percent value (UnitHealthPercent), never compared in Lua.
-------------------------------------------------------------------------------
local _, module = ...

local DEFAULTS = {
    enabled = false,
    width = 180,
    barHeight = 22,
    iconSize = 28,
    debuffMax = 6,
    timer = true,
    count = true,
    clickTarget = true,
    pinned = "",
    debuffPosition = "below",
}
local F = module.Feature("coTank", DEFAULTS, { point = "CENTER", relPoint = "CENTER", x = -300, y = -140 })
local Get, Enabled = F.Get, F.Enabled

local DEBUFF_CAP = 10
local GAP, BORDER, ICON_CROP, TEXT_MIN = 3, 1, 0.08, 8
local TIME_TEXT_SIZE, COUNT_TEXT_SIZE, BAR_TEXT_SIZE = 0.34, 0.32, 0.5
local DEFAULT_RGB = { 0.2, 0.8, 0.3 }

local AuraKit = CUI.AuraKit
local holder, bar, nameText, pctText, clicker, container
local buttons, regions = {}, setmetatable({}, { __mode = "k" })
local unit -- the co-tank's unit token, nil when there is none
local pending, restyleQueued, failed = false, false, false
local eventFrame = CreateFrame("Frame")

local function Secret(v) return issecretvalue and issecretvalue(v) end
local function Plain(v) return v ~= nil and not Secret(v) end
local function AurasRestricted() return InCombatLockdown() or (AuraKit and AuraKit.AurasRestricted()) or false end
local function Font() return CUI.GetFontPath("essentials") end
local function TextSize(base, ratio) return math.max(TEXT_MIN, math.floor(base * ratio + 0.5)) end

-------------------------------------------------------------------------------
--  Who the co-tank is
-------------------------------------------------------------------------------

local function IsMe(token)
    local same = UnitIsUnit(token, "player")
    return Plain(same) and same == true
end

-- The pinned name without a realm, lower case ("" = none).
local function PinnedName() return (tostring(Get("pinned") or ""):match("^%s*([^%-%s]+)") or ""):lower() end

local function FindCoTank()
    if not IsInGroup() then return nil end
    local raid = IsInRaid()
    local prefix = raid and "raid" or "party"
    local members = {}
    for idx = 1, GetNumGroupMembers() do
        local token = prefix .. idx
        if UnitExists(token) and not IsMe(token) then members[#members + 1] = token end
    end
    local pinned = PinnedName()
    if pinned ~= "" then
        for _, token in ipairs(members) do
            local name = UnitName(token)
            if Plain(name) and name:lower() == pinned then return token end
        end
    end
    if raid then
        for _, token in ipairs(members) do
            local main = GetPartyAssignment("MAINTANK", token)
            if Plain(main) and main then return token end
        end
    end
    for _, token in ipairs(members) do
        local role = UnitGroupRolesAssigned(token)
        if Plain(role) and role == "TANK" then return token end
    end
    return nil
end

-------------------------------------------------------------------------------
--  Debuff icons (dressed as the engine makes them)
-------------------------------------------------------------------------------

local timerOpts
local function TimerOptions()
    if not timerOpts then timerOpts = AuraKit.BuildDurationTextOpts(AuraKit.GetDurationFormatter(false)) end
    -- A fresh copy: the safe setter strips a refused color off what it is given.
    local copy = {}
    for k, v in pairs(timerOpts) do
        copy[k] = v
    end
    return copy
end

-- Size, fonts and which texts show. Only out of the restriction (the buttons
-- are forbidden while auras are secret).
local function StyleAuraButton(button)
    local r = regions[button]
    if not r then return end
    local size = Get("iconSize")
    button:SetSize(size, size)
    CUI.ApplyIconTextFont(r.time, Font(), TextSize(size, TIME_TEXT_SIZE), "essentials")
    CUI.ApplyIconTextFont(r.count, Font(), TextSize(size, COUNT_TEXT_SIZE), "essentials")
    r.time:SetShown(Get("timer") == true)
    r.count:SetShown(Get("count") == true)
    if Get("timer") and not r.timerBound then
        r.timerBound = true
        AuraKit.SetDurationTextSafe(button, r.time, TimerOptions())
    end
end

local function SetupAuraButton(button)
    local ground = button:CreateTexture(nil, "BACKGROUND")
    ground:SetAllPoints()
    ground:SetColorTexture(0, 0, 0, 1)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", BORDER, -BORDER)
    icon:SetPoint("BOTTOMRIGHT", -BORDER, BORDER)
    icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    local swipe = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    swipe:SetAllPoints(icon)
    swipe:SetDrawEdge(false)
    swipe:SetHideCountdownNumbers(true)
    swipe:SetReverse(true)
    local textLayer = CreateFrame("Frame", nil, button)
    textLayer:SetAllPoints()
    textLayer:SetFrameLevel(swipe:GetFrameLevel() + 1)
    local timeText = textLayer:CreateFontString(nil, "OVERLAY")
    timeText:SetPoint("BOTTOM", 0, 2)
    local countText = textLayer:CreateFontString(nil, "OVERLAY")
    countText:SetPoint("TOPRIGHT", -2, -2)
    regions[button] = { time = timeText, count = countText }
    CUI.ApplyIconTextFont(timeText, Font(), TEXT_MIN, "essentials")
    CUI.ApplyIconTextFont(countText, Font(), TEXT_MIN, "essentials")
    button:SetIcon(icon)
    button:SetDurationCooldown(swipe)
    button:SetApplicationCount(countText)
    -- Display only: an aura button takes the mouse by default.
    if button.SetMouseClickEnabled then button:SetMouseClickEnabled(false) end
    if button.SetMouseMotionEnabled then button:SetMouseMotionEnabled(false) end
    buttons[#buttons + 1] = button
    StyleAuraButton(button)
end

local function RestyleButtons()
    if AurasRestricted() then
        restyleQueued = true
        return
    end
    restyleQueued = false
    for i = 1, #buttons do
        StyleAuraButton(buttons[i])
    end
end

-------------------------------------------------------------------------------
--  The panel
-------------------------------------------------------------------------------

-- Where the debuff row sits around the health bar. The row always grows to the
-- right from its top left corner, so each side is just an offset.
local function RowWidth()
    local n = Get("debuffMax")
    if n <= 0 then return 0 end
    return n * Get("iconSize") + (n - 1) * GAP
end

-- Offsets from the panel's top left: bar x, bar y, row x, row y.
local function PartOffsets()
    local width, barHeight, size = Get("width"), Get("barHeight"), Get("iconSize")
    local where = Get("debuffPosition")
    if Get("debuffMax") <= 0 then return 0, 0, 0, 0 end
    if where == "above" then return 0, size + GAP, 0, 0 end
    if where == "left" or where == "right" then
        local tall = math.max(barHeight, size)
        local barY, rowY = (tall - barHeight) / 2, (tall - size) / 2
        if where == "left" then return RowWidth() + GAP, barY, 0, rowY end
        return 0, barY, width + GAP, rowY
    end
    return 0, 0, 0, barHeight + GAP
end

local function PanelSize()
    local width, height = Get("width"), Get("barHeight")
    if Get("debuffMax") <= 0 then return width, height end
    local where = Get("debuffPosition")
    if where == "left" or where == "right" then
        return width + GAP + RowWidth(), math.max(height, Get("iconSize"))
    end
    return width, height + GAP + Get("iconSize")
end

-- Plain frames only, so it can be made at any time (Layout Mode included).
local function Build()
    if holder then return holder end
    holder = CreateFrame("Frame", "CludesUICoTank", UIParent)
    holder:SetSize(PanelSize())
    holder:Hide()
    bar = CreateFrame("StatusBar", nil, holder)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
    bar:SetMinMaxValues(0, 100)
    bar:SetValue(100)
    local back = bar:CreateTexture(nil, "BACKGROUND")
    back:SetPoint("TOPLEFT", -BORDER, BORDER)
    back:SetPoint("BOTTOMRIGHT", BORDER, -BORDER)
    back:SetColorTexture(0, 0, 0, 0.85)
    nameText = bar:CreateFontString(nil, "OVERLAY")
    nameText:SetPoint("LEFT", 5, 0)
    nameText:SetJustifyH("LEFT")
    nameText:SetWordWrap(false)
    pctText = bar:CreateFontString(nil, "OVERLAY")
    pctText:SetPoint("RIGHT", -5, 0)
    pctText:SetJustifyH("RIGHT")
    nameText:SetPoint("RIGHT", pctText, "LEFT", -4, 0)
    return holder
end

-- The click-to-target button (secure, so made and changed out of combat only).
local function Clicker()
    if clicker or InCombatLockdown() then return clicker end
    clicker = CreateFrame("Button", "CludesUICoTankClick", holder, "SecureUnitButtonTemplate")
    clicker:SetAllPoints(bar)
    clicker:RegisterForClicks("AnyUp")
    clicker:SetAttribute("type1", "target")
    return clicker
end

-- Out of combat only: the secure click button sits inside the panel, so the
-- game blocks resizing it in combat. Apply runs again when combat ends.
local function Layout()
    if InCombatLockdown() then
        pending = true
        eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    local width, barHeight = Get("width"), Get("barHeight")
    holder:SetSize(PanelSize())
    bar:ClearAllPoints()
    local barX, barY = PartOffsets()
    bar:SetPoint("TOPLEFT", holder, "TOPLEFT", barX + BORDER, -(barY + BORDER))
    bar:SetSize(width - 2 * BORDER, barHeight - 2 * BORDER)
    local size = TextSize(barHeight, BAR_TEXT_SIZE)
    -- The name is another player's, so it takes a font family.
    CUI.ApplyModuleFontFamily(nameText, nil, size, "essentials")
    CUI.ApplyModuleFont(pctText, nil, size, "essentials")
end

local function BuildContainer()
    if container then return true end
    if failed or AurasRestricted() then return false end
    if C_AddOns and not C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer") then
        pcall(C_AddOns.LoadAddOn, "Blizzard_AuraContainer")
    end
    local ok, err = pcall(function()
        local c = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
        local _, _, rowX, rowY = PartOffsets()
        c:SetPoint("TOPLEFT", holder, "TOPLEFT", rowX, -rowY)
        c:SetSize(1, 1)
        c:AddAuraGroup("debuffs", "HARMFUL", {
            maxFrameCount = DEBUFF_CAP,
            sortMethod = AuraContainerSortMethod and AuraContainerSortMethod.Default or 0,
            initializeFrame = SetupAuraButton,
            layout = { elementSpacing = GAP, lineSpacing = GAP },
        })
        container = c
    end)
    if not ok then
        failed = true
        CUI.Print("|cffff4040" .. CUI.L("The Co-Tank Panel could not be set up:") .. "|r " .. tostring(err))
        return false
    end
    return true
end

local function RefreshName()
    if not unit then
        nameText:SetText(CUI._unlockActive and CUI.L("Co-Tank") or "")
        nameText:SetTextColor(1, 1, 1)
        bar:SetStatusBarColor(DEFAULT_RGB[1], DEFAULT_RGB[2], DEFAULT_RGB[3])
        return
    end
    nameText:SetText(UnitName(unit))
    nameText:SetTextColor(1, 1, 1)
    local _, classFile = UnitClass(unit)
    local color = Plain(classFile) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    if color then
        bar:SetStatusBarColor(color.r, color.g, color.b)
    else
        bar:SetStatusBarColor(DEFAULT_RGB[1], DEFAULT_RGB[2], DEFAULT_RGB[3])
    end
end

local function RefreshHealth()
    if not unit then
        bar:SetValue(100)
        pctText:SetText(CUI._unlockActive and "100%" or "")
        return
    end
    if not UnitExists(unit) then return end
    local dead, online = UnitIsDeadOrGhost(unit), UnitIsConnected(unit)
    if Plain(online) and not online then
        bar:SetValue(0)
        pctText:SetText(CUI.L("Offline"))
        return
    end
    local pct = UnitHealthPercent(unit, true, CurveConstants.ScaleTo100)
    bar:SetValue(pct)
    if Plain(dead) and dead then
        pctText:SetText(CUI.L("Dead"))
    else
        pctText:SetFormattedText("%.0f%%", pct)
    end
end

local function WatchUnit()
    eventFrame:UnregisterEvent("UNIT_HEALTH")
    eventFrame:UnregisterEvent("UNIT_MAXHEALTH")
    eventFrame:UnregisterEvent("UNIT_NAME_UPDATE")
    eventFrame:UnregisterEvent("UNIT_CONNECTION")
    if not unit then return end
    eventFrame:RegisterUnitEvent("UNIT_HEALTH", unit)
    eventFrame:RegisterUnitEvent("UNIT_MAXHEALTH", unit)
    eventFrame:RegisterUnitEvent("UNIT_NAME_UPDATE", unit)
    eventFrame:RegisterUnitEvent("UNIT_CONNECTION", unit)
end

-- Out of combat: who the co-tank is, the panel shown or hidden, the click
-- target and the container's unit.
local function Assign()
    if not holder then return end
    if InCombatLockdown() then
        pending = true
        return
    end
    pending = false
    unit = Enabled() and FindCoTank() or nil
    WatchUnit()
    local button = Get("clickTarget") and Clicker() or clicker
    if button then
        local live = Get("clickTarget") == true and unit ~= nil
        button:SetAttribute("unit", live and unit or nil)
        button:EnableMouse(live)
        button:SetShown(live)
    end
    if container then
        local live = unit ~= nil and Get("debuffMax") > 0
        if live then container:SetUnit(unit) end
        container:SetAuraGroupMaxFrameCount("debuffs", math.max(Get("debuffMax"), 0))
        container:SetEnabled(live)
        container:SetShown(live)
        if live then container:UpdateAllAuras() end
    end
    holder:SetShown(Enabled() and (unit ~= nil or CUI._unlockActive == true))
    RefreshName()
    RefreshHealth()
end

-------------------------------------------------------------------------------
--  Apply and events
-------------------------------------------------------------------------------

local ROSTER_EVENTS = { "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }

local function Apply()
    if not Enabled() and not holder then return end
    if InCombatLockdown() then
        pending = true
        eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    Build()
    if Enabled() then
        for _, event in ipairs(ROSTER_EVENTS) do
            eventFrame:RegisterEvent(event)
        end
        pcall(eventFrame.RegisterEvent, eventFrame, "ADDON_RESTRICTION_STATE_CHANGED")
        Layout()
        if not CUI._unlockActive then F.Place(holder) end
        if not BuildContainer() then pending = true end
        if container then
            container:ClearAllPoints()
            local _, _, rowX, rowY = PartOffsets()
            container:SetPoint("TOPLEFT", holder, "TOPLEFT", rowX, -rowY)
        end
    else
        eventFrame:UnregisterAllEvents()
    end
    Assign()
    RestyleButtons()
end

eventFrame:SetScript("OnEvent", function(_, evt)
    if evt == "UNIT_HEALTH" or evt == "UNIT_MAXHEALTH" or evt == "UNIT_CONNECTION" then
        RefreshHealth()
    elseif evt == "UNIT_NAME_UPDATE" then
        RefreshName()
    elseif evt == "PLAYER_REGEN_ENABLED" or evt == "ADDON_RESTRICTION_STATE_CHANGED" then
        if pending then Apply() end
        if restyleQueued then RestyleButtons() end
        -- A restricted answer can hold for the rest of the frame it was read
        -- in: what is still waiting tries once more a moment later.
        if pending or restyleQueued then
            C_Timer.After(0.2, function()
                if pending then Apply() end
                if restyleQueued then RestyleButtons() end
            end)
        end
    else
        Assign()
    end
end)

if AuraKit and AuraKit.OnRestrictionLift then
    AuraKit.OnRestrictionLift(function()
        if pending then Apply() end
        if restyleQueued then RestyleButtons() end
    end)
end

-- Layout Mode shows the panel with a stand-in name; closing it puts it back.
if CUI.RegisterUnlockModeListener then
    CUI:RegisterUnlockModeListener("CUI_CoTank", function()
        if holder and Enabled() then Assign() end
    end)
end

CUI._CoTank = {
    Get = Get,
    Cfg = F.Cfg,
    Apply = Apply,
    Unit = function() return unit end,
    PinCurrent = function()
        if not unit then return nil end
        local name = UnitName(unit)
        if not Plain(name) then return nil end
        F.Cfg().pinned = name
        return name
    end,
}

F.Start(Apply, {
    key = "CUI_CoTank",
    label = "Co-Tank Panel",
    order = 733,
    frame = function(build)
        if build then
            Build()
            Layout()
        end
        return holder
    end,
    size = PanelSize,
    noAnchorTarget = true,
    noSizeMatchTarget = true,
})
