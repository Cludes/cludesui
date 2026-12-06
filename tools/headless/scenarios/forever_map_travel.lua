-- Map Markers: on the Wetlands map, a left click on a transport pin prints
-- its map pin link in chat, then the one-time hint.
local CUI = rawget(_G, "CludesUI")
local MT = CUI._MapTravel
if not MT then
    OUT:write("== no Map Markers on this client\n")
    return
end
-- The fake client has no world map canvas: the few calls the pin layer makes.
local canvas = CreateFrame("Frame", nil, UIParent)
canvas:SetSize(1000, 700)
WorldMapFrame.ScrollContainer = { Child = canvas }
WorldMapFrame.GetMapID = function() return 1437 end
WorldMapFrame.GetPinFrameLevelsManager = function() return { GetValidFrameLevel = function() return 10 end } end
WorldMapFrame.AddDataProvider = function() end
WorldMapFrame.RemoveDataProvider = function() end
WorldMapFrame:Show()
MapCanvasDataProviderMixin = MapCanvasDataProviderMixin or {}
local addonLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(name) return name == "Blizzard_WorldMap" or addonLoaded(name) end
C_Map.GetMapInfo = function(id) return { mapID = id, name = id == 1437 and "Wetlands" or ("map " .. id), mapType = 3, parentMapID = 1415 } end
C_Map.GetAreaInfo = function() return "Menethil Harbor" end
GetRealZoneText = function(id) return "Instance " .. tostring(id) end
C_Map.CanSetUserWaypointOnMap = function() return true end
MAP_PIN_HYPERLINK = "Map Pin"

local said = {}
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|A.-|a", ""):gsub("|H.-|h", ""):gsub("|h", "")) end
MT.Cfg().enabled = true
MT.Apply()
HARNESS_ADVANCE(0.2)

local pin
for _, child in ipairs({ canvas:GetChildren() }) do
    for _, p in ipairs({ child:GetChildren() }) do
        if p:IsShown() and p.tip and not pin then pin = p end
    end
end
OUT:write("== pin found " .. tostring(pin ~= nil) .. "\n")
if not pin then return end
pin:GetScript("OnMouseUp")(pin, "LeftButton")
pin:GetScript("OnMouseUp")(pin, "LeftButton")
OUT:write("== chat:\n")
for _, line in ipairs(said) do
    OUT:write("  " .. line .. "\n")
end
