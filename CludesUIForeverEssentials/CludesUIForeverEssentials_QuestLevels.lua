if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_QuestLevels.lua  (WoW Forever only)
--  Quest Level in Quest Window: when a character offers you a quest (and on
--  its progress and reward pages), the title shows the quest's level from
--  CludesUI's quest data, coloured by how hard it is for you:
--  "Red Leather Bandanas [18]". The quest log is left alone.
--  Quest Levels in NPC Lists (off by default): the same coloured level after
--  each quest in a character's chat window (gossip) and in the quest list a
--  character with several quests greets you with.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("questLevels", { enabled = true, lists = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local function Hex(r, g, b) return ("%02x%02x%02x"):format(r * 255, g * 255, b * 255) end
local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

-- "[18]" coloured for a level, or nil.
local function LevelTag(level)
    level = tonumber(Plain(level))
    if not level or level <= 0 then return nil end
    local r, g, b = 1, 0.82, 0
    if CUI.GetLevelDifficultyColor then
        local cr, cg, cb = CUI.GetLevelDifficultyColor(level, true)
        if cr then r, g, b = cr, cg, cb end
    end
    return ("|cff%s[%d]|r"):format(Hex(r, g, b), level)
end

-- The tag for a quest from CludesUI's quest data, or nil.
local function Tag(questID)
    local QL = CUI._QuestList
    return LevelTag(QL and QL.QuestLevel and QL.QuestLevel(questID))
end

local function Update()
    if not Enabled() or not QuestInfoTitleHeader or (QuestInfoFrame and QuestInfoFrame.questLog) then return end
    local id = GetQuestID and GetQuestID()
    if not id or id == 0 then return end
    local title = QuestInfoTitleHeader:GetText()
    if type(title) ~= "string" or title:find("|r$") then return end
    local tag = Tag(id)
    if tag then QuestInfoTitleHeader:SetText(title .. " " .. tag) end
end

-------------------------------------------------------------------------------
--  Quest Levels in NPC Lists
-------------------------------------------------------------------------------
-- Adds the tag to a row once: the text it was given is remembered, so a row
-- shown again with the same text is not tagged twice.
local function TagRow(button, tag)
    if not (tag and button and button.GetText) then return end
    local text = button:GetText()
    if type(text) ~= "string" or text == "" or text == button._cuiLevelText then return end
    button._cuiLevelText = text .. " " .. tag
    button:SetText(button._cuiLevelText)
    if button.Resize then button:Resize() end
end

-- Gossip: each quest row's data carries its quest info (title, questLevel, questID).
local function TagGossip()
    if not Get("lists") then return end
    local panel = GossipFrame and GossipFrame.GreetingPanel
    local box = panel and panel.ScrollBox
    if not (box and box.ForEachFrame) then return end
    box:ForEachFrame(function(button)
        local data = button.GetElementData and button:GetElementData()
        local info = type(data) == "table" and data.info
        if type(info) == "table" and info.questID then
            TagRow(button, LevelTag(info.questLevel) or Tag(info.questID))
        end
    end)
end

-- Greeting: rows from the quest window's pool; their levels from the game.
local function TagGreeting()
    if not Get("lists") then return end
    local panel = QuestFrameGreetingPanel
    local pool = panel and panel.titleButtonPool
    if not (pool and pool.EnumerateActive) then return end
    for button in pool:EnumerateActive() do
        local index = button.GetID and button:GetID()
        local level
        if index and index > 0 then
            if button.isActive == 1 then
                level = GetActiveLevel and GetActiveLevel(index)
            else
                level = GetAvailableLevel and GetAvailableLevel(index)
            end
        end
        TagRow(button, LevelTag(level))
    end
end

local hooked, listsHooked = false, false
local function Apply()
    if not hooked and type(QuestInfo_Display) == "function" then
        hooked = true
        hooksecurefunc("QuestInfo_Display", Update)
    end
    if listsHooked or not Get("lists") then return end
    local box = GossipFrame and GossipFrame.GreetingPanel and GossipFrame.GreetingPanel.ScrollBox
    if box and box.Update then
        listsHooked = true
        hooksecurefunc(box, "Update", TagGossip)
    end
    if type(QuestFrameGreetingPanel_OnShow) == "function" then
        listsHooked = true
        hooksecurefunc("QuestFrameGreetingPanel_OnShow", TagGreeting)
    end
end

CUI._QuestLevels = {
    Get = Get,
    Cfg = Cfg,
    Apply = Apply,
    Tag = Tag,
    Update = Update,
    TagGossip = TagGossip,
    TagGreeting = TagGreeting,
}

F.Start(Apply)
