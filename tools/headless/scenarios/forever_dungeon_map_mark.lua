-- Dungeon Map: clicking a boss pin marks it killed by hand (the route's next
-- stop moves on, the footer counts it), and a second click takes it back.
local CUI = rawget(_G, "CludesUI")
local DM = CUI._DungeonMap
if not (DM and DM.MarkByHand) then
    OUT:write("== no hand marking on this client\n")
    return
end
IsInInstance = function() return true, "party" end
GetInstanceInfo = function() return "The Deadmines", "party", 1, "Normal", 5, 0, false, 36 end
CludesUIDB.dungeonMap = { enabled = true, autoShow = true }
HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD", false, false)
for _ = 1, 20 do HARNESS_ADVANCE(0.1) end

local dot = DM.You()
local canvas = dot:GetParent()
local function PinFor(entry)
    for _, child in ipairs({ canvas:GetChildren() }) do
        if child.entry == entry and child:IsShown() then return child end
    end
end
local window = rawget(_G, "CludesUIDungeonMap")
local function Footer()
    for _, region in ipairs({ window:GetRegions() }) do
        local t = region.GetText and region:GetText()
        if t and t:find("Next:") then return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
    end
    return "?"
end

local _, _, first = DM.State()
OUT:write("== start: " .. Footer() .. "\n")
local pin = PinFor(first)
OUT:write("== pin for " .. first.boss.name .. " found " .. tostring(pin ~= nil) .. "\n")
if not pin then return end
pin:GetScript("OnMouseUp")(pin, "LeftButton")
local _, _, after = DM.State()
OUT:write("== clicked " .. first.boss.name .. ": next " .. after.boss.name .. "; " .. Footer() .. "\n")
pin = PinFor(first)
pin:GetScript("OnMouseUp")(pin, "LeftButton")
local _, _, back = DM.State()
OUT:write("== clicked again: next " .. back.boss.name .. "; " .. Footer() .. "\n")
pin:GetScript("OnMouseUp")(pin, "RightButton")
local _, _, same = DM.State()
OUT:write("== right-click does nothing: next " .. same.boss.name .. "\n")

-- The pin's tooltip, before and after a hand mark, and the footer's corner
-- (the map learning its line-up while the game gives a position).
local tip = {}
GameTooltip.AddLine = function(_, text) tip[#tip + 1] = tostring(text) end
local function Tip()
    wipe(tip)
    pin:GetScript("OnEnter")(pin)
    return table.concat(tip, " / ")
end
OUT:write("== pin tooltip: " .. Tip() .. "\n")
pin:GetScript("OnMouseUp")(pin, "LeftButton")
OUT:write("== pin tooltip, marked: " .. Tip() .. "\n")
UnitPosition = function() return 100, 200, 0, 36 end
DM.DrawYou()
local _, _, _, yards = DM.You()
OUT:write("== footer corner with a position: " .. tostring(yards:GetText()) .. "\n")
