if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_QuestStarters.lua  (WoW Forever only)
--  Quest Starter Alert: when an item that starts a quest lands in your bags
--  (a dropped letter, a strange head, a torn page), chat names it once so it
--  is never sold or carried around for levels unread.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("questStarters", { enabled = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local told = {} -- questID -> true, once per session

-- Items in your bags that start a quest you do not have and have not done:
-- { link, questID }. A starter for a quest already done offers nothing (Quest
-- Items lists it as safe to destroy).
local function Starters()
    local list, seen = {}, {}
    local Done = C_QuestLog.IsQuestFlaggedCompleted
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemQuestInfo(bag, slot)
            local id = info and info.questID
            if id and not info.isActive and not seen[id] and not (Done and Done(id)) then
                seen[id] = true
                list[#list + 1] = { link = C_Container.GetContainerItemLink(bag, slot), questID = id }
            end
        end
    end
    return list
end

local function Check()
    for _, s in ipairs(Starters()) do
        if not told[s.questID] then
            told[s.questID] = true
            CUI.Print("|cff4cc9f0" .. CUI.L("Quest Starter:") .. "|r " .. CUI.Lf("%s starts a quest. Right-click it to see the quest.", s.link or CUI.L("an item")))
        end
    end
end

local pending = false
local events = CreateFrame("Frame")
events:SetScript("OnEvent", function()
    if pending then return end
    pending = true
    C_Timer.After(0.5, function()
        pending = false
        Check()
    end)
end)

local function Apply()
    events:UnregisterAllEvents()
    if not Enabled() then return end
    events:RegisterEvent("BAG_UPDATE_DELAYED")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
end

CUI._QuestStarters = { Get = Get, Cfg = Cfg, Apply = Apply, Check = Check, Starters = Starters }

F.Start(Apply)
