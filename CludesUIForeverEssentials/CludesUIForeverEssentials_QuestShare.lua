if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_QuestShare.lua  (WoW Forever only)
--  Quest Sharing: /cshare (or Share Now in the options) shares every quest in
--  your log that can be shared and that someone in your group does not have,
--  one every few seconds (the game takes one share at a time), waiting out
--  combat. Chat says which quests go to whom. Where the game cannot say who
--  has a quest, every shareable quest is offered and the game skips anyone
--  who already has it.
--  Share on Accept (off by default): in a party, a quest you accept that can
--  be shared is shared a moment later (after combat if you are fighting),
--  unless everyone in the party already has it (one they shared with you).
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("questShare", { enabled = true, autoShare = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local SHARE_GAP = 3

local queue = {}
local sharing = false
local waiter = CreateFrame("Frame")

local function Say(text) CUI.Print("|cff4cc9f0Quest Sharing:|r " .. CUI.SentenceCase(CUI.L(text))) end
local function Secret(v) return v ~= nil and issecretvalue and issecretvalue(v) end

local function GroupUnits()
    local units = {}
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            if not UnitIsUnit("raid" .. i, "player") then units[#units + 1] = "raid" .. i end
        end
    else
        for i = 1, GetNumSubgroupMembers() do
            units[#units + 1] = "party" .. i
        end
    end
    return units
end

-- Who in the group lacks a quest: a list of names, or nil when the game
-- cannot tell (then the quest is offered to everyone).
local function Lacking(questID, units)
    if not C_QuestLog.IsUnitOnQuest then return nil end
    local names = {}
    for _, unit in ipairs(units) do
        if UnitExists(unit) and UnitIsConnected(unit) then
            local on = C_QuestLog.IsUnitOnQuest(unit, questID)
            local name = UnitName(unit)
            if not Secret(on) and not on and name and not Secret(name) then names[#names + 1] = Ambiguate(name, "short") end
        end
    end
    return names
end

-- Your quests worth sharing now: { id, title, lacking } (lacking nil: unknown).
local function Shareable()
    local list = {}
    local units = GroupUnits()
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        local id = info and not info.isHeader and info.questID
        if id and id > 0 and C_QuestLog.IsPushableQuest(id) then
            local lacking = Lacking(id, units)
            if lacking == nil or #lacking > 0 then list[#list + 1] = { id = id, title = info.title, lacking = lacking } end
        end
    end
    return list
end

local function ShareNext()
    if InCombatLockdown() then
        waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    local quest = table.remove(queue, 1)
    if not quest then
        sharing = false
        Say("done sharing.")
        return
    end
    if not IsInGroup() then
        wipe(queue)
        sharing = false
        Say("stopped: you are not in a group.")
        return
    end
    local index = C_QuestLog.GetLogIndexForQuestID(quest.id)
    -- Modern clients share the selected quest; older ones take the log index.
    if index and C_QuestLog.SetSelectedQuest then C_QuestLog.SetSelectedQuest(quest.id) end
    if index and QuestLogPushQuest then QuestLogPushQuest(index) end
    C_Timer.After(SHARE_GAP, ShareNext)
end

waiter:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    if sharing then ShareNext() end
end)

local function Share()
    if not Enabled() then return Say("Turn on Quest Sharing in Forever Tools > Questing first.") end
    if not IsInGroup() then return Say("join a group to share quests.") end
    if sharing then return Say("already sharing.") end
    local list = Shareable()
    if #list == 0 then return Say("everyone already has the quests you can share.") end
    wipe(queue)
    local parts = {}
    for _, quest in ipairs(list) do
        queue[#queue + 1] = quest
        parts[#parts + 1] = quest.lacking and ("%s (%s)"):format(quest.title, table.concat(quest.lacking, ", ")) or quest.title
    end
    sharing = true
    CUI.Print(("|cff4cc9f0Quest Sharing:|r %s %s."):format(CUI.SentenceCase(CUI.L("sharing")), table.concat(parts, "; ")))
    ShareNext()
end

SLASH_CUIQUESTSHARE1 = "/cshare"
SlashCmdList.CUIQUESTSHARE = Share

-- Share on Accept.
local pendingAccept = {}
local function ShareAccepted()
    if InCombatLockdown() then return end
    for _, questID in ipairs(pendingAccept) do
        local index = C_QuestLog.GetLogIndexForQuestID(questID)
        local pushable = C_QuestLog.IsPushableQuest and C_QuestLog.IsPushableQuest(questID)
        local lacking = index and pushable and Lacking(questID, GroupUnits())
        local everyoneHasIt = lacking ~= nil and lacking ~= false and #lacking == 0
        if index and pushable and IsInGroup() and not IsInRaid() and not everyoneHasIt then
            if C_QuestLog.SetSelectedQuest then C_QuestLog.SetSelectedQuest(questID) end
            if QuestLogPushQuest then QuestLogPushQuest(index) end
            local title = C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(questID)
            if title then Say(CUI.Lf("Shared %s with your group.", title)) end
        end
    end
    wipe(pendingAccept)
end

local acceptEvents = CreateFrame("Frame")
acceptEvents:SetScript("OnEvent", function(_, event, a1, a2)
    if event == "PLAYER_REGEN_ENABLED" then
        if #pendingAccept > 0 then C_Timer.After(1, ShareAccepted) end
        return
    end
    -- QUEST_ACCEPTED: the quest ID (older clients pass the log index first).
    local questID = Secret(a2) and nil or a2
    if type(questID) ~= "number" then questID = not Secret(a1) and a1 or nil end
    if type(questID) ~= "number" or not IsInGroup() or IsInRaid() then return end
    pendingAccept[#pendingAccept + 1] = questID
    C_Timer.After(1, ShareAccepted)
end)

local function Apply()
    if not Enabled() then
        wipe(queue)
        sharing = false
    end
    acceptEvents:UnregisterAllEvents()
    if Enabled() and Get("autoShare") then
        acceptEvents:RegisterEvent("QUEST_ACCEPTED")
        acceptEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
    end
end

CUI._QuestShare = {
    Get = Get,
    Cfg = Cfg,
    Apply = Apply,
    Share = Share,
    Shareable = Shareable,
}

F.Start(Apply)
