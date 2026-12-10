-- Quest Items (CludesUIForeverEssentials_QuestJunk.lua): seven quest items in
-- the bags (a starter for a done quest, for the quest you are on, for a quest
-- closed by one you have done, for a quest not done, an objective item, and a
-- stray quest item, and a cage the quest you are on gives you to use), then
-- empty bags; logs every chat line. Also: the slash
-- commands are registered at login.
local CUI = rawget(_G, "CludesUI")
local QJ = CUI and CUI._QuestJunk
OUT:write("== module " .. tostring(QJ ~= nil) .. "\n")
if not QJ then return end

local bags = {
    [0] = {
        { id = 101, name = "Old Letter", quest = { questID = 1001, isActive = false } },
        { id = 102, name = "Strange Head", quest = { questID = 1002, isActive = true } },
        { id = 103, name = "Torn Page", quest = { questID = 1003, isActive = false } },
        { id = 104, name = "Sealed Note", quest = { questID = 1004, isActive = false } },
    },
    [1] = {
        { id = 105, name = "Gnoll Paw", quest = { isQuestItem = true } },
        { id = 106, name = "Murloc Fin", quest = { isQuestItem = true } },
        { id = 108, name = "Empty Worg Pup Cage", quest = { isQuestItem = true } },
        { id = 105, name = "Gnoll Paw", quest = { isQuestItem = true } },
        { id = 107, name = "Linen Cloth", quest = {} },
    },
}
local function Slot(bag, slot) return bags[bag] and bags[bag][slot] end
C_Container.GetContainerNumSlots = function(bag) return bags[bag] and #bags[bag] or 0 end
C_Container.GetContainerItemInfo = function(bag, slot)
    local it = Slot(bag, slot)
    return it and { itemID = it.id, hyperlink = "|cffffffff|Hitem:" .. it.id .. "|h[" .. it.name .. "]|h|r" }
end
C_Container.GetContainerItemQuestInfo = function(bag, slot)
    local it = Slot(bag, slot)
    return it and it.quest or {}
end
C_Item.GetItemInfoInstant = function() return 0, "", "", "", 0, 0, 0 end
local done = { [1001] = true, [2003] = true }
C_QuestLog.IsQuestFlaggedCompleted = function(id) return done[id] or false end
C_QuestLog.GetNumQuestLogEntries = function() return 2 end
C_QuestLog.GetInfo = function(i)
    if i == 1 then return { isHeader = true, title = "Elwynn Forest" } end
    return { questID = 1002, title = "The Fargodeep Mine" }
end
-- The quest on log line 2 gives you the cage to use (the tracker's item button).
C_QuestLog.GetLogIndexForQuestID = function(id) return id == 1002 and 2 or nil end
GetQuestLogSpecialItemInfo = function(index)
    if index == 2 then return "|cffffffff|Hitem:108|h[Empty Worg Pup Cage]|h|r", 0, 1, false end
end
C_QuestLog.GetQuestObjectives = function(id)
    if id == 1002 then return { { text = "Gnoll Paw: 3/8" } } end
    return {}
end
-- Quest 1003 is closed once 2003 is done (a pick-one pair in the quest data).
CUI._QuestList = CUI._QuestList or {}
local realClosers = CUI._QuestList.Closers
CUI._QuestList.Closers = function(id) return id == 1003 and { 2003 } or {} end

local lines = {}
local realPrint = CUI.Print
CUI.Print = function(...) lines[#lines + 1] = table.concat({ ... }, " ") end
local function Dump(tag)
    for _, l in ipairs(lines) do
        OUT:write(tag .. ": " .. l:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|Hitem:%d+|h", ""):gsub("|h", "") .. "\n")
    end
    lines = {}
end

QJ.Show()
Dump("bags")
bags = {}
QJ.Show()
Dump("empty")

-- Slash commands: registered at login (the harness login has run by now).
OUT:write("slash " .. tostring(SLASH_CUIQUESTJUNK1) .. " " .. tostring(SLASH_CUIQUESTJUNK2) .. " " .. tostring(SlashCmdList.CUIQUESTJUNK ~= nil) .. "\n")

CUI.Print = realPrint
CUI._QuestList.Closers = realClosers
