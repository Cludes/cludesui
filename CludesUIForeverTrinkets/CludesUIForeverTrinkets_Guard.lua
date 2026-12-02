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
