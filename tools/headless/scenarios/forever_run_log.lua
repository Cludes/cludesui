-- Dungeon Runs (CludesUIForeverEssentials_RunLog.lua, Forever): /cruns with
-- the tracker off and no runs says how to turn it on; with three runs
-- (two Deadmines clears, the faster one the best, and an unfinished
-- Wailing Caverns with a wipe) the window lists them newest first with the
-- summary line, and hovering the best clear shows its bosses, party and loot.
local CUI = rawget(_G, "CludesUI")
local RL = CUI and CUI._RunLog
if not RL then
    OUT:write("== no Dungeon Runs on this client\n")
    return
end
UnitGUID = function() return "Player-1-ME" end
GetCoinTextureString = function(c) return c .. "c" end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Strip(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

CludesUIDB.instanceTracker = { enabled = false }
SlashCmdList.CUIRUNLOG("")
OUT:write("== off, no runs: " .. table.concat(said, " / ") .. "\n")
wipe(said)

local base = 1765000000
CludesUIDB.instanceTracker = { enabled = true, runs = { ["Player-1-ME"] = {
    { name = "Wailing Caverns", start = base + 7200, seconds = 1500, bosses = 3, deaths = 2, wipes = 1, money = 12000,
      vendor = 4000, kills = { { name = "Lady Anacondra", t = 400 } } },
    { name = "The Deadmines", start = base + 3600, seconds = 1320, bosses = 6, deaths = 0, wipes = 0, money = 35000, cleared = true,
      vendor = 8000, auction = 52000, party = { "Tanky", "Healz" }, loot = { "[Cruel Barb]" },
      kills = { { name = "Rhahk'zor", t = 95 }, { name = "Edwin VanCleef", t = 1320 } } },
    { name = "The Deadmines", start = base, seconds = 1800, bosses = 6, deaths = 1, money = 20000, cleared = true, vendor = 6000 },
} } }
SlashCmdList.CUIRUNLOG("")
local win = RL.Window()
OUT:write("== window shown " .. tostring(win and win:IsShown()) .. ", title " .. tostring(win and win.title and win.title:GetText()) .. "\n")
-- Rows, top to bottom: each row's cells in column order.
local found = {}
for _, child in ipairs({ win:GetChildren() }) do
    if child.cells and child:IsShown() then
        local _, _, _, _, y = child:GetPoint(1)
        local c = child.cells
        found[#found + 1] = { y = y or 0, row = child, text = table.concat({ Strip(c.name:GetText()), Strip(c.time:GetText()),
            Strip(c.bosses:GetText()), Strip(c.deaths:GetText()), Strip(c.gold:GetText()), Strip(c.loot:GetText()) }, " | ") }
    end
end
table.sort(found, function(a, b) return a.y > b.y end)
for _, entry in ipairs(found) do OUT:write("   row: " .. entry.text .. "\n") end
for _, region in ipairs({ win:GetRegions() }) do
    local t = region.GetText and region:GetText()
    if type(t) == "string" and (t:find("runs,", 1, true) or t:find("Hover", 1, true)) then OUT:write("   text: " .. Strip(t) .. "\n") end
end
-- Hover the best clear (the second row).
local tip = {}
local G = GameTooltip
local saved = { G.SetOwner, G.AddLine, G.AddDoubleLine, G.Show }
G.SetOwner = function() wipe(tip) end
G.AddLine = function(_, t) tip[#tip + 1] = Strip(t) end
G.AddDoubleLine = function(_, l, r) tip[#tip + 1] = Strip(l) .. " = " .. Strip(r) end
G.Show = function() end
local second = found[2] and found[2].row
if second then second:GetScript("OnEnter")(second) end
OUT:write("== hover: " .. table.concat(tip, " / ") .. "\n")
local third = found[1] and found[1].row
if third then
    third.run.pulled = false
    third:GetScript("OnEnter")(third)
    OUT:write("== hover, never pulled: " .. tostring(tip[2]) .. "\n")
end
G.SetOwner, G.AddLine, G.AddDoubleLine, G.Show = unpack(saved)
CUI.Print = oldPrint
