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
