-- Glimmer (CludesUIForeverEssentials_Glimmer.lua): the soft interact
-- settings held while on and put back when off; a Silverleaf node lit on
-- its nameplate in its skill-up colour with its line; a chest; a corpse off
-- by default; combat releases it; a gathered herb is noted for the map;
-- a shared Tanaris spawn point names its other veins in each pin tooltip.
local CUI = rawget(_G, "CludesUI")
local GL = CUI._Glimmer
OUT:write("== glimmer " .. tostring(GL ~= nil) .. "\n")
if not GL then return end

local cvars = { SoftTargetInteract = "0", SoftTargetInteractOnlyInRange = "1", SoftTargetIconGameObject = "0",
    SoftTargetInteractRange = "10", SoftTargetInteractArc = "0", SoftTargetNameplateInteract = "0" }
GetCVar = function(n) return cvars[n] end
C_CVar.GetCVar = function(n) return cvars[n] end
SetCVar = function(n, v) cvars[n] = tostring(v) return true end
C_CVar.SetCVar = function(n, v) cvars[n] = tostring(v) return true end
local plate = CreateFrame("Frame", "FakeSoftPlate", UIParent)
C_NamePlate.GetNamePlateForUnit = function(u) return u == "softinteract" and plate or nil end
local guid = "GameObject-0-1-2-3-1617-00000ABCDE"
UnitGUID = function(u) return u == "softinteract" and guid or "Player-1-1" end
UnitIsGameObject = function() return true end
UnitIsInInteractRange = function() return true end
SetUnitCursorTexture = function() return false end
GetProfessions = function() return 1 end
GetProfessionInfo = function() return "Herbalism", 0, 30, 300, 0, 0, 182, 0 end
IsInInstance = function() return false end
C_Spell.GetSpellTexture = function() return 136065 end
C_TooltipInfo.GetUnit = function() return { lines = {} } end

local function CV() return ("interact=%s range=%s plate=%s"):format(cvars.SoftTargetInteract, cvars.SoftTargetInteractRange, cvars.SoftTargetNameplateInteract) end
local function FxState(tag)
    local fx, line = GL.Fx()
    local lit = fx ~= nil and fx:IsShown() and fx:GetParent() == plate
    OUT:write(("== %s: lit=%s style=%s color=%s line=%s | %s\n"):format(tag, tostring(lit), tostring(fx and fx.style),
        lit and ("%.2f %.2f %.2f"):format(fx.r, fx.g, fx.b) or "-", tostring(lit and line:IsShown() and line:GetText() or nil), CV()))
end

OUT:write("== before: " .. CV() .. "\n")
GL.Cfg().enabled = true
GL.Apply()
OUT:write("== on: " .. CV() .. "\n")
HARNESS_FIRE_EVENT("PLAYER_SOFT_INTERACT_CHANGED")
FxState("Silverleaf (skill 30 of 1 needed)")
GL.Cfg().skillColors = false
GL.Apply()
HARNESS_FIRE_EVENT("PLAYER_SOFT_INTERACT_CHANGED")
FxState("skill colors off (herb green)")
GL.Cfg().skillColors = nil
guid = "GameObject-0-1-2-3-32-00000ABCDE"
HARNESS_FIRE_EVENT("PLAYER_SOFT_INTERACT_CHANGED")
FxState("Sunken Chest")
GL.Cfg().chest = false
HARNESS_FIRE_EVENT("PLAYER_SOFT_INTERACT_CHANGED")
FxState("chests off")
GL.Cfg().chest = nil
HARNESS_FIRE_EVENT("PLAYER_SOFT_INTERACT_CHANGED")
HARNESS_FIRE_EVENT("PLAYER_REGEN_DISABLED")
FxState("combat")

-- The fake client has no world map canvas: the few calls the pin layer makes.
WorldMapFrame.GetMapID = function() return 1411 end
WorldMapFrame.GetPinFrameLevelsManager = function() return { GetValidFrameLevel = function() return 10 end } end
WorldMapFrame.AddDataProvider = function() end
WorldMapFrame.RemoveDataProvider = function() end
MapCanvasDataProviderMixin = MapCanvasDataProviderMixin or {}
local canvas = CreateFrame("Frame", nil, UIParent)
canvas:SetSize(1000, 700)
WorldMapFrame.ScrollContainer = { Child = canvas }
local addonLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(name) return name == "Blizzard_WorldMap" or addonLoaded(name) end
WorldMapFrame:Show()

-- Gathering: a loot window from the Silverleaf node.
GL.Cfg().gatheredPins = true
GL.Apply()
C_Map.GetBestMapForUnit = function() return 1411 end
C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.4, 0.6 end } end
GetNumLootItems = function() return 1 end
-- The second field is a hidden realm ID since the client obfuscates it.
GetLootSourceInfo = function() return "GameObject-0-x7Qz-2-3-1617-00000FFFFF", 1 end
HARNESS_FIRE_EVENT("LOOT_READY")
local n, entry = 0, nil
for _, e in pairs(GL.Gathered(1411) or {}) do
    n, entry = n + 1, e
end
OUT:write(("== gathered: %d entry id=%s x=%s y=%s count=%s\n"):format(n, tostring(entry and entry.id), tostring(entry and entry.x),
    tostring(entry and entry.y), tostring(entry and entry.count)))

-- Its pin on the world map, and the pin's tooltip (gathered once).
local tipLines = {}
GameTooltip.AddLine = function(_, text) tipLines[#tipLines + 1] = tostring(text) end
GameTooltip.SetText = function(_, text) tipLines[#tipLines + 1] = tostring(text) end
for _, child in ipairs({ canvas:GetChildren() }) do
    for _, pin in ipairs({ child:GetChildren() }) do
        if pin.entry and pin:IsShown() then pin:GetScript("OnEnter")(pin) end
    end
end
OUT:write("== gathered pin tooltip: " .. table.concat(tipLines, " / ") .. "\n")

-- Minimap spots: a Tanaris spawn point recorded as Silver, Gold and Iron.
-- Stand-ins for the spot unpacker (tools/headless/encoding_util.lua), the
-- map's world frame (1000 yards a side) and the player on it.
C_EncodingUtil = dofile("tools/headless/encoding_util.lua")
Enum.CompressionMethod = Enum.CompressionMethod or {}
Enum.CompressionMethod.Deflate = 1
C_Map.GetBestMapForUnit = function() return 1446 end
C_Map.GetWorldPosFromMapPos = function(_, v) return 1, CreateVector2D(v.x * 1000, v.y * 1000) end
C_Map.GetMapWorldSize = function() return 1000, 1000 end
UnitPosition = function() return 376, 454, 0, 1 end
C_Minimap.GetViewRadius = function() return 30 end
GetProfessions = function() return nil, nil, nil, nil, nil end
GL.Cfg().myProfessions = false
GL.Cfg().minimapIcons = true
HARNESS_FIRE_EVENT("PLAYER_REGEN_ENABLED")
GL.Apply()
local tips = {}
for _, pin in ipairs({ Minimap:GetChildren() }) do
    if pin.id and pin:IsShown() and pin.x == 376 and pin.y == 454 then
        wipe(tipLines)
        pin:GetScript("OnEnter")(pin)
        tips[#tips + 1] = table.concat(tipLines, " / ")
    end
end
table.sort(tips)
OUT:write("== spot pin tooltips:\n   " .. table.concat(tips, "\n   ") .. "\n")

-- Farming Route: the Tanaris loop (all herbs and ore, skill ignored), its
-- lines on the world map and its dots on the minimap.
WorldMapFrame.GetMapID = function() return 1446 end
GL.Cfg().minimapIcons = false
local started = os.clock()
GL.Cfg().route = true
GL.Apply()
local built = os.clock() - started
local route = GL.Route(1446)
local lines = 0
for _, child in ipairs({ canvas:GetChildren() }) do
    for _, region in ipairs({ child:GetRegions() }) do
        if region:GetObjectType() == "Line" and region:IsShown() then lines = lines + 1 end
    end
end
local dots = 0
for _, dot in ipairs({ Minimap:GetChildren() }) do
    if not dot.id and dot.spot and dot:IsShown() then dots = dots + 1 end
end
OUT:write(("== route: stops=%s length=%s yards, map lines=%d, minimap dots>0=%s, built under 1s=%s\n"):format(tostring(route and route.stops),
    tostring(route and math.floor(route.length / 100) * 100), lines, tostring(dots > 0), tostring(built < 1)))
-- Route Arrow: standing on the Silver/Gold/Iron spot (0.376, 0.454 = world
-- 376, 454 here), facing north. It aims at the nearest stop past 30 yards'
-- reach; a click skips one.
IsInInstance = function() return false end
UnitIsDeadOrGhost = function() return false end
UnitOnTaxi = function() return false end
GetPlayerFacing = function() return 0 end
GL.Cfg().routeArrow = true
GL.Apply()
local arrowFrame, at = GL.RouteArrow()
local function ArrowText() return tostring(arrowFrame and arrowFrame:IsShown() and arrowFrame.text:GetText()) end
OUT:write(("== arrow: shown text=%s stop set=%s\n"):format(ArrowText(), tostring(at ~= nil)))
local before = select(2, GL.RouteArrow())
arrowFrame:GetScript("OnClick")(arrowFrame)
local after = select(2, GL.RouteArrow())
OUT:write(("== arrow click skips one: %s\n"):format(tostring(after == before % route.stops + 1)))
IsInInstance = function() return true end
HARNESS_FIRE_EVENT("ZONE_CHANGED_NEW_AREA")
arrowFrame:GetScript("OnClick")(arrowFrame)
OUT:write(("== arrow in a dungeon: shown=%s\n"):format(tostring(arrowFrame:IsShown())))
IsInInstance = function() return false end
GL.Cfg().routeArrow = false
GL.Cfg().route = false
GL.Apply()
OUT:write(("== arrow off: shown=%s\n"):format(tostring(arrowFrame:IsShown())))
lines = 0
for _, child in ipairs({ canvas:GetChildren() }) do
    for _, region in ipairs({ child:GetRegions() }) do
        if region:GetObjectType() == "Line" and region:IsShown() then lines = lines + 1 end
    end
end
OUT:write(("== route off: map lines=%d\n"):format(lines))

GL.Cfg().enabled = false
GL.Apply()
OUT:write("== off: " .. CV() .. "\n")
