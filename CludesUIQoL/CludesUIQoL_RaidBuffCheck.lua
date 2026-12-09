if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not CUI or CUI.IS_FOREVER then return end
-------------------------------------------------------------------------------
--  CludesUIQoL_RaidBuffCheck.lua -- Raid Buff Check, part of Raid Tools
--
--  A window listing each group member's flask, food, augment rune, vantus rune
--  and missing raid buffs (QoL > Raid Tools > RAID BUFF CHECK, off by default).
--  Opens from the Buff Check button (any group member: it only reads auras)
--  and, if wanted, on every ready check while the player leads or assists.
--  Settings live in the Raid Tools profile slice;
--  RaidTools' Apply calls ns.BuffCheckSync, so nothing listens while it is off.
--
--  Out of combat only. Flask and raid buff IDs are non-secret and looked up by
--  ID. Food has no fixed ID and needs an index scan, which errors under the
--  12.1 aura restriction, so food reads as unknown there, and so do augment
--  and vantus runes while their IDs are secret. Durability, weapon oils and
--  healthstones of other players are not readable without addon comms. The
--  window hides when combat starts.
-------------------------------------------------------------------------------
local _, mod = ...

local IsSecret, PlainString = CUI.IsSecret, CUI.PlainString
local RT = mod.RT

local WELL_FED_ICON = 136000
local EATING_ICON = 133950
local AURA_SCAN_LIMIT = 255
local EXPIRE_SOON = 600 -- under 10 minutes left shows the time instead of a check
local TICK = 15 -- countdown repaint interval while one shows
local TEX_YES = "Interface\\RaidFrame\\ReadyCheck-Ready"
local TEX_NO = "Interface\\RaidFrame\\ReadyCheck-NotReady"
-- SEASON UPDATE: the season's augment rune and Vantus Rune items (header icons).
local RUNE_ITEM = 259085 -- header icons come from items: the buff spells have no cached texture
local VANTUS_ITEM = 272195 -- Vantus Rune: Tides

-- Buff IDs: the shared lists AuraBuff Reminders reads too. Older augment runes
-- count as missing. Raid buffs: only those whose class is in the group are checked.
local PREP = CUI.RAID_PREP_IDS
local FLASK_BUFF_IDS = PREP.flask
local RUNE_IDS, OLD_RUNE_IDS = PREP.rune, PREP.oldRune
local VANTUS_IDS = PREP.vantus
local RAID_BUFFS = PREP.raidBuffs

local PAD, TITLE_H, HEAD_H = 8, RT.TOPBAR_H, 20
local ROW_H, NAME_W, CELL_W, ICON = 18, 110, 24, 14
local BUFF_SLOTS, BUFF_STEP = 6, 16
local CELLS = 4 -- flask, food, rune, vantus
local RUNE_COL, VANTUS_COL = 3, 4
local BLOCK_GAP = 12
local ROWS_PER_BLOCK = 20
local TOTAL_ROWS = 3 -- Missing, Expiring soon, Unknown
local MIN_W = 400 -- fits the note line; the checkbox row can widen it
local NOTE_H = 16
local CB_H = 22 -- checkbox row between the totals and the note

local eventFrame = CreateFrame("Frame")
local widget
local rows, heads = {}, {}
local units = {} -- display order
local isMember = {} -- [unit] = true for listed group members
local states = {} -- [unit] = last computed state, reused
local shownUnits = {} -- units drawn, in order
local Render -- defined with the refresh code below

-- Column geometry. The rune and vantus columns drop out while their Require
-- box is off; SetColumns recomputes this and bumps colsKey, and every row,
-- header and totals row re-places itself once per change (Place*).
local colShown, colX = { true, true, true, true }, {}
local buffsX, blockW
local colsKey = 0

local function ShowColumns(runeShown, vantusShown)
    if buffsX and colShown[RUNE_COL] == runeShown and colShown[VANTUS_COL] == vantusShown then return end
    colShown[RUNE_COL], colShown[VANTUS_COL] = runeShown, vantusShown
    local posX = NAME_W
    for key = 1, CELLS do
        colX[key] = posX
        if colShown[key] then posX = posX + CELL_W end
    end
    buffsX = posX + 4
    blockW = buffsX + BUFF_SLOTS * BUFF_STEP + 2
    colsKey = colsKey + 1
end
ShowColumns(true, false)
local providers = {} -- [classToken] = true for connected members
local dirty, flushPending, rosterDirty = {}, false, false
local runeReadable, vantusReadable -- every ID of the list is non-secret on this client; set on first open

local function CDB() return mod.RaidToolsProfile and mod.RaidToolsProfile() end

local function Enabled()
    local cfg = CDB()
    return cfg and cfg.buffCheck == true
end

local function OpenOnReady()
    local cfg = CDB()
    return cfg and cfg.buffCheckOnReady ~= false
end

-- Default on: shows only the players who are not fully buffed.
local function OnlyMissing()
    local cfg = CDB()
    return not cfg or cfg.buffCheckOnlyMissing ~= false
end

-- Default on: a missing augment rune makes a player not fully buffed.
local function RuneRequired()
    local cfg = CDB()
    return not cfg or cfg.buffCheckRuneRequired ~= false
end

-- Default off: a missing vantus rune makes a player not fully buffed.
local function VantusRequired()
    local cfg = CDB()
    return cfg and cfg.buffCheckVantusRequired == true or false
end

local function Restricted() return CUI.AuraKit.AurasRestricted() end

local function Msg(text) CUI.Print(CUI.COLOR_CODES.BRAND .. "CludesUI:|r " .. text) end

-- On-screen text in the QoL font; Raid Tools' ApplyFonts keeps it current.
local function Text(parent, size, red, green, blue)
    return RT.Text(widget, parent, size, red, green, blue)
end

-------------------------------------------------------------------------------
--  Aura lookups
-------------------------------------------------------------------------------
local function AllAurasReadable(ids)
    local should = C_Secrets and C_Secrets.ShouldSpellAuraBeSecret
    if not should then return true end
    for index = 1, #ids do
        local success, secret = pcall(should, ids[index])
        if not success or IsSecret(secret) or secret ~= false then return false end
    end
    return true
end

-- What a present aura reads as: its expiration time, or true when that is
-- secret or the aura never expires.
local function Present(aura)
    local exp = aura.expirationTime
    if exp == nil or IsSecret(exp) or exp == 0 then return true end
    return exp
end

-- Non-nil means the aura is there, even when its fields are secret.
local function FindID(unitToken, spellID)
    local success, aura = pcall(C_UnitAuras.GetUnitAuraBySpellID, unitToken, spellID)
    if success and aura ~= nil then return Present(aura) end
end

-- State values: true or an expiration time = has it, false = verified
-- missing, nil = cannot tell, "eating" = food channel up.
local function ListState(unitToken, ids, readable, restricted)
    for index = 1, #ids do
        local val = FindID(unitToken, ids[index])
        if val then return val end
    end
    if restricted and not readable then return nil end
    return false
end

-- Seconds left when under EXPIRE_SOON, else nil.
local function SoonLeft(val, now)
    if type(val) ~= "number" then return nil end
    local remaining = val - now
    if remaining < EXPIRE_SOON then return math.max(0, remaining) end
end

local function MinutesText(remaining) return CUI.Lf("%dm", math.ceil(remaining / 60)) end

-- "eating" while the food channel is up.
local function FoodState(unitToken, restricted)
    if restricted then return nil end
    local sawReadable, eating = false, false
    for index = 1, AURA_SCAN_LIMIT do
        local success, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unitToken, index, "HELPFUL")
        if not success then return nil end
        if not aura then break end
        local ic = aura.icon
        if ic ~= nil and not IsSecret(ic) then
            sawReadable = true
            if ic == WELL_FED_ICON then return Present(aura) end
            -- Eating only counts when no stat buff is up: refreshing one shows both.
            if ic == EATING_ICON then eating = true end
        end
    end
    if eating then return "eating" end
    if not sawReadable then return nil end
    return false
end

-------------------------------------------------------------------------------
--  Window
-------------------------------------------------------------------------------
local function SetCell(cell, status, now)
    if status == nil then
        cell.tex:Hide()
        cell.q:SetText("?")
        cell.q:SetTextColor(0.6, 0.6, 0.6)
        cell.q:Show()
        return
    end
    local remaining = SoonLeft(status, now)
    if remaining then
        cell.tex:Hide()
        cell.q:SetText(MinutesText(remaining))
        cell.q:SetTextColor(1, 0.8, 0.2)
        cell.q:Show()
        return
    end
    cell.q:Hide()
    if status == "eating" then
        cell.tex:SetTexture(EATING_ICON)
        cell.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    else
        cell.tex:SetTexture(status and TEX_YES or TEX_NO)
        cell.tex:SetTexCoord(0, 1, 0, 1)
    end
    cell.tex:Show()
end

local function MakeCell(parent)
    local cell = CreateFrame("Frame", nil, parent)
    cell:SetSize(CELL_W, ROW_H)
    cell.tex = cell:CreateTexture(nil, "ARTWORK")
    cell.tex:SetSize(ICON, ICON)
    cell.tex:SetPoint("CENTER")
    cell.q = Text(cell, 11, 0.6, 0.6, 0.6)
    cell.q:SetPoint("CENTER")
    cell.q:SetText("?")
    return cell
end

local function MakeRow(index)
    local region = CreateFrame("Frame", nil, widget.table)
    region:SetHeight(ROW_H)
    if index % 2 == 0 then
        local stripe = region:CreateTexture(nil, "BACKGROUND")
        stripe:SetColorTexture(1, 1, 1, 0.03)
        stripe:SetAllPoints(region)
    end
    -- A member's name: a font family, which draws the scripts the font lacks
    region.name = RT.NameText(widget, region, 11, 1, 1, 1)
    region.name:SetPoint("LEFT", region, "LEFT", 4, 0)
    region.name:SetWidth(NAME_W - 6)
    region.name:SetJustifyH("LEFT")
    region.name:SetWordWrap(false)
    region.flask = MakeCell(region)
    region.food = MakeCell(region)
    region.rune = MakeCell(region)
    region.vantus = MakeCell(region)
    region.cells = { region.flask, region.food, region.rune, region.vantus }
    region.buffs = {}
    for jdx = 1, BUFF_SLOTS do
        local tex = region:CreateTexture(nil, "ARTWORK")
        tex:SetSize(ICON, ICON)
        tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        region.buffs[jdx] = tex
    end
    region.buffsOk = region:CreateTexture(nil, "ARTWORK")
    region.buffsOk:SetSize(ICON, ICON)
    region.buffsOk:SetTexture(TEX_YES)
    region.buffsQ = Text(region, 11, 0.6, 0.6, 0.6)
    region.buffsQ:SetPoint("LEFT", region.buffsOk, "LEFT", 0, 0)
    region.buffsQ:SetText("?")
    rows[index] = region
    return region
end

local function PlaceRow(region)
    if region._colsKey == colsKey then return end
    region._colsKey = colsKey
    region:SetWidth(blockW)
    for key = 1, CELLS do
        local cell = region.cells[key]
        cell:ClearAllPoints()
        cell:SetPoint("LEFT", region, "LEFT", colX[key], 0)
        cell:SetShown(colShown[key])
    end
    for jdx = 1, BUFF_SLOTS do
        region.buffs[jdx]:ClearAllPoints()
        region.buffs[jdx]:SetPoint("LEFT", region, "LEFT", buffsX + (jdx - 1) * BUFF_STEP, 0)
    end
    region.buffsOk:ClearAllPoints()
    region.buffsOk:SetPoint("LEFT", region, "LEFT", buffsX, 0)
end

local function PlaceHeader(hgt)
    if hgt._colsKey == colsKey then return end
    hgt._colsKey = colsKey
    hgt:SetWidth(blockW)
    for key = 1, CELLS do
        local hit = hgt.icons[key]
        hit:ClearAllPoints()
        hit:SetPoint("LEFT", hgt, "LEFT", colX[key], 0)
        hit:SetShown(colShown[key])
    end
    hgt.buffsLabel:ClearAllPoints()
    hgt.buffsLabel:SetPoint("LEFT", hgt, "LEFT", buffsX, 0)
end

local function PlaceTotals(tr)
    if tr._colsKey == colsKey then return end
    tr._colsKey = colsKey
    tr:SetWidth(blockW)
    for key = 1, CELLS do
        local fontStr = tr.counts[key]
        fontStr:ClearAllPoints()
        fontStr:SetPoint("CENTER", tr, "LEFT", colX[key] + CELL_W / 2, 0)
        fontStr:SetShown(colShown[key])
    end
    tr.counts[CELLS + 1]:ClearAllPoints()
    tr.counts[CELLS + 1]:SetPoint("CENTER", tr, "LEFT", buffsX + ICON / 2, 0)
end

local function MakeHeader(b)
    local hgt = CreateFrame("Frame", nil, widget.table)
    hgt:SetHeight(HEAD_H)
    hgt.icons = {}
    local function MakeIcon(texture, tipText)
        local hit = CreateFrame("Frame", nil, hgt)
        hit:SetSize(CELL_W, HEAD_H)
        hgt.icons[#hgt.icons + 1] = hit
        local tex = hit:CreateTexture(nil, "ARTWORK")
        tex:SetSize(ICON + 2, ICON + 2)
        tex:SetPoint("CENTER")
        tex:SetTexture(texture)
        tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        hit:EnableMouse(true)
        hit:SetScript("OnEnter", function(self) CUI.ShowWidgetTooltip(self, tipText) end)
        hit:SetScript("OnLeave", function() CUI.HideWidgetTooltip() end)
    end
    MakeIcon(C_Spell.GetSpellTexture(FLASK_BUFF_IDS[1]), CUI.L("Flask"))
    MakeIcon(WELL_FED_ICON, CUI.L("Food"))
    MakeIcon(C_Item.GetItemIconByID(RUNE_ITEM), CUI.L("Augment Rune"))
    MakeIcon(C_Item.GetItemIconByID(VANTUS_ITEM), CUI.L("Vantus Rune"))
    hgt.buffsLabel = Text(hgt, 11, 0.8, 0.8, 0.8)
    hgt.buffsLabel:SetText(CUI.L("Raid Buffs"))
    heads[b] = hgt
    return hgt
end

-- The window's events follow the window; READY_CHECK follows the option.
local function Listen(isShown)
    eventFrame:UnregisterAllEvents()
    if Enabled() and OpenOnReady() then eventFrame:RegisterEvent("READY_CHECK") end
    if isShown then
        eventFrame:RegisterEvent("UNIT_AURA")
        eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
        eventFrame:RegisterEvent("UNIT_CONNECTION")
        eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
    end
end

-- Kept as a TOPLEFT offset: the height (and width) change with the roster and
-- the filter, and the top-left corner must stay put while they do.
local function SavePosition()
    local cfg = CDB()
    if not cfg then return end
    local left, top = widget:GetLeft(), widget:GetTop()
    if not (left and top) then return end
    local posX, posY = left, top - UIParent:GetTop()
    widget:ClearAllPoints()
    widget:SetPoint("TOPLEFT", UIParent, "TOPLEFT", posX, posY)
    cfg.buffCheckPos = { point = "TOPLEFT", relPoint = "TOPLEFT", x = posX, y = posY }
end

local function StopWake()
    if widget._wake then widget._wake:Cancel() end
    widget._wake, widget._wakeAt = nil, nil
end

local function Build()
    if widget then return end
    widget = CreateFrame("Frame", "CludesUIRaidBuffCheck", UIParent)
    widget:SetFrameStrata("MEDIUM")
    widget:SetClampedToScreen(true)
    widget:SetMovable(true)
    widget:EnableMouse(true)
    widget:RegisterForDrag("LeftButton")
    widget:SetScript("OnDragStart", widget.StartMoving)
    widget:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition()
    end)
    widget:Hide()
    widget:SetScript("OnHide", function()
        Listen(false)
        StopWake()
    end)
    RT.AddFontOwner(widget)
    RT.SkinPanelBg(widget)
    RT.SkinPanelBorder(widget)

    local title = Text(widget, 12, 1, 1, 1)
    title:SetPoint("LEFT", widget, "TOPLEFT", PAD, -TITLE_H / 2)
    title:SetText(CUI.L("Raid Buff Check"))

    local close = CreateFrame("Button", nil, widget)
    close:SetSize(14, 14)
    close:SetPoint("RIGHT", widget, "TOPRIGHT", -6, -TITLE_H / 2)
    RT.SkinButtonChrome(close)
    local cfs = Text(close, 12, 1, 1, 1)
    cfs:SetPoint("CENTER", close, "CENTER", 0, 1)
    cfs:SetText("x")
    cfs:SetAlpha(0.7)
    close:SetScript("OnEnter", function() cfs:SetAlpha(1) end)
    close:SetScript("OnLeave", function() cfs:SetAlpha(0.7) end)
    close:SetScript("OnClick", function() widget:Hide() end)

    -- Checkbox row above the note, left to right; each label is part of its
    -- box's hit rect.
    local accR, accG, accB = CUI.GetAccentColor()
    local function MakeCheckbox(text, onClick)
        local btn = CreateFrame("Button", nil, widget)
        btn:SetSize(14, 14)
        local box = btn:CreateTexture(nil, "BACKGROUND")
        box:SetColorTexture(0.08, 0.08, 0.08, 0.92)
        box:SetAllPoints(btn)
        CUI.MakeBorder(btn, 0.35, 0.35, 0.35, 1)
        btn.check = btn:CreateTexture(nil, "ARTWORK")
        btn.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        btn.check:SetPoint("CENTER")
        btn.check:SetSize(16, 16)
        btn.check:SetVertexColor(accR, accG, accB)
        btn.label = Text(widget, 11, 0.85, 0.85, 0.85)
        btn.label:SetPoint("LEFT", btn, "RIGHT", 6, 0)
        btn.label:SetText(text)
        btn:SetHitRectInsets(0, -(btn.label:GetStringWidth() + 6), 0, 0)
        btn:SetScript("OnClick", onClick)
        return btn
    end
    widget.onlyBox = MakeCheckbox(CUI.L("Hide Fully Buffed"), function()
        local cfg = CDB()
        if not cfg then return end
        cfg.buffCheckOnlyMissing = not OnlyMissing()
        Render()
    end)
    widget.runeBox = MakeCheckbox(CUI.L("Require Augment Rune"), function()
        local cfg = CDB()
        if not cfg then return end
        cfg.buffCheckRuneRequired = not RuneRequired()
        Render()
    end)
    widget.vantusBox = MakeCheckbox(CUI.L("Require Vantus Rune"), function()
        local cfg = CDB()
        if not cfg then return end
        cfg.buffCheckVantusRequired = not VantusRequired()
        Render()
    end)
    widget.boxes = { widget.onlyBox, widget.runeBox, widget.vantusBox }
    widget.onlyBox:SetPoint("BOTTOMLEFT", widget, "BOTTOMLEFT", PAD + 4, NOTE_H + (CB_H - 14) / 2)
    widget.runeBox:SetPoint("LEFT", widget.onlyBox.label, "RIGHT", 16, 0)
    widget.vantusBox:SetPoint("LEFT", widget.runeBox.label, "RIGHT", 16, 0)

    widget.empty = Text(widget, 11, 0.4, 0.9, 0.4)
    widget.empty:SetPoint("TOPLEFT", widget, "TOPLEFT", PAD + 4, -TITLE_H - 6)
    widget.empty:SetText(CUI.L("Everyone is fully buffed."))
    widget.empty:Hide()

    -- The table (column headers, player rows, totals) in one container, so
    -- "everyone fully buffed" hides it in one go.
    widget.table = CreateFrame("Frame", nil, widget)
    widget.table:SetAllPoints(widget)

    -- Totals under the first block: one count per column, aligned with its cells.
    -- Render places them; a row of zeros is hidden.
    local labels = { CUI.L("Missing"), CUI.L("Expiring soon"), CUI.L("Unknown") }
    widget.totals = {}
    for t = 1, TOTAL_ROWS do
        local tr = CreateFrame("Frame", nil, widget.table)
        tr:SetHeight(ROW_H)
        local labelFS = Text(tr, 11, 0.85, 0.85, 0.85)
        labelFS:SetPoint("LEFT", tr, "LEFT", 4, 0)
        labelFS:SetText(labels[t])
        tr.counts = {}
        for key = 1, CELLS + 1 do
            tr.counts[key] = Text(tr, 11, 1, 1, 1)
        end
        widget.totals[t] = tr
    end
    widget.sep = widget.table:CreateTexture(nil, "ARTWORK")
    widget.sep:SetColorTexture(1, 1, 1, 0.15)
    widget.sep:SetHeight(1)
    widget.note = Text(widget, 10, 0.6, 0.6, 0.6)
    widget.note:SetPoint("BOTTOMLEFT", widget, "BOTTOMLEFT", PAD, 4)

    local place = CDB() and CDB().buffCheckPos
    if place and place.point == "TOPLEFT" then
        widget:SetPoint("TOPLEFT", UIParent, "TOPLEFT", place.x or 0, place.y or 0)
    else
        widget:SetPoint("TOPLEFT", UIParent, "TOPLEFT", UIParent:GetWidth() / 2 - MIN_W / 2, -150)
    end
end

-------------------------------------------------------------------------------
--  Roster and refresh: a state per unit, then Render draws the shown subset
-------------------------------------------------------------------------------
local function UnitClassToken(unitToken)
    local _, classTok = UnitClass(unitToken)
    return PlainString(classTok)
end

-- Alphabetical by name; a secret name sorts last, by unit token.
local sortName = {}
local function SortByName(a, b)
    local na, nb = sortName[a], sortName[b]
    if na ~= nb then
        if not na then return false end
        if not nb then return true end
        return na < nb
    end
    return a < b
end

local function CollectUnits()
    wipe(units)
    wipe(providers)
    wipe(isMember)
    if IsInRaid() then
        for index = 1, GetNumGroupMembers() do
            local u = "raid" .. index
            if UnitExists(u) then units[#units + 1] = u end
        end
    else
        units[1] = "player"
        for index = 1, GetNumSubgroupMembers() do
            local u = "party" .. index
            if UnitExists(u) then units[#units + 1] = u end
        end
    end
    wipe(sortName)
    for index = 1, #units do
        local u = units[index]
        local name = PlainString(UnitName(u))
        if name then sortName[u] = strlower(name) end
    end
    table.sort(units, SortByName)
    for index = 1, #units do
        local u = units[index]
        isMember[u] = true
        local cls = UnitIsConnected(u) and UnitClassToken(u)
        if cls then providers[cls] = true end
    end
end

local function ComputeState(unitToken, restricted)
    local cfg = states[unitToken]
    if not cfg then
        cfg = { icons = {} }
        states[unitToken] = cfg
    end
    local online = UnitIsConnected(unitToken)
    local dead = UnitIsDeadOrGhost(unitToken)
    local visible = UnitIsVisible(unitToken)
    if IsSecret(online) then online = true end
    if IsSecret(dead) then dead = false end
    if IsSecret(visible) then visible = true end
    cfg.online = online
    cfg.missing = 0
    cfg.buffsExp = nil
    local icons = cfg.icons
    if not online or dead or not visible then
        cfg.flask, cfg.food, cfg.rune, cfg.vantus = nil, nil, nil, nil
        for jdx = #icons, 1, -1 do
            icons[jdx] = nil
        end
        return
    end
    cfg.flask = ListState(unitToken, FLASK_BUFF_IDS, true, false)
    cfg.food = FoodState(unitToken, restricted)
    cfg.rune = ListState(unitToken, RUNE_IDS, runeReadable, restricted)
    if not cfg.rune and ListState(unitToken, OLD_RUNE_IDS, true, false) then cfg.rune = false end
    cfg.vantus = ListState(unitToken, VANTUS_IDS, vantusReadable, restricted)
    local num = 0
    for _, buff in ipairs(RAID_BUFFS) do
        if providers[buff.class] then
            local has
            local ids = buff.buffIDs
            for key = 1, #ids do
                has = FindID(unitToken, ids[key])
                if has then break end
            end
            if not has then
                num = num + 1
                icons[num] = buff.castSpell
            elseif type(has) == "number" and (not cfg.buffsExp or has < cfg.buffsExp) then
                cfg.buffsExp = has
            end
        end
    end
    for jdx = #icons, num + 1, -1 do
        icons[jdx] = nil
    end
    cfg.missing = num
end

-- Missing, unknown (nil) and running out count; eating does not.
local function NotFullyBuffed(cfg, now, runeRequired, vantusRequired)
    if runeRequired and (not cfg.rune or SoonLeft(cfg.rune, now)) then return true end
    if vantusRequired and (not cfg.vantus or SoonLeft(cfg.vantus, now)) then return true end
    return not cfg.flask
        or not cfg.food
        or cfg.missing > 0
        or SoonLeft(cfg.flask, now)
        or SoonLeft(cfg.food, now)
        or SoonLeft(cfg.buffsExp, now)
end

local function PaintRow(region, unitToken, now)
    local cfg = states[unitToken]
    region.name:SetText(UnitName(unitToken))
    local cls = UnitClassToken(unitToken)
    local cc = cls and CUI.GetClassColor(cls)
    if cc and cfg.online then
        region.name:SetTextColor(cc.r, cc.g, cc.b)
    else
        region.name:SetTextColor(0.5, 0.5, 0.5)
    end
    SetCell(region.flask, cfg.flask, now)
    SetCell(region.food, cfg.food, now)
    SetCell(region.rune, cfg.rune, now)
    SetCell(region.vantus, cfg.vantus, now)
    local icons = cfg.icons
    for jdx = 1, BUFF_SLOTS do
        local spellID = icons[jdx]
        if spellID then
            region.buffs[jdx]:SetTexture(C_Spell.GetSpellTexture(spellID))
            region.buffs[jdx]:Show()
        else
            region.buffs[jdx]:Hide()
        end
    end
    -- flask is nil only for a row that was not read at all (offline, dead, out of range).
    local remaining = cfg.missing == 0 and SoonLeft(cfg.buffsExp, now)
    region.buffsOk:SetShown(cfg.flask ~= nil and cfg.missing == 0 and not remaining)
    if cfg.flask == nil then
        region.buffsQ:SetText("?")
        region.buffsQ:SetTextColor(0.6, 0.6, 0.6)
        region.buffsQ:Show()
    elseif remaining then
        region.buffsQ:SetText(MinutesText(remaining))
        region.buffsQ:SetTextColor(1, 0.8, 0.2)
        region.buffsQ:Show()
    else
        region.buffsQ:Hide()
    end
end

-- Wide enough for the note line and the checkbox row (its labels follow the font).
local function MinWidth()
    local wid = PAD + 4
    for index, box in ipairs(widget.boxes) do
        if index > 1 then wid = wid + 16 end
        wid = wid + 14 + 6 + box.label:GetStringWidth()
    end
    return math.max(MIN_W, wid + PAD)
end

-- n == 0: Render hides the whole table; the empty message takes one row
-- under the title.
local function Layout(num, nTotals)
    if num == 0 then
        widget:SetSize(MinWidth(), TITLE_H + 2 + ROW_H + 6 + CB_H + NOTE_H)
        widget._bgFit()
        return
    end
    local blocks = math.max(1, math.ceil(num / ROWS_PER_BLOCK))
    local perBlock = math.max(1, math.ceil(num / blocks))
    for b = 1, blocks do
        local hgt = heads[b] or MakeHeader(b)
        PlaceHeader(hgt)
        hgt:ClearAllPoints()
        hgt:SetPoint("TOPLEFT", widget, "TOPLEFT", PAD + (b - 1) * (blockW + BLOCK_GAP), -TITLE_H - 2)
        hgt:Show()
    end
    for b = blocks + 1, #heads do
        heads[b]:Hide()
    end
    for index = 1, num do
        local row = rows[index] or MakeRow(index)
        PlaceRow(row)
        local b = math.floor((index - 1) / perBlock)
        local slot = (index - 1) % perBlock
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", heads[b + 1], "BOTTOMLEFT", 0, -slot * ROW_H)
        row:Show()
    end
    for index = num + 1, #rows do
        rows[index]:Hide()
    end
    widget:SetSize(
        math.max(MinWidth(), PAD * 2 + blocks * blockW + (blocks - 1) * BLOCK_GAP),
        TITLE_H + 2 + HEAD_H + perBlock * ROW_H + 6 + nTotals * ROW_H + CB_H + NOTE_H
    )
    widget._bgFit()
end

-- totals[row][column]; columns are flask, food, rune, vantus, raid buffs.
local totals = { {}, {}, {} }

local function Tally(tbl, col, val, now)
    if val == false then
        tbl[1][col] = tbl[1][col] + 1
    elseif val == nil then
        tbl[3][col] = tbl[3][col] + 1
    elseif SoonLeft(val, now) then
        tbl[2][col] = tbl[2][col] + 1
    end
end

-- The next time the drawing changes on its own: a countdown's next step, or a
-- shown buff crossing into its last 10 minutes. One timer, re-armed only for
-- an earlier time.
local wakeAt
local function Wake(val, now)
    if type(val) ~= "number" then return end
    local at = val - EXPIRE_SOON
    if at <= now then at = now + TICK end
    if not wakeAt or at < wakeAt then wakeAt = at end
end

local function OnWake()
    widget._wake, widget._wakeAt = nil, nil
    Render()
end

function Render()
    local filter = OnlyMissing()
    local runeRequired, vantusRequired = RuneRequired(), VantusRequired()
    ShowColumns(runeRequired, vantusRequired)
    local now = GetTime()
    for t = 1, TOTAL_ROWS do
        for key = 1, CELLS + 1 do
            totals[t][key] = 0
        end
    end
    wipe(shownUnits)
    wakeAt = nil
    for index = 1, #units do
        local u = units[index]
        local cfg = states[u]
        if cfg then
            Tally(totals, 1, cfg.flask, now)
            Tally(totals, 2, cfg.food, now)
            Tally(totals, 3, cfg.rune, now)
            Tally(totals, 4, cfg.vantus, now)
            -- Raid buffs: unread row = unknown, a missing buff = missing, else the soonest expiry.
            if cfg.flask == nil then
                totals[3][5] = totals[3][5] + 1
            elseif cfg.missing > 0 then
                totals[1][5] = totals[1][5] + 1
            elseif SoonLeft(cfg.buffsExp, now) then
                totals[2][5] = totals[2][5] + 1
            end
            Wake(cfg.flask, now)
            Wake(cfg.food, now)
            if runeRequired then Wake(cfg.rune, now) end
            if vantusRequired then Wake(cfg.vantus, now) end
            Wake(cfg.buffsExp, now)
            if not filter or NotFullyBuffed(cfg, now, runeRequired, vantusRequired) then
                shownUnits[#shownUnits + 1] = u
            end
        end
    end
    -- Totals rows with a non-zero count, stacked upward from the note line.
    local num = #shownUnits
    local nTotals, top = 0, nil
    for t = TOTAL_ROWS, 1, -1 do
        local tr = widget.totals[t]
        PlaceTotals(tr)
        local any = false
        for key = 1, CELLS + 1 do
            local c = totals[t][key]
            tr.counts[key]:SetText(c)
            if c == 0 then
                tr.counts[key]:SetTextColor(0.3, 0.9, 0.3)
            else
                tr.counts[key]:SetTextColor(1, 0.3, 0.3)
                -- A hidden column's count does not keep its row up.
                if key > CELLS or colShown[key] then any = true end
            end
        end
        tr:SetShown(any)
        if any then
            tr:ClearAllPoints()
            tr:SetPoint("BOTTOMLEFT", widget, "BOTTOMLEFT", PAD, NOTE_H + CB_H + nTotals * ROW_H)
            nTotals = nTotals + 1
            top = tr
        end
    end
    widget.sep:ClearAllPoints()
    if top then
        widget.sep:SetPoint("BOTTOMLEFT", top, "TOPLEFT", 0, 1)
        widget.sep:SetPoint("BOTTOMRIGHT", top, "TOPRIGHT", 0, 1)
    end
    widget.sep:SetShown(top ~= nil)

    Layout(num, nTotals)
    for index = 1, num do
        PaintRow(rows[index], shownUnits[index], now)
    end
    -- Nobody listed (everyone fully buffed): no header and no totals either,
    -- even when a count is non-zero for a column the filter ignores.
    widget.table:SetShown(num > 0)
    widget.empty:SetShown(num == 0)
    widget.onlyBox.check:SetShown(filter)
    widget.runeBox.check:SetShown(runeRequired)
    widget.vantusBox.check:SetShown(vantusRequired)
    if widget._restricted then
        widget.note:SetText(CUI.L("Food and runes cannot be read here (aura restriction). ? = unknown"))
    else
        widget.note:SetText(CUI.L("? = unknown (offline, dead or out of range)"))
    end
    if wakeAt and (not widget._wakeAt or wakeAt < widget._wakeAt) then
        if widget._wake then widget._wake:Cancel() end
        widget._wake = C_Timer.NewTimer(wakeAt - now, OnWake)
        widget._wakeAt = wakeAt
    end
end

local function RebuildRows()
    if not widget or not widget:IsShown() or InCombatLockdown() then return end
    CollectUnits()
    local restricted = Restricted()
    widget._restricted = restricted
    for index = 1, #units do
        ComputeState(units[index], restricted)
    end
    Render()
end

-- Same-burst events end in one pass: a roster or connection change re-reads
-- every member, aura changes only the members they named.
local function Flush()
    flushPending = false
    if not widget or not widget:IsShown() or InCombatLockdown() then
        wipe(dirty)
        rosterDirty = false
        return
    end
    if rosterDirty then
        rosterDirty = false
        wipe(dirty)
        RebuildRows()
        return
    end
    local restricted = Restricted()
    widget._restricted = restricted
    for unitToken in pairs(dirty) do
        if isMember[unitToken] then ComputeState(unitToken, restricted) end
    end
    wipe(dirty)
    Render()
end

local function QueueFlush()
    if not flushPending then
        flushPending = true
        C_Timer.After(0.2, Flush)
    end
end

-------------------------------------------------------------------------------
--  Events
-------------------------------------------------------------------------------
local function OpenWindow()
    if InCombatLockdown() then
        Msg(CUI.L("Raid Buff Check cannot be opened in combat."))
        return
    end
    if runeReadable == nil then
        runeReadable = AllAurasReadable(RUNE_IDS)
        vantusReadable = AllAurasReadable(VANTUS_IDS)
    end
    Build()
    widget:Show()
    Listen(true)
    RebuildRows()
end

-- Called by RaidTools' Apply (login, settings, profile switch).
function mod.BuffCheckSync()
    if not Enabled() and widget then widget:Hide() end
    Listen(widget and widget:IsShown())
end

eventFrame:SetScript("OnEvent", function(_, evt, unitToken)
    if evt == "UNIT_AURA" then
        if not isMember[unitToken] then return end
        dirty[unitToken] = true
        QueueFlush()
    elseif evt == "UNIT_CONNECTION" then
        -- Also who can provide the raid buffs.
        if not isMember[unitToken] then return end
        rosterDirty = true
        QueueFlush()
    elseif evt == "GROUP_ROSTER_UPDATE" then
        if not IsInGroup() then
            widget:Hide()
            return
        end
        rosterDirty = true
        QueueFlush()
    elseif evt == "READY_CHECK" then
        if RT.HasAssist() then OpenWindow() end
    elseif evt == "PLAYER_REGEN_DISABLED" then
        if widget then widget:Hide() end
    end
end)

-- The Buff Check button.
function mod.ToggleBuffCheck()
    if not Enabled() then return end
    if widget and widget:IsShown() then
        widget:Hide()
        return
    end
    OpenWindow()
end
