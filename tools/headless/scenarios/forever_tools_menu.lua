-- Forever Tools menu (CludesUIForeverEssentials_ToolsMenu.lua): the groups
-- and loaded entries it lists; Shift-click on the minimap button opens it (a
-- plain left click still toggles the settings); picking Weekly Checklist
-- opens that window.
local CUI = rawget(_G, "CludesUI")
local TM = CUI._ToolsMenu
if not TM then
    OUT:write("== no Forever Tools menu on this client\n")
    return
end
for _, group in ipairs(TM.Entries()) do
    local names = {}
    for _, e in ipairs(group[2]) do names[#names + 1] = e[2] end
    OUT:write(("== %s: %s\n"):format(group[1], table.concat(names, ", ")))
end
local opened, toggled = 0, 0
local realShow, realToggle = CUI.ForeverToolsMenu, CUI.Toggle
CUI.ForeverToolsMenu = function() opened = opened + 1 end
CUI.Toggle = function() toggled = toggled + 1 end
IsShiftKeyDown = function() return true end
CUI.LauncherClick("LeftButton", UIParent)
IsShiftKeyDown = function() return false end
CUI.LauncherClick("LeftButton", UIParent)
OUT:write(("== shift-click opened the menu %d, plain click toggled settings %d\n"):format(opened, toggled))
CUI.ForeverToolsMenu, CUI.Toggle = realShow, realToggle
local okMenu, errMenu = pcall(TM.Show, UIParent)
OUT:write("== menu built: " .. tostring(okMenu) .. (okMenu and "" or (" " .. tostring(errMenu))) .. "\n")
TM.Run("CUIWEEKLY")
local w = CUI._WeeklyChecklist and CUI._WeeklyChecklist.Window()
OUT:write("== Weekly Checklist from the menu: shown " .. tostring(w and w:IsShown()) .. "\n")
