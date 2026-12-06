if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_GreyQuests.lua  (WoW Forever only)
--  Grey Quest Note: after each new level, a chat line names the quests in
--  your log that have just turned gray (they now give little experience),
--  so you can hand them in or drop them before the log fills up. Quests
--  that were gray already are not named again, and finished ones are left
--  out (they only need handing in).
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("greyQuests", { enabled = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local DELAY = 2 -- seconds after the level-up: the new level has reached the quest log

local known = {} -- questID -> true for quests already gray

local function Say(text)
    CUI.Print("|cff4cc9f0" .. CUI.L("Gray Quests:") .. "|r " .. CUI.SentenceCase(text))
end

-- The quests in the log that are gray and not finished: { [questID] = title }.
local function GrayNow()
    local list = {}
    if not (C_QuestLog.GetNumQuestLogEntries and C_QuestLog.IsQuestTrivial) then return list end
    for i = 1, C_QuestLog.GetNumQuestLogEntries() or 0 do
        local info = C_QuestLog.GetInfo(i)
        local id = info and not info.isHeader and info.questID
        if id and C_QuestLog.IsQuestTrivial(id) and not C_QuestLog.IsComplete(id) then
            list[id] = info.title or tostring(id)
        end
    end
    return list
end

local function Remember()
    wipe(known)
    for id in pairs(GrayNow()) do known[id] = true end
end

local function Report()
    local fresh = {}
    for id, title in pairs(GrayNow()) do
        if not known[id] then fresh[#fresh + 1] = title end
        known[id] = true
    end
    if #fresh == 0 then return end
    table.sort(fresh)
    local text
    if #fresh == 1 then
        text = CUI.Lf("%s is now gray and gives little experience.", fresh[1])
    else
        text = CUI.Lf("%d quests are now gray and give little experience: %s.", #fresh, table.concat(fresh, ", "))
    end
    Say(text)
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, questID)
    if event == "PLAYER_LEVEL_UP" then
        C_Timer.After(DELAY, function()
            if Enabled() then Report() end
        end)
    elseif event == "QUEST_ACCEPTED" then
        -- A quest picked up gray is no news either.
        questID = not (issecretvalue and issecretvalue(questID)) and questID or nil
        if questID and C_QuestLog.IsQuestTrivial and C_QuestLog.IsQuestTrivial(questID) then known[questID] = true end
    else
        -- Login or reload: what is gray now is known, not news.
        Remember()
    end
end)

local function Apply()
    events:UnregisterAllEvents()
    if not Enabled() then return end
    events:RegisterEvent("PLAYER_LEVEL_UP")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("QUEST_ACCEPTED")
    Remember()
end

CUI._GreyQuests = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
