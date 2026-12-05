-- Flight Timer: the options preview flies its sample route; the early exit
-- button's tooltip and an early landing that cuts the route at the next stop.
local CUI = rawget(_G, "CludesUI")
local FT = CUI._FlightTimer
if not (FT and FT.CreateSettingsPreview) then
    OUT:write("== no Flight Timer on this client\n")
    return
end
local tips = {}
CUI.ShowWidgetTooltip = function(_, text) tips[#tips + 1] = tostring(text) end
local host = CreateFrame("Frame", nil, UIParent)
host:SetSize(600, 200)
local preview = FT.CreateSettingsPreview(host, 600)
HARNESS_ADVANCE(1)
local bar = preview.bar
OUT:write(("== preview: %d stops on the route, time %s\n"):format(#preview.flight.points, tostring(bar.time:GetText())))
local exit = bar.exit
OUT:write("== early exit button " .. tostring(exit ~= nil) .. "\n")
if not exit then return end
exit:GetScript("OnEnter")(exit)
OUT:write("== early exit tooltip: " .. table.concat(tips, " / ") .. "\n")
exit:GetScript("OnClick")(exit)
OUT:write(("== landed early: %d stops left, button enabled %s\n"):format(#preview.flight.points, tostring(exit:IsEnabled())))
