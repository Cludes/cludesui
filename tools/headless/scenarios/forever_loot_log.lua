-- Loot Log (CludesUIForeverEssentials_LootLog.lua, Forever): in a group,
-- your blue, a party member's purple, a stack of greens, a white and a grey
-- (both skipped); solo, nothing is logged. The window lists them newest
-- first; Clear empties it.
local CUI = rawget(_G, "CludesUI")
local LL = CUI._LootLog
if not LL then
    OUT:write("== no Loot Log on this client\n")
    return
end
LOOT_ITEM_SELF = "You receive loot: %s."
LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
LOOT_ITEM = "%s receives loot: %s."
LOOT_ITEM_MULTIPLE = "%s receives loot: %sx%d."
UnitName = function() return "Me" end
local grouped = true
IsInGroup = function() return grouped end
local function Link(colour, name) return "|cff" .. colour .. "|Hitem:1::::::::60:::::|h[" .. name .. "]|h|r" end
local function Loot(text, who) HARNESS_FIRE_EVENT("CHAT_MSG_LOOT", text, who or "", "", "", who or "") end
Loot("You receive loot: " .. Link("0070dd", "Cape of the Brotherhood") .. ".")
Loot("Tanky receives loot: " .. Link("a335ee", "Cruel Barb") .. ".", "Tanky-Realm")
Loot("You receive loot: " .. Link("1eff00", "Thick Leather") .. "x3.")
Loot("Healz receives loot: " .. Link("ffffff", "Linen Cloth") .. ".", "Healz")
Loot("Healz receives loot: " .. Link("9d9d9d", "Broken Fang") .. ".", "Healz")
-- Roll lines carry the link too, but nobody received anything: not logged.
Loot("Healz has selected Need for: " .. Link("0070dd", "Rolled Blue"), "Healz")
Loot("Need Roll - 47 for " .. Link("0070dd", "Rolled Blue") .. " by Healz", "Healz")
Loot("Healz won: " .. Link("0070dd", "Rolled Blue"), "Healz")
-- The other colour form a link can come in: a named quality colour.
local function Named(quality, name) return "|cnIQ" .. quality .. ":|Hitem:1::::::::60:::::|h[" .. name .. "]|h|r" end
Loot("You receive loot: " .. Named(4, "Named Epic") .. ".")
Loot("Healz receives loot: " .. Named(2, "Named Green") .. "x2.", "Healz")
Loot("Healz receives loot: " .. Named(1, "Named White") .. ".", "Healz")
grouped = false
Loot("You receive loot: " .. Link("0070dd", "Solo Blue") .. ".")
local out = {}
for _, e in ipairs(LL.List()) do out[#out + 1] = e.who .. " " .. (e.link:match("%[(.-)%]") or "?") .. (e.count > 1 and (" x" .. e.count) or "") end
OUT:write("== logged: " .. table.concat(out, ", ") .. "\n")
LL.Toggle()
local w = LL.Window()
local shown = 0
for _, child in ipairs({ w:GetChildren() }) do
    if child.entry and child:IsShown() then shown = shown + 1 end
end
OUT:write(("== window shown %s with %d lines\n"):format(tostring(w:IsShown()), shown))
LL.Clear()
OUT:write("== after Clear: " .. #LL.List() .. "\n")

-- Loot Log off: /cloot says so instead of opening an empty window.
w:Hide()
LL.Cfg().enabled = false
LL.Apply()
local said = {}
local realPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
LL.Toggle()
CUI.Print = realPrint
OUT:write(("== off: window shown %s; said %s%s"):format(tostring(w:IsShown()), table.concat(said, " | "), string.char(10)))
