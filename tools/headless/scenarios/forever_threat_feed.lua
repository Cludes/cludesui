-- Threat Feed (Forever): the rows a Damage Meters "Threat" window paints.
-- You (80% of the tank's threat) and a party tank on a hostile target, with
-- the pull line; then the target gone (rows clear, title back to Threat).
-- Plus Town Map: a capital's pins on a stubbed world map canvas.
local CUI = rawget(_G, "CludesUI")
local TF = CUI._ThreatFeed
if not (TF and CUI.IS_FOREVER) then
    OUT:write("== not Forever\n")
    return
end
local hasTarget = true
UnitExists = function(u) return u == "player" or u == "party1" or (u == "target" and hasTarget) end
UnitCanAttack = function(_, u) return u == "target" end
UnitName = function(u) return ({ player = "Me", party1 = "Brom", target = "Hogger" })[u] end
UnitIsUnit = function(a, b) return a == b end
UnitClass = function(u) return u == "party1" and "Warrior" or "Mage", u == "party1" and "WARRIOR" or "MAGE", u == "party1" and 1 or 8 end
IsInRaid = function() return false end
GetNumSubgroupMembers = function() return 1 end
UnitDetailedThreatSituation = function(u)
    if u == "party1" then return true, 3, 100, 100, 10000 end
    if u == "player" then return false, 1, 72, 80, 8000 end
end

local calls = 0
local function Dump(label)
    local s = TF.Session(false)
    OUT:write(("== %s: title %s, %d rows\n"):format(label, tostring(s.threatTitle), #s.combatSources))
    for _, r in ipairs(s.combatSources) do
        OUT:write(("   [%s] %s %s pet=%s own=%s\n"):format(r.rankText, tostring(r.name), tostring(r.threatText), tostring(r.threatPet), tostring(r.isLocalPlayer)))
    end
end
TF.Start(function() calls = calls + 1 end)
Dump("target Hogger")
hasTarget = false
HARNESS_FIRE_EVENT("PLAYER_TARGET_CHANGED")
HARNESS_ADVANCE(0.3)
Dump("no target")
OUT:write("== repaints asked: " .. calls .. "\n")
TF.Stop()
OUT:write("== active after Stop: " .. tostring(TF.IsActive()) .. "\n")

-- Town Map on Stormwind (1453): the pins drawn and their tooltips' titles.
local TM = CUI._TownMap
local canvas = CreateFrame("Frame", nil, UIParent)
canvas:SetSize(1000, 667)
WorldMapFrame.ScrollContainer = { Child = canvas }
WorldMapFrame.GetMapID = function() return 1453 end
WorldMapFrame.GetPinFrameLevelsManager = function() return { GetValidFrameLevel = function() return 10 end } end
WorldMapFrame.AddDataProvider = function() end
WorldMapFrame.RemoveDataProvider = function() end
WorldMapFrame:Show()
MapCanvasDataProviderMixin = MapCanvasDataProviderMixin or {}
local addonLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(name) return name == "Blizzard_WorldMap" or addonLoaded(name) end
UnitFactionGroup = function() return "Alliance" end
local cfg = TM.Cfg()
cfg.enabled = true
TM.Apply()
local kinds, n = {}, 0
local function Walk(frame)
    for _, child in ipairs({ frame:GetChildren() }) do
        if child.npc and child:IsShown() then
            n = n + 1
            kinds[child.npc[3]] = (kinds[child.npc[3]] or 0) + 1
        end
        Walk(child)
    end
end
Walk(canvas)
local list = {}
for k, c in pairs(kinds) do list[#list + 1] = k .. " " .. c end
table.sort(list)
OUT:write("== town map pins: " .. n .. " (" .. table.concat(list, ", ") .. ")\n")
cfg.enabled = false
TM.Apply()
n = 0
Walk(canvas)
OUT:write("== town map off: " .. n .. " pins\n")
