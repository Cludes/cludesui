if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_QuestLevels.lua  (WoW Forever only)
--  Quest Level in Quest Window: when a character offers you a quest (and on
--  its progress and reward pages), the title shows the quest's level from
--  CludesUI's quest data, coloured by how hard it is for you:
--  "Red Leather Bandanas [18]". The quest log is left alone.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("questLevels", { enabled = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local function Hex(r, g, b) return ("%02x%02x%02x"):format(r * 255, g * 255, b * 255) end

-- "[18]" coloured for the quest's level, or nil.
local function Tag(questID)
    local QL = CUI._QuestList
    local level = QL and QL.QuestLevel and QL.QuestLevel(questID)
    if not level or level <= 0 then return nil end
    local r, g, b = 1, 0.82, 0
    if CUI.GetLevelDifficultyColor then
        local cr, cg, cb = CUI.GetLevelDifficultyColor(level, true)
        if cr then r, g, b = cr, cg, cb end
    end
    return ("|cff%s[%d]|r"):format(Hex(r, g, b), level)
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

local hooked = false
local function Apply()
    if hooked then return end
    if type(QuestInfo_Display) == "function" then
        hooked = true
        hooksecurefunc("QuestInfo_Display", Update)
    end
end

CUI._QuestLevels = { Get = Get, Cfg = Cfg, Apply = Apply, Tag = Tag, Update = Update }

F.Start(Apply)
