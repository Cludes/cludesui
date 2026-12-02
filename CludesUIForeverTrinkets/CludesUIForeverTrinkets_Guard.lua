-------------------------------------------------------------------------------
--  CludesUIForeverTrinkets_Guard.lua  (WoW Forever only)
--  Trinket Menu. This file runs first and decides whether CludesUI's
--  copy loads: never on a blocked or non-Forever client, and never while the
--  standalone Forever Trinket Menu addon is enabled, since both would make
--  the same frames. The files after it return at once when it says skip.
-------------------------------------------------------------------------------
local CUI = CludesUI
local skip = CUI_CLIENT_BLOCKED or not (CUI and CUI.IS_FOREVER)
if not skip and C_AddOns and C_AddOns.GetAddOnEnableState then
    local ok, state = pcall(C_AddOns.GetAddOnEnableState, "ForeverTrinketMenu", UnitName("player"))
    if ok and type(state) == "number" and state > 0 then
        skip = true
        CUI._TrinketMenuStandalone = true
    end
end
CUI_TRINKETS_SKIP = skip and true or false

-- A fresh setup starts quiet: no second minimap button (the Trinket Menu page
-- and the Forever Tools menu open it) and no chat lines but the replies to
-- commands. Both are switches on its own settings; saved settings are kept.
if not skip then
    local THIS_ADDON = "CludesUIForeverTrinkets"
    local seed = CreateFrame("Frame")
    seed:RegisterEvent("ADDON_LOADED")
    seed:SetScript("OnEvent", function(self, _, name)
        if name ~= THIS_ADDON then return end
        self:UnregisterAllEvents()
        if rawget(_G, "TrinketMenuDB") == nil then TrinketMenuDB = { hideMinimapButton = true, hideChat = true } end
        -- The bars start in its Flat skin (square 1 px borders, cropped
        -- icons), the CludesUI look. Done once: a skin picked later is kept.
        if not TrinketMenuDB.cuiFlatSkin then
            TrinketMenuDB.cuiFlatSkin = true
            TrinketMenuDB.skin = "flat"
        end
    end)
end
