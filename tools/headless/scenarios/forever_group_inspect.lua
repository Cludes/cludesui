-- Group Inspect (CludesUIForeverEssentials_GroupInspect.lua, Forever): a party
-- of you and Bob; Bob answers the inspect with an unenchanted shield and an
-- enchanted chest. The window (Kit.Window: header line, close, Escape) lists
-- both rows, sorted by item level, with Bob's bare slots named.
local CUI = rawget(_G, "CludesUI")
local GI = CUI._GroupInspect
OUT:write("== group inspect " .. tostring(GI ~= nil) .. "\n")
if not GI then return end

local gear = {
    player = { [5] = "item:100:1843:", [16] = "item:101:1900:" },
    party1 = { [5] = "item:200:1843:", [16] = "item:201:0:", [17] = "item:300::" },
}
IsInRaid = function() return false end
GetNumSubgroupMembers = function() return 1 end
UnitExists = function(u) return u == "player" or u == "party1" end
UnitIsConnected = function() return true end
UnitIsUnit = function(a, b) return a == b end
UnitGUID = function(u) return u == "player" and "Player-1-A" or u == "party1" and "Player-1-B" or nil end
UnitName = function(u) return u == "player" and "Me" or u == "party1" and "Bob" or nil end
UnitClass = function(u) return u == "player" and "Paladin" or "Warrior", u == "player" and "PALADIN" or "WARRIOR" end
UnitLevel = function() return 60 end
GetAverageItemLevel = function() return 60, 58.4 end
C_PaperDollInfo = C_PaperDollInfo or {}
C_PaperDollInfo.GetInspectItemLevel = function() return 61.2 end
GetInventoryItemLink = function(u, slot)
    local s = gear[u] and gear[u][slot]
    return s and ("|cffffffff|H" .. s .. "|h[x]|h|r") or nil
end
C_Item.GetItemInfoInstant = function(link)
    if link:find("item:300:", 1, true) then return 300, nil, nil, nil, nil, 4, 6 end
    return 1, nil, nil, nil, nil, 4, 1
end
local asked
CanInspect = function() return true end
NotifyInspect = function(u) asked = u end
ClearInspectPlayer = function() end

GI.Show()
HARNESS_ADVANCE(0.1)
OUT:write("== asked: " .. tostring(asked) .. "\n")
HARNESS_FIRE_EVENT("INSPECT_READY", "Player-1-B")
HARNESS_ADVANCE(0.1)

local win = _G.CludesUIGroupInspect
OUT:write(("== window: shown=%s title=%s header=%s close=%s escape=%s\n"):format(tostring(win:IsShown()),
    tostring(win.title and win.title:GetText()), tostring(win.header ~= nil), tostring(win.close ~= nil),
    tostring(tContains(UISpecialFrames, "CludesUIGroupInspect"))))
local lines = {}
for _, ch in ipairs({ win:GetChildren() }) do
    if ch.text and ch:IsShown() then
        local _, _, _, _, y = ch:GetPoint(1)
        lines[#lines + 1] = { y = y or 0, text = ch.text:GetText() }
    end
end
table.sort(lines, function(a, b) return a.y > b.y end)
for _, l in ipairs(lines) do OUT:write("== row: " .. tostring(l.text) .. "\n") end
-- Bob as a hunter with a bow but no scope: "Ranged" joins his bare slots.
-- (A warrior's thrown weapon in the same slot is never listed.)
UnitClass = function(u) return u == "player" and "Paladin" or "Hunter", u == "player" and "PALADIN" or "HUNTER" end
gear.party1[18] = "item:400:0:"
gear.player[18] = "item:401:0:"
asked = nil
win:Hide()
GI.Show()
HARNESS_ADVANCE(0.1)
HARNESS_FIRE_EVENT("INSPECT_READY", "Player-1-B")
HARNESS_ADVANCE(0.1)
for _, ch in ipairs({ win:GetChildren() }) do
    if ch.text and ch:IsShown() then OUT:write("== hunter row: " .. tostring(ch.text:GetText()) .. "\n") end
end
