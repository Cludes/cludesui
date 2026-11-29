if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_QuestLogSpace.lua  (WoW Forever only)
--  Quest Log Space: when accepting a quest leaves the log nearly full (two
--  free slots or fewer by default), chat says how many are left and names the
--  quests furthest below your level, the ones worth abandoning, so a quest
--  giver never turns you away with a full log.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("questLogSpace", { enabled = true, warnAt = 2 })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local FAR_BELOW = 8 -- levels under yours that make a quest worth dropping
local SHOWN = 3

-- Quests in the log and the most it holds.
local function Count()
    local count = 0
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        if info and not info.isHeader and not info.isHidden then count = count + 1 end
    end
    return count, C_QuestLog.GetMaxNumQuestsCanAccept()
end

-- The quests furthest below your level: { title, level }, lowest first.
local function Droppable()
    local mine = UnitLevel("player") or 0
    local list = {}
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        if info and not info.isHeader and not info.isHidden and info.level and info.level > 0 and info.level <= mine - FAR_BELOW then
            list[#list + 1] = { title = info.title, level = info.level }
        end
    end
    table.sort(list, function(a, b) return a.level < b.level end)
    return list
end

local function Check()
    local count, most = Count()
    if not (most and most > 0) then return end
    local left = most - count
    if left > Get("warnAt") then return end
    local text = left <= 0 and CUI.Lf("Quest log full (%1$d/%2$d).", count, most)
        or CUI.Lf("Quest log %1$d/%2$d: room for %3$d more.", count, most, left)
    local drop = Droppable()
    if #drop > 0 then
        local names = {}
        for i = 1, math.min(#drop, SHOWN) do
            names[#names + 1] = ("%s (%d)"):format(drop[i].title, drop[i].level)
        end
        text = text .. " " .. CUI.L("Far below your level:") .. " " .. table.concat(names, ", ") .. "."
    end
    CUI.Print("|cff4cc9f0" .. CUI.L("Quest Log:") .. "|r " .. text)
end

local events = CreateFrame("Frame")
-- The new quest is in the log a moment after QUEST_ACCEPTED.
events:SetScript("OnEvent", function() C_Timer.After(0.5, Check) end)

local function Apply()
    events:UnregisterAllEvents()
    if Enabled() then events:RegisterEvent("QUEST_ACCEPTED") end
end

CUI._QuestLogSpace = { Get = Get, Cfg = Cfg, Apply = Apply, Check = Check, Droppable = Droppable }

F.Start(Apply)
