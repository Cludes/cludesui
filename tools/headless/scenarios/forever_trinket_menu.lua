-- Trinket Menu in CludesUI (CludesUIForeverTrinkets + the Trinket Menu page,
-- Forever): the addon is loaded and handed to CludesUI; building the page
-- puts its settings window inside the page; with the page closed,
-- /trinketmenu opens it again as a window of its own.
local CUI = rawget(_G, "CludesUI")
local TM = CUI._TrinketMenu
if not TM then
    OUT:write("== no Trinket Menu on this client (standalone on: " .. tostring(CUI._TrinketMenuStandalone) .. ")\n")
    return
end
OUT:write("== loaded, slash command " .. tostring(SlashCmdList.FOREVERTRINKETMENU ~= nil) .. "\n")
OUT:write("== bar skin " .. tostring(TrinketMenuDB.skin) .. ", set once " .. tostring(TrinketMenuDB.cuiFlatSkin) .. string.char(10))
OUT:write(("== fresh setup: minimap button hidden %s, chat quiet %s\n"):format(tostring(TrinketMenuDB.hideMinimapButton), tostring(TrinketMenuDB.hideChat)))
local host = CreateFrame("Frame", nil, UIParent)
host:SetSize(700, 900)
host:Show()
local height = _G._CUI_BuildForeverTrinketsPage("Trinkets", host, -10)
local frame = TM.options
OUT:write(("== page built, height %d, window inside the page %s, shown %s, close button hidden %s\n"):format(height or -1, tostring(frame and frame:GetParent() == host), tostring(frame and frame:IsShown()), tostring(frame.closeButton ~= nil and not frame.closeButton:IsShown())))
host:Hide()
SlashCmdList.FOREVERTRINKETMENU("options")
OUT:write(("== page closed, /trinketmenu options: window on UIParent %s, shown %s, close button back %s\n"):format(tostring(frame:GetParent() == UIParent), tostring(frame:IsShown()), tostring(frame.closeButton ~= nil and frame.closeButton:IsShown())))
TM.options:Hide()
host:Show()
_G._CUI_BuildForeverTrinketsPage("Trinkets", host, -10)
host:Hide()
TM:OpenOptions()
OUT:write(("== page closed again, minimap open: window on UIParent %s, shown %s" .. string.char(10)):format(tostring(TM.options:GetParent() == UIParent), tostring(TM.options:IsShown())))

-- The CludesUI look in the page: house panel, no title, no "also try" buttons,
-- the open tab marked; switching tabs keeps the window pinned in the page.
TM.options:Hide()
host:Show()
_G._CUI_BuildForeverTrinketsPage("Trinkets", host, -10)
local o = TM.options
local skinned = 0
local function Count(w, d)
    if d > 8 then return end
    for _, c in ipairs({ w:GetChildren() }) do
        if c._cuiSkinned then skinned = skinned + 1 end
        Count(c, d + 1)
    end
end
Count(o, 0)
OUT:write(("== look: house panel %s, title hidden %s, also-try hidden %s, %d controls restyled, open tab %s marked %s" .. string.char(10)):format(
    tostring(o._cuiPanel), tostring(o.title and not o.title:IsShown()), tostring(TrinketMenuDB.hideOmniCCButton),
    skinned, tostring(o.currentTab), tostring(o.tabs[o.currentTab] and o.tabs[o.currentTab]._cuiBar and o.tabs[o.currentTab]._cuiBar:IsShown())))
TM:ShowOptionsTab("alerts")
local _, rel = o:GetPoint(1)
OUT:write(("== switched to %s: still pinned in the page %s, its tab marked %s" .. string.char(10)):format(
    tostring(o.currentTab), tostring(rel ~= nil and rel ~= host and rel:GetParent() == host), tostring(o.tabs.alerts and o.tabs.alerts._cuiBar and o.tabs.alerts._cuiBar:IsShown())))
local lock = rawget(_G, "ForeverTrinketMenuOptLock")
OUT:write(("== checkbox in the page: %dx%d px (rows are 24 px)" .. string.char(10)):format(lock and lock:GetWidth() or -1, lock and lock:GetHeight() or -1))
