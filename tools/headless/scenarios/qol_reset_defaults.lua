-- Utilities > Reset: every General page toggle reads as its default again.
-- Unset is on for Auto Repair, Auto Sell Junk, Use Guild Bank Funds, Auto
-- Insert Keystone, Hide Screenshot Status and Low Durability Warning; unset
-- is off for the right click, guild chat cover and map coordinate toggles.
local CUI = rawget(_G, "CludesUI")
C_AddOns.LoadAddOn("CludesUIOptions")
-- Global Settings > Reset CUI Module Settings > Utilities, confirmed.
local function ResetUtilities()
    local found = false
    local show, confirm, reload = CUI.ShowContextMenu, CUI.ShowConfirmPopup, CUI.RequestReload
    CUI.ShowContextMenu = function(_, items)
        for _, item in ipairs(items) do
            if type(item) == "table" and item.text == CUI.L("Utilities") then
                found = true
                item.onClick()
            end
        end
    end
    CUI.ShowConfirmPopup = function(_, options) options.onConfirm() end
    CUI.RequestReload = function(_, _, work) work() end
    CUI._ShowModuleResetMenu(UIParent, function() end)
    CUI.ShowContextMenu, CUI.ShowConfirmPopup, CUI.RequestReload = show, confirm, reload
    return found
end
local defaultOn = {
    "autoRepair",
    "autoSellJunk",
    "autoRepairGuild",
    "autoInsertKeystone",
    "hideScreenshotStatus",
    "repairWarning",
}
local defaultOff = {
    "disableRightClickTarget",
    "disableRightClickTargetAllyCombat",
    "guildChatPrivacy",
    "mapCoords",
}
for _, k in ipairs(defaultOn) do CludesUIDB[k] = false end
for _, k in ipairs(defaultOff) do CludesUIDB[k] = true end
if not ResetUtilities() then
    OUT:write("== no Utilities reset\n")
    return
end
for _, k in ipairs(defaultOn) do
    OUT:write(("== %s on=%s\n"):format(k, tostring(CludesUIDB[k] ~= false)))
end
for _, k in ipairs(defaultOff) do
    OUT:write(("== %s on=%s\n"):format(k, tostring(CludesUIDB[k] == true)))
end
