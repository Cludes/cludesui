if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
-------------------------------------------------------------------------------
--  CUI_ForeverEssentials_Trinkets_Options.lua
--  Forever Tools > Trinket Menu (CludesUIForeverTrinkets). Its own settings
--  window, with all its tabs, is shown inside this page in the CludesUI look:
--  the house panel, flat buttons and checkboxes, an accent bar under the open
--  tab, no title or close button of its own and no "also try" buttons.
--  /trinketmenu options and its minimap button still open it as a window of
--  its own (in the same look) when this page is closed.
-------------------------------------------------------------------------------
local Kit = CUI.Kit
local EMBED_H = 596 -- the tallest tab, until the window says otherwise
local anchor = {} -- where the window sits in the page: under anchor.row

local function WSkin()
    local ns = CUI._ModuleNS and CUI._ModuleNS["CludesUIBlizzardSkin"]
    return ns and ns.WSkin
end

-- Its checkboxes are the game's 32 px template on 24 px rows: the flat box
-- drawn over the whole frame overlapped the rows above and below and crowded
-- the labels. The frame shrinks to 26 px about the same centre, so the box
-- (18 px, inside the border) fits the row with a gap.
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

-- The house look on the window and everything in it (side windows too, which
-- it makes later as children): run again on every tab change, each control is
-- skinned once.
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
            if child ~= frame.closeButton and not (child.IsForbidden and child:IsForbidden()) then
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
                -- Side windows keep their own black backdrop: the house panel instead.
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

-- The open tab: an accent bar under it, its label white, the others grey.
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

-- Under the intro row, from its left edge, so the window lines up with the
-- page's card instead of sitting half outside it. It keeps its own width:
-- some controls are pinned to its right edge.
local function Pin(frame)
    if not (frame._cuiEmbedded and anchor.row) then return end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", anchor.row, "BOTTOMLEFT", 0, -6)
end

-- Puts the settings window back as a free window (when it is opened by its
-- slash command or minimap button while this page is closed).
local function Release(frame)
    frame:SetParent(UIParent)
    frame._cuiEmbedded = nil
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    if frame.closeButton then frame.closeButton:Show() end
    if frame.title then frame.title:Show() end
end

-- While parked in a closed page the window still counts as shown, so both
-- ways of opening it (the toggle, and the minimap button's open) first take
-- it back as a hidden free window; they then show it as usual. A tab change
-- re-pins the window to the screen when its height changes: in the page it
-- goes back to its place, and it is restyled and its tabs marked.
local wrapped = false
local function Wrap(TM)
    if wrapped then return end
    wrapped = true
    local function Free(self)
        local frame = self.options
        if frame and frame._cuiEmbedded and not frame:GetParent():IsVisible() then
            Release(frame)
            frame:Hide()
        end
    end
    for _, name in ipairs({ "ToggleOptions", "OpenOptions" }) do
        local original = TM[name]
        if type(original) == "function" then
            TM[name] = function(self, ...)
                Free(self)
                return original(self, ...)
            end
        end
    end
    local showTab = TM.ShowOptionsTab
    if type(showTab) == "function" then
        TM.ShowOptionsTab = function(self, ...)
            local results = { showTab(self, ...) }
            local frame = self.options
            if frame then
                Pin(frame)
                Restyle(frame)
                MarkTabs(frame)
                if frame._cuiEmbedded and frame.omniccFold then frame.omniccFold:Hide() end
            end
            return unpack(results)
        end
    end
end

local function TallestTab(frame)
    local most = 0
    for _, h in pairs(frame.tabHeights or {}) do
        if type(h) == "number" and h > most then most = h end
    end
    return most > 0 and most or EMBED_H
end

function _G._CUI_BuildForeverTrinketsPage(_, hostFrame, yOffset)
    local W = CUI.Widgets
    local cursorY = yOffset
    local _, height
    CUI:ClearContentHeader()

    _, height = W:SectionHeader(hostFrame, "TRINKET MENU", cursorY)
    cursorY = cursorY - height

    local TM = CUI._TrinketMenu
    if not TM then
        local why = CUI._TrinketMenuStandalone
                and "The standalone Forever Trinket Menu addon is enabled, so the copy built into CludesUI is off. Turn the standalone one off in the AddOns list and reload to use it here."
            or "Trinket Menu is not loaded. Turn on CludesUI Trinket Menu in the AddOns list and reload."
        _, height = W:DualRow(hostFrame, cursorY, { type = "label", text = why }, { type = "label", text = "" })
        cursorY = cursorY - height
        return math.abs(cursorY)
    end

    local row
    row, height = W:DualRow(hostFrame, cursorY, {
        type = "label",
        text = "Quick trinket swapping, a combat queue and auto-rotation.",
    }, { type = "label", text = "" })
    cursorY = cursorY - height

    Wrap(TM)
    if not TM.options then
        TM:ToggleOptions() -- builds the window (and shows it)
    end
    local frame = TM.options
    -- The "also try" buttons for other addons stay folded away here.
    if TM.SetHideOmniCCButton and TrinketMenuDB and not TrinketMenuDB.hideOmniCCButton then
        TM:SetHideOmniCCButton(true, true)
    end
    anchor.row = row
    frame:SetParent(hostFrame)
    frame._cuiEmbedded = true
    Pin(frame)
    frame:SetFrameStrata(hostFrame:GetFrameStrata())
    frame:SetFrameLevel(hostFrame:GetFrameLevel() + 10)
    frame:SetMovable(false)
    -- Inside the page its own close button would only leave the page empty,
    -- and the page header already names it.
    if frame.closeButton then frame.closeButton:Hide() end
    if frame.title then frame.title:Hide() end
    if frame.omniccFold then frame.omniccFold:Hide() end
    Restyle(frame)
    frame:Show()
    MarkTabs(frame)
    cursorY = cursorY - TallestTab(frame) - 16
    return math.abs(cursorY)
end
