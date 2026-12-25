if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_QuestAutomation.lua  (WoW Forever only)
--  Quest Automation, each part with its own switch:
--    Auto Accept     takes the quests an NPC offers.
--    Auto Turn In    hands in finished quests, and takes the reward when
--                    there is one or none to choose. With a choice of
--                    rewards it stops and lets you pick, unless Pick
--                    Most Valuable (off by default) is on: then it takes
--                    the choice that sells for most, and still stops when
--                    an item's price is not known yet.
--    Skip Gray       leaves quests far below your level (gray) alone.
--    Party Progress  says your objective progress ("Kobold Vermin slain:
--                    4/10") in party chat. Party only, never raid.
--  Hold Shift while talking to an NPC to do it all yourself. A hand-in that
--  costs gold is never made for you: chat says what it costs.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature(
    "questAutomation",
    { enabled = false, accept = true, turnIn = true, skipGrey = true, progress = false, pickValuable = false }
)
local Get, Enabled = F.Get, F.Enabled

local function Paused() return IsShiftKeyDown() end

-- The reward choice that sells for most (price times count), or nil when a
-- choice's price is not known yet or none sells.
local function MostValuable(count)
    local best, bestValue = nil, 0
    for index = 1, count do
        local _, _, total = GetQuestItemInfo("choice", index)
        local link = GetQuestItemLink("choice", index)
        if not link then return nil end
        local price = select(11, C_Item.GetItemInfo(link))
        if price == nil then return nil end
        local value = price * (total or 1)
        if value > bestValue then best, bestValue = index, value end
    end
    return best
end
local function Secret(val) return issecretvalue and issecretvalue(val) end

-- The gold a quest asks for at hand-in (0 when none).
local function HandInCost()
    local cost = GetQuestMoneyToGet and GetQuestMoneyToGet()
    return type(cost) == "number" and not Secret(cost) and cost or 0
end

local function Coins(copper)
    local fn = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or GetCoinTextureString
    return fn and fn(copper) or tostring(copper)
end

local eventFrame = CreateFrame("Frame")

local function OnGossip()
    if Get("turnIn") then
        for _, q in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
            if q.isComplete and q.questID then return C_GossipInfo.SelectActiveQuest(q.questID) end
        end
    end
    if Get("accept") then
        for _, q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
            if q.questID and not (Get("skipGrey") and q.isTrivial) then
                return C_GossipInfo.SelectAvailableQuest(q.questID)
            end
        end
    end
end

-- Whether an offered quest is gray. The greeting window's list says it first
-- in GetAvailableQuestInfo, the offer page by quest ID; the older functions
-- are asked on a client that has neither.
local function RowTrivial(index)
    if GetAvailableQuestInfo then return (GetAvailableQuestInfo(index)) end
    return IsAvailableQuestTrivial and IsAvailableQuestTrivial(index)
end
local function OfferTrivial()
    local id = GetQuestID and GetQuestID()
    if C_QuestLog and C_QuestLog.IsQuestTrivial and id and id ~= 0 then return C_QuestLog.IsQuestTrivial(id) end
    return QuestIsTrivial and QuestIsTrivial()
end

-- The older quest greeting window (an NPC with only quests to offer).
local function OnGreeting()
    if Get("turnIn") then
        for index = 1, GetNumActiveQuests() do
            local _, complete = GetActiveTitle(index)
            if complete then return SelectActiveQuest(index) end
        end
    end
    if Get("accept") then
        for index = 1, GetNumAvailableQuests() do
            if not (Get("skipGrey") and RowTrivial(index)) then return SelectAvailableQuest(index) end
        end
    end
end

local lastSaid = {}
eventFrame:SetScript("OnEvent", function(_, evt, a1, a2)
    if evt == "UI_INFO_MESSAGE" then
        if not (Get("progress") and IsInGroup(LE_PARTY_CATEGORY_HOME) and not IsInRaid()) then return end
        local message = a2
        if type(message) ~= "string" or Secret(message) then return end
        local done, need = message:match(": (%d+)/(%d+)$")
        if not done then return end
        if lastSaid[message] and GetTime() - lastSaid[message] < 2 then return end
        lastSaid[message] = GetTime()
        SendChatMessage(message, "PARTY")
        return
    end
    if Paused() then return end
    if evt == "GOSSIP_SHOW" then
        OnGossip()
    elseif evt == "QUEST_GREETING" then
        OnGreeting()
    elseif evt == "QUEST_DETAIL" then
        if Get("accept") and not (Get("skipGrey") and OfferTrivial()) then
            AcceptQuest()
        end
    elseif evt == "QUEST_ACCEPT_CONFIRM" then
        -- An escort quest started by a group member.
        if Get("accept") then ConfirmAcceptQuest() end
    elseif evt == "QUEST_PROGRESS" then
        if not (Get("turnIn") and IsQuestCompletable()) then return end
        local cost = HandInCost()
        if cost > 0 then
            local title = GetTitleText and GetTitleText()
            title = type(title) == "string" and not Secret(title) and title ~= "" and title or CUI.L("This quest")
            CUI.Print("|cff4cc9f0" .. CUI.L("Quest Automation:") .. "|r " .. CUI.Lf("%s costs %s to hand in, so it is left for you.", title, Coins(cost)))
            return
        end
        CompleteQuest()
    elseif evt == "QUEST_COMPLETE" then
        if not Get("turnIn") then return end
        local count = GetNumQuestChoices()
        if count <= 1 then
            GetQuestReward(count)
        elseif Get("pickValuable") then
            local best = MostValuable(count)
            if best then GetQuestReward(best) end
        end
    end
end)

local EVENTS = {
    "GOSSIP_SHOW",
    "QUEST_GREETING",
    "QUEST_DETAIL",
    "QUEST_ACCEPT_CONFIRM",
    "QUEST_PROGRESS",
    "QUEST_COMPLETE",
    "UI_INFO_MESSAGE",
}

local function Apply()
    if Enabled() then
        for _, event in ipairs(EVENTS) do
            eventFrame:RegisterEvent(event)
        end
    else
        eventFrame:UnregisterAllEvents()
    end
end

CUI._QuestAutomation = { Get = Get, Cfg = F.Cfg, Apply = Apply }

F.Start(Apply)
