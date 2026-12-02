if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
-------------------------------------------------------------------------------
--  CUI_ForeverEssentials_Trinkets_Options.lua
--  Forever Tools > Trinket Menu (CludesUIForeverTrinkets). Its own settings
--  window, with all
--  its tabs, is shown inside this page; /trinketmenu options and its minimap
--  button still open it as a window of its own when this page is closed.
-------------------------------------------------------------------------------
local EMBED_H = 596

-- Puts the settings window back as a free window (when it is opened by its
-- slash command or minimap button while this page is closed).
local function Release(frame)
    frame:SetParent(UIParent)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame._cuiEmbedded = nil
    if frame.closeButton then frame.closeButton:Show() end
end

-- While parked in a closed page the window still counts as shown, so both
-- ways of opening it (the toggle, and the minimap button's open) first take
-- it back as a hidden free window; they then show it as usual.
local wrapped = false
local function WrapToggle(TM)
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

    _, height = W:DualRow(hostFrame, cursorY, {
        type = "label",
        text = "Quick trinket swapping, a combat queue and auto-rotation. Every setting is below; /trinketmenu options also opens them.",
    }, { type = "label", text = "" })
    cursorY = cursorY - height

    WrapToggle(TM)
    if not TM.options then
        TM:ToggleOptions() -- builds the window (and shows it)
    end
    local frame = TM.options
    frame:SetParent(hostFrame)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", hostFrame, "TOPLEFT", 10, cursorY - 6)
    frame:SetFrameStrata(hostFrame:GetFrameStrata())
    frame:SetFrameLevel(hostFrame:GetFrameLevel() + 10)
    frame:SetMovable(false)
    frame._cuiEmbedded = true
    -- Inside the page its own close button would only leave the page empty.
    if frame.closeButton then frame.closeButton:Hide() end
    frame:Show()
    cursorY = cursorY - EMBED_H - 16
    return math.abs(cursorY)
end
