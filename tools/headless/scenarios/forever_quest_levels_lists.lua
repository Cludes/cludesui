-- Quest Levels in NPC Lists (CludesUIForeverEssentials_QuestLevels.lua,
-- Forever): off, the gossip and greeting rows keep their text; on, quest
-- rows get a coloured [level], plain chat options do not, a row shown again
-- is not tagged twice, and a reused row gets its new quest's level.
local CUI = rawget(_G, "CludesUI")
local QLV = CUI._QuestLevels
if not (QLV and QLV.TagGossip) then
    OUT:write("== no Quest Levels in NPC Lists on this client\n")
    return
end
-- The fake client lacks these two (handoff: harness quirks): a level 22 player.
UnitEffectiveLevel = function() return 22 end
C_QuestLog.GetTrivialRange = function() return 7 end
local function Row(text, data)
    local b = { text = text, data = data }
    function b:GetText() return self.text end
    function b:SetText(t) self.text = t end
    function b:GetElementData() return self.data end
    return b
end
local gossipRows = {
    Row("Wanted: Lieutenant Fangore", { info = { questID = 180, title = "Wanted: Lieutenant Fangore", questLevel = 26 } }),
    Row("The Legend of Stalvan", { info = { questID = 67, title = "The Legend of Stalvan", questLevel = 20 } }),
    Row("I want to browse your goods.", { buttonType = 1 }),
}
local box = {}
function box:ForEachFrame(fn) for _, b in ipairs(gossipRows) do fn(b) end end
function box:Update() end
rawset(_G, "GossipFrame", { GreetingPanel = { ScrollBox = box } })

local greetRows = {}
local function GreetRow(text, id, active)
    local b = Row(text)
    function b:GetID() return id end
    b.isActive = active
    greetRows[#greetRows + 1] = b
end
GreetRow("|cff000000Seasoned Wolf Pelts|r", 1, 0)
GreetRow("|cff000000Bounty on Murlocs|r", 1, 1)
rawset(_G, "QuestFrameGreetingPanel", { titleButtonPool = { EnumerateActive = function()
    local i = 0
    return function() i = i + 1; return greetRows[i] end
end } })
rawset(_G, "GetAvailableLevel", function() return 30 end)
rawset(_G, "GetActiveLevel", function() return 12 end)
rawset(_G, "QuestFrameGreetingPanel_OnShow", function() end)

local function Strip(t) return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Show(label)
    local g, q = {}, {}
    for _, b in ipairs(gossipRows) do g[#g + 1] = Strip(b.text) end
    for _, b in ipairs(greetRows) do q[#q + 1] = Strip(b.text) end
    OUT:write(("== %s: gossip [%s] greeting [%s]\n"):format(label, table.concat(g, " | "), table.concat(q, " | ")))
end

OUT:write("== default on " .. tostring(QLV.Get("lists")) .. "\n")
box:Update()
QuestFrameGreetingPanel_OnShow()
Show("off")

QLV.Cfg().lists = true
QLV.Apply()
box:Update()
QuestFrameGreetingPanel_OnShow()
Show("on")
box:Update()
QuestFrameGreetingPanel_OnShow()
Show("shown again")
gossipRows[1].text = "Dry Times"
gossipRows[1].data = { info = { questID = 1, title = "Dry Times", questLevel = 33 } }
box:Update()
Show("row reused for another quest")
OUT:write("== colour on a tag: " .. tostring(gossipRows[2].text:match("|cff%x%x%x%x%x%x%[20%]") ~= nil) .. "\n")
QLV.Cfg().lists = nil

-- The client's real shape: no level by row, only the row's quest ID, and a
-- greeting window whose rows are tagged when the panel itself shows.
-- false, not nil: the fake client invents a function for a missing global.
rawset(_G, "GetAvailableLevel", false)
rawset(_G, "GetActiveLevel", false)
rawset(_G, "GetActiveQuestID", function() return 67 end)
rawset(_G, "GetAvailableQuestInfo", function() return false, 0, false, false, 180 end)
C_QuestLog.GetQuestDifficultyLevel = function(id) return id == 67 and 20 or 26 end
local panel = CreateFrame("Frame")
panel.titleButtonPool = QuestFrameGreetingPanel.titleButtonPool
rawset(_G, "QuestFrameGreetingPanel", panel)
greetRows[1].text, greetRows[2].text = "Seasoned Wolf Pelts", "Bounty on Murlocs"
greetRows[1]._cuiLevelText, greetRows[2]._cuiLevelText = nil, nil
rawset(_G, "QuestFrameGreetingPanel_OnShow", nil)
QLV.Cfg().lists = true
QLV.TagGreeting()
Show("by quest ID")
QLV.Cfg().lists = nil
