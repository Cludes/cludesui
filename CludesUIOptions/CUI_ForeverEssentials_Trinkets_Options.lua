if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
-------------------------------------------------------------------------------
--  CUI_ForeverEssentials_Trinkets_Options.lua
--  Forever Tools > Trinket Menu (CludesUIForeverTrinkets). Every setting is a
--  CludesUI row: toggles, button rows, sliders and buttons, in sections. Each
--  row works the Trinket Menu's own control behind the scenes (its window is
--  built but stays hidden), so a setting does exactly what it does there.
--  Only the editors that are lists of items (the trinket order, saved queues
--  and the gear bar's slots) open Trinket Menu's own window, in the CludesUI
--  look. /trinketmenu options and its minimap button still open that window.
-------------------------------------------------------------------------------
local Kit = CUI.Kit

-------------------------------------------------------------------------------
--  Text: the Trinket Menu's own strings, in its chosen language
-------------------------------------------------------------------------------
local function Lang()
    local lang = TrinketMenuDB and TrinketMenuDB.language
    local all = rawget(_G, "TrinketMenuLocales")
    if not lang or lang == "auto" or not (all and all[lang]) then
        lang = (GetLocale() or "enUS"):sub(1, 2) == "es" and "es" or "en"
    end
    return lang
end

local function TL(key)
    local all = rawget(_G, "TrinketMenuLocales")
    if not all then return key end
    local mine = all[Lang()] or all.en
    return (mine and mine[key]) or (all.en and all.en[key]) or key
end

local SMALL = {
    a = true, an = true, ["and"] = true, as = true, at = true, but = true, by = true, ["for"] = true,
    from = true, ["in"] = true, ["of"] = true, on = true, ["or"] = true, the = true, to = true, with = true,
}

-- A label from the Trinket Menu's text: its notes in brackets and anything
-- from a colon on (Columns: 4) dropped, Title Case in English.
local function Label(text)
    text = tostring(text or ""):gsub("%s*%b()", ""):gsub("%s*:.*$", "")
    if Lang() ~= "en" then return text end
    local first = true
    return (text:gsub("(%S+)", function(word)
        local lower = word:lower()
        local out = word
        if first or not SMALL[lower] then
            out = word:sub(1, 1):upper() .. word:sub(2)
        else
            out = lower
        end
        first = false
        return out
    end))
end

local function Sentence(text)
    text = tostring(text or ""):gsub("%s+$", "")
    if text ~= "" and not text:find("[%.!?]$") then text = text .. "." end
    return text
end

local function Tip(control)
    local keys = control and control.ftmTip
    return keys and keys[2] and Sentence(TL(keys[2])) or nil
end

local function Refresh() CUI:RefreshPage() end
local function Rebuild() CUI:RefreshPage(true) end

-------------------------------------------------------------------------------
--  Rows made from the Trinket Menu's controls
-------------------------------------------------------------------------------
local function Empty() return { type = "label", text = "" } end

local function CheckLabel(check)
    local title = check.ftmTip and check.ftmTip[1]
    return Label(title and TL(title) or (check.text and check.text:GetText()))
end

-- needs: the Trinket Menu check this one depends on (it grays out while that
-- one is off), named in the grayed row's tooltip.
local function Check(check, needs)
    if not check then return Empty() end
    local function On() return check:GetChecked() and true or false end
    return {
        type = "toggle",
        text = CheckLabel(check),
        disabledTooltip = needs and function() return CUI.DisabledTooltip(CheckLabel(needs)) end or nil,
        rawTooltip = needs and true or nil,
        tooltip = Tip(check),
        getValue = On,
        setValue = function(val)
            if On() ~= (val and true or false) then check:Click() end
            Refresh()
        end,
        disabled = function() return not check:IsEnabled() end,
    }
end

-- A choice row's buttons from left to right: the first is pinned to the
-- panel, each next one to the one before it.
local function InOrder(buttons)
    local after, first = {}, nil
    for key, button in pairs(buttons) do
        local _, relative = button:GetPoint(1)
        local previous
        for otherKey, other in pairs(buttons) do
            if other == relative then previous = otherKey end
        end
        if previous ~= nil then after[previous] = key else first = key end
    end
    local order, key, guard = {}, first, 0
    while key ~= nil and guard < 20 do
        order[#order + 1] = key
        key, guard = after[key], guard + 1
    end
    -- Numbers (columns, the Argent Dawn slot) read smallest first.
    local numbers = #order > 0
    for _, k in ipairs(order) do numbers = numbers and type(k) == "number" end
    if numbers then table.sort(order) end
    return order
end

-- The chosen button of a row has white text (the Trinket Menu's SetChoice).
local function Chosen(button)
    local text = button.GetFontString and button:GetFontString()
    if not text then return false end
    local r, g, b = text:GetTextColor()
    return (r or 0) > 0.99 and (g or 0) > 0.99 and (b or 0) > 0.99
end

local function Choice(label, buttons, tipKey)
    if not (label and buttons) then return Empty() end
    local order = InOrder(buttons)
    local values = {}
    for _, key in ipairs(order) do values[key] = buttons[key]:GetText() or tostring(key) end
    local anyButton = buttons[order[1]]
    return {
        type = #order <= 3 and "segmented" or "dropdown",
        text = Label(label:GetText()),
        tooltip = (tipKey and Sentence(TL(tipKey))) or Tip(anyButton),
        values = values,
        order = order,
        getValue = function()
            for _, key in ipairs(order) do
                if Chosen(buttons[key]) then return key end
            end
        end,
        setValue = function(key)
            if buttons[key] then buttons[key]:Click() end
            Refresh()
        end,
    }
end

local function Slider(text, tipKey, low, high, step, get, set, disabled)
    return {
        type = "slider",
        text = text,
        tooltip = tipKey and Sentence(TL(tipKey)) or nil,
        min = low,
        max = high,
        step = step,
        getValue = get,
        setValue = function(val)
            set(val)
            Refresh()
        end,
        disabled = disabled,
    }
end

local function Button(text, buttonText, tipText, onClick)
    return {
        type = "labeledButton",
        text = text,
        buttonText = buttonText,
        width = 140,
        tooltip = tipText,
        onClick = onClick,
    }
end

-- The editors that are lists of items stay in the Trinket Menu's window.
local function OpenWindow(tab)
    local TM = CUI._TrinketMenu
    if not TM then return end
    if not (TM.options and TM.options:IsShown()) then TM:OpenOptions() end
    if TM.options then TM:ShowOptionsTab(tab) end
end

-------------------------------------------------------------------------------
--  Trinket Menu's own window (slash command, minimap button, list editors):
--  the CludesUI look, as before
-------------------------------------------------------------------------------
local function WSkin()
    local ns = CUI._ModuleNS and CUI._ModuleNS["CludesUIBlizzardSkin"]
    return ns and ns.WSkin
end

-- Its checkboxes are the game's 32 px template on 24 px rows: the frame
-- shrinks to 26 px about the same center so the flat box fits the row.
local CHECK = 26
local function FitCheck(check)
    local w = check:GetWidth() or 0
    if w <= CHECK or check:GetNumPoints() ~= 1 then return end
    local shift = (w - CHECK) / 2
    local point, relative, relPoint, x, y = check:GetPoint(1)
    if type(point) ~= "string" then return end
    local dx = point:find("LEFT") and shift or point:find("RIGHT") and -shift or 0
    local dy = point:find("TOP") and -shift or point:find("BOTTOM") and shift or 0
    check:SetSize(CHECK, CHECK)
    check:ClearAllPoints()
    check:SetPoint(point, relative, relPoint, (x or 0) + dx, (y or 0) + dy)
end

local function Restyle(frame)
    if not frame._cuiPanel then
        frame._cuiPanel = true
        if frame.SetBackdrop then frame:SetBackdrop(nil) end
        Kit.Panel(frame)
    end
    local WS = WSkin()
    if not WS then return end
    local function Walk(widget, depth)
        if depth > 8 or not widget.GetChildren then return end
        for _, child in ipairs({ widget:GetChildren() }) do
            if not (child.IsForbidden and child:IsForbidden()) then
                local kind = child.GetObjectType and child:GetObjectType()
                if kind == "CheckButton" and WS.Checkbox then
                    if not child._cuiSkinned then
                        child._cuiSkinned = true
                        FitCheck(child)
                        WS.Checkbox(child, { borderInset = 4 })
                    end
                elseif kind == "EditBox" and WS.EditBox then
                    if not child._cuiSkinned then child._cuiSkinned = true; WS.EditBox(child) end
                elseif kind == "Button" and child.Left and child.Middle and child.Right and WS.Button then
                    if not child._cuiSkinned then child._cuiSkinned = true; WS.Button(child) end
                end
                if kind == "Frame" and child.SetBackdrop and child.GetBackdrop and child:GetBackdrop() and not child._cuiPanel then
                    child._cuiPanel = true
                    child:SetBackdrop(nil)
                    Kit.Panel(child)
                end
                Walk(child, depth + 1)
            end
        end
    end
    Walk(frame, 0)
end

local function MarkTabs(frame)
    if not frame.tabs then return end
    local r, g, b = Kit.Accent()
    for key, tab in pairs(frame.tabs) do
        if not tab._cuiBar then
            tab._cuiBar = tab:CreateTexture(nil, "OVERLAY", nil, 7)
            tab._cuiBar:SetHeight(2)
            tab._cuiBar:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 1, 1)
            tab._cuiBar:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -1, 1)
        end
        local on = frame.currentTab == key
        tab._cuiBar:SetColorTexture(r, g, b, 1)
        tab._cuiBar:SetShown(on)
        if tab.UnlockHighlight then tab:UnlockHighlight() end
        local text = tab.GetFontString and tab:GetFontString()
        if text then
            if on then text:SetTextColor(1, 1, 1) else text:SetTextColor(0.64, 0.68, 0.71) end
        end
    end
end

local wrapped = false
local function Wrap(TM)
    if wrapped then return end
    wrapped = true
    local showTab = TM.ShowOptionsTab
    if type(showTab) == "function" then
        TM.ShowOptionsTab = function(self, ...)
            local results = { showTab(self, ...) }
            if self.options then
                Restyle(self.options)
                MarkTabs(self.options)
            end
            return unpack(results)
        end
    end
end

-------------------------------------------------------------------------------
--  The page
-------------------------------------------------------------------------------
local page = { rows = {} } -- the last build's row settings, for the headless test

function _G._CUI_BuildForeverTrinketsPage(_, parent, yOffset)
    local W = CUI.Widgets
    local cursorY = yOffset
    local _, height
    CUI:ClearContentHeader()
    wipe(page.rows)

    local function Header(text)
        _, height = W:Spacer(parent, cursorY, cursorY == yOffset and 0 or 20)
        cursorY = cursorY - height
        _, height = W:SectionHeader(parent, tostring(text):upper(), cursorY)
        cursorY = cursorY - height
    end
    local function Row(left, right)
        left, right = left or Empty(), right or Empty()
        page.rows[#page.rows + 1] = left
        page.rows[#page.rows + 1] = right
        _, height = W:DualRow(parent, cursorY, left, right)
        cursorY = cursorY - height
    end

    local TM = CUI._TrinketMenu
    if not TM then
        Header("Trinket Menu")
        local why = CUI._TrinketMenuStandalone
                and "The standalone Forever Trinket Menu addon is enabled, so the copy built into CludesUI is off. Turn the standalone one off in the AddOns list and reload to use it here."
            or "Trinket Menu is not loaded. Turn on CludesUI Trinket Menu in the AddOns list and reload."
        Row({ type = "label", text = why })
        return math.abs(cursorY)
    end

    Wrap(TM)
    -- Its window holds the controls the rows work; it is built once and stays
    -- hidden unless opened by its slash command, minimap button or an editor.
    if not TM.options then
        TM:ToggleOptions()
        if TM.options then TM.options:Hide() end
    end
    local o = TM.options
    if not o then return math.abs(cursorY) end
    TM:UpdateOptionsText()
    local DB = TrinketMenuDB

    Header(TL("HEAD_BEHAVIOR"))
    Row(Check(o.lock), Check(o.charPositions))
    Row(Check(o.mountSwapGeneral), Check(o.mountNoPvP))
    Row(Check(o.mountNoInstance), Check(o.rideSwap))
    Row(Check(o.mountBiome), Check(o.hideMinimap))
    if o.mountText and (o.mountText:GetText() or "") ~= "" then
        Row({ type = "label", text = Sentence(o.mountText:GetText()) })
    end
    Row(Check(o.gatherSwap), Check(o.gatherNearby))
    Row(Check(o.craftSwap), Check(o.dawnSwap))
    Row(
        o.dawnChoice and Button(Label(TL("OPT_DAWN_CHOICE")), o.dawnChoice:GetText(), Sentence(TL("OPT_DAWN_CHOICE_DESC")), function()
            o.dawnChoice:Click()
            Rebuild()
        end),
        o.dawnSlotButtons and Choice({ GetText = function() return TL("OPT_DAWN_SLOT") end }, o.dawnSlotButtons, "OPT_DAWN_SLOT_DESC")
    )
    Row(Choice(o.langLabel, o.langButtons))

    Header(TL("HEAD_ALERT"))
    Row(Check(o.notify), Check(o.muteSound))
    Row(
        { type = "label", text = TL("OPT_SOUND"):format(TM:GetReadySoundName()) },
        Button("Change Sound", "Next Sound", Sentence(TL("OPT_SOUND_DESC")), function()
            o.soundNext:Click()
            Rebuild()
        end)
    )
    Row(Button("Play Sound", o.soundTest:GetText(), Sentence(TL("OPT_SOUND_DESC")), function() o.soundTest:Click() end), Check(o.hideChat))

    Header(TL("HEAD_SOON"))
    Row(
        Check(o.warnSoon),
        Slider("Seconds Before", "OPT_SOON_DESC", 5, 120, 5, function() return tonumber(DB.warnSeconds) or 30 end,
            function(val) TM:SetWarnSeconds(val) end, function() return not o.warnSoon:GetChecked() end)
    )

    Header(TL("HEAD_ENEMIES"))
    Row(Check(o.enemyTrinkets), Button("Test on Target", o.enemyTest:GetText(), Sentence(TL("OPT_ENEMIES_TEST_DESC")), function() o.enemyTest:Click() end))

    Header(TL("HEAD_BAR"))
    Row(Check(o.slot1), Check(o.slot2))
    Row(Check(o.horizontal), Check(o.hideCooldownText))
    Row(Check(o.showKeybinds), Check(o.slotKeybinds))
    Row(Check(o.gearBar), Button("Gear Bar Slots", o.gearSlots:GetText(), Sentence(TL("BTN_GEAR_SLOTS_DESC")), function()
        OpenWindow("bar")
        TM:ToggleGearSlotPicker()
    end))
    Row(Choice(o.combatShowLabel, o.combatShowButtons, "OPT_COMBAT_SHOW_DESC"))

    Header(TL("HEAD_LOOK"))
    Row(
        Slider("Bar Scale", nil, 70, 150, 10, function() return math.floor((tonumber(DB.scale) or 1) * 100 + 0.5) end, function(val)
            DB.scale = math.floor(val / 10 + 0.5) / 10
            TM:ApplyScale()
            TM:UpdateOptionsText()
        end),
        Slider("Number Size", "OPT_TEXT_DESC", TM.TEXT_SIZE_MIN or 50, TM.TEXT_SIZE_MAX or 200, 10,
            function() return tonumber(DB.textSize) or 100 end, function(val)
                -- Set here rather than through its SetTextSize, which says so in chat at every step.
                val = math.floor(val / 10 + 0.5) * 10
                DB.textSize = val ~= 100 and val or nil
                TM:ApplyTextStyle()
                TM:UpdateOptionsText()
            end)
    )
    Row(
        Slider("Opacity in Combat", "OPT_OPACITY_DESC", 10, 100, 10, function() return TM:BarOpacity(true) end,
            function(val) TM:SetBarOpacity(true, val) end),
        Slider("Opacity out of Combat", "OPT_OPACITY_DESC", 10, 100, 10, function() return TM:BarOpacity(false) end,
            function(val) TM:SetBarOpacity(false, val) end)
    )
    Row(Choice(o.skinLabel, o.skinButtons), Choice(o.barBorderLabel, o.barBorderButtons, "OPT_BAR_BORDER_DESC"))
    Row(Choice(o.textFontLabel, o.textFontButtons, "OPT_TEXT_DESC"), Choice(o.textOutlineLabel, o.textOutlineButtons, "OPT_TEXT_DESC"))
    Row(Choice(o.textColorLabel, o.textColorButtons, "OPT_TEXT_COLOR_DESC"))
    if o.hint and (o.hint:GetText() or "") ~= "" then Row({ type = "label", text = Sentence(o.hint:GetText()) }) end

    Header(TL("HEAD_LIST"))
    Row(Check(o.hover), Check(o.menuOnShift, o.hover))
    Row(Check(o.menuFixed), Check(o.classicClicks))
    Row(Check(o.pinnedList), Check(o.pinnedGear))
    Row(Check(o.hideEquipped), Check(o.shiftHide))
    Row(Check(o.shiftHidden, o.shiftHide), Check(o.hidePerSlot, o.shiftHide))
    Row(Check(o.hideTooltips), Choice(o.listOrderLabel, o.listOrderButtons, "OPT_LIST_ORDER_DESC"))

    Header(TL("HEAD_LIST_LAYOUT"))
    Row(
        Slider("List Size", "OPT_LIST_SCALE_DESC", 50, 200, 10, function() return math.floor(TM:ListScale() * 100 + 0.5) end,
            function(val) TM:SetListScale(val / 100) end),
        Button("Match the Bar", o.listScaleBar:GetText(), Sentence(TL("OPT_LIST_SCALE_DESC")), function()
            TM:SetListScale(nil)
            Refresh()
        end)
    )
    Row(Choice(o.menuBorderLabel, o.menuBorderButtons, "OPT_MENU_BORDER_DESC"), Choice(o.colsLabel, o.colButtons))
    Row(Choice(o.tipLabel, o.tipButtons, "OPT_TIP_POS_DESC"), Choice(o.sideLabel, o.sideButtons))

    Header(TL("TAB_QUEUE"))
    Row(Check(o.autoqueue), Check(o.ringRotation))
    Row(Check(o.holdHand), Check(o.waitEffect))
    Row(
        Check(o.stopOnSwap),
        Slider("Swap Delay", nil, 0, 120, 1, function() return tonumber(DB.swapDelay) or 0 end, function(val)
            -- Set here rather than through its SetSwapDelay, which says so in chat at every step.
            val = math.floor(val + 0.5)
            DB.swapDelay = val > 0 and val or nil
            TM:UpdateOptionsText()
        end)
    )
    Row(
        Button("Trinket Order", "Edit Order", "Opens the list of your trinkets for each slot, in the order the rotation puts them on.", function()
            OpenWindow("queue")
        end),
        Button("Saved Queues", o.btnProfiles:GetText(), Sentence(TL("PROFILES_DESC")), function()
            OpenWindow("queue")
            TM:ToggleProfiles()
        end)
    )
    return math.abs(cursorY)
end

CUI._TrinketMenuPage = page
