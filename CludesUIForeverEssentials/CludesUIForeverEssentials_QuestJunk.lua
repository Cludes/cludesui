if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_QuestJunk.lua  (WoW Forever only)
--  Quest Items: /questjunk (or /qj) sorts the quest items in your bags into
--  safe to destroy, check first and keep, with the reason for each.
--
--  An item that starts a quest is safe once that quest is done, or once a
--  quest that closes it is done (one of a pick-one set). Any other quest
--  item is kept while a quest in your log gives it to you to use, or its
--  name is in an objective of a quest in your log;
--  otherwise it is a "check first": it may be for a quest you have not
--  picked up yet, or a hand-in item that is not an objective. Bags only.
-------------------------------------------------------------------------------
local QUEST_CLASS = Enum.ItemClass and Enum.ItemClass.Questitem or 12
local PREFIX = "|cff4cc9f0" .. "%s" .. "|r "

-- Every objective line in the quest log ("Gnoll Paw: 3/8") with its quest's title.
-- Also the item each quest gives you to use (a cage, a censer, a torch...):
-- itemID -> quest title. Objectives rarely name those.
local function Objectives()
    local list, uses = {}, {}
    for i = 1, C_QuestLog.GetNumQuestLogEntries() or 0 do
        local info = C_QuestLog.GetInfo(i)
        if info and not info.isHeader and info.questID then
            for _, objective in ipairs(C_QuestLog.GetQuestObjectives(info.questID) or {}) do
                if objective.text and objective.text ~= "" then
                    list[#list + 1] = { text = objective.text, quest = info.title }
                end
            end
            local logIndex = C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(info.questID) or i
            local useLink = GetQuestLogSpecialItemInfo and GetQuestLogSpecialItemInfo(logIndex)
            local useID = useLink and tonumber(useLink:match("item:(%d+)"))
            if useID then uses[useID] = info.title end
        end
    end
    return list, uses
end

local function NeededBy(objectives, name)
    for _, objective in ipairs(objectives) do
        if objective.text:find(name, 1, true) then return objective.quest end
    end
end

-- A quest you have done that closes this one, if any (the quest data is
-- loaded only when an unfinished quest starter needs it).
local function ClosedByDone(questID)
    local QL = CUI._QuestList
    if not (QL and QL.Closers) then return nil end
    for _, other in ipairs(QL.Closers(questID)) do
        if C_QuestLog.IsQuestFlaggedCompleted(other) then return other end
    end
end

-- The quest items in your bags: { safe = {}, check = {}, keep = {} }, each
-- entry a chat line (the item link and why).
local function Sort()
    local objectives, uses = Objectives()
    local out, seen = { safe = {}, check = {}, keep = {} }, {}
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local item = C_Container.GetContainerItemInfo(bag, slot)
            local link, itemID = item and item.hyperlink, item and item.itemID
            if link and itemID and not seen[itemID] then
                local quest = C_Container.GetContainerItemQuestInfo(bag, slot) or {}
                local classID = select(6, C_Item.GetItemInfoInstant(link))
                if quest.questID or quest.isQuestItem or classID == QUEST_CLASS then
                    seen[itemID] = true
                    if quest.questID then
                        if C_QuestLog.IsQuestFlaggedCompleted(quest.questID) then
                            out.safe[#out.safe + 1] = CUI.Lf("%s: you have done the quest it starts.", link)
                        elseif quest.isActive then
                            out.keep[#out.keep + 1] = CUI.Lf("%s: it starts a quest you are on.", link)
                        elseif ClosedByDone(quest.questID) then
                            out.safe[#out.safe + 1] = CUI.Lf("%s: the quest it starts is closed by one you have done.", link)
                        else
                            out.keep[#out.keep + 1] = CUI.Lf("%s: it starts a quest you have not done.", link)
                        end
                    else
                        local name = link:match("%[(.-)%]") or link
                        local neededFor = NeededBy(objectives, name)
                        if uses[itemID] then
                            out.keep[#out.keep + 1] = CUI.Lf("%1$s: you use it for %2$s.", link, uses[itemID])
                        elseif neededFor then
                            out.keep[#out.keep + 1] = CUI.Lf("%1$s: needed for %2$s.", link, neededFor)
                        else
                            out.check[#out.check + 1] = CUI.Lf("%s: not an objective of any quest in your log.", link)
                        end
                    end
                end
            end
        end
    end
    return out
end

local function Show()
    local sorted = Sort()
    local head = PREFIX:format(CUI.L("Quest Items:"))
    local function Section(title, list)
        if #list == 0 then return end
        CUI.Print(head .. title)
        for _, line in ipairs(list) do CUI.Print("  " .. line) end
    end
    Section("|cff66ff66" .. CUI.L("Safe to destroy:") .. "|r", sorted.safe)
    Section("|cffffcc33" .. CUI.L("Check before destroying (it may be for a quest you have not picked up, or an item you hand in):") .. "|r", sorted.check)
    Section("|cffff6666" .. CUI.L("Keep:") .. "|r", sorted.keep)
    if #sorted.safe + #sorted.check + #sorted.keep == 0 then
        CUI.Print(head .. CUI.L("No quest items in your bags."))
    end
end

CUI._QuestJunk = { Show = Show, Sort = Sort }

-- The slash commands, unless the standalone QuestJunk addon already has them.
local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("QuestJunk") then return end
    SLASH_CUIQUESTJUNK1 = "/questjunk"
    SLASH_CUIQUESTJUNK2 = "/qj"
    SlashCmdList.CUIQUESTJUNK = Show
end)
