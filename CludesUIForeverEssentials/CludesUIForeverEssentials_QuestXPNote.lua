if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_QuestXPNote.lua  (WoW Forever only)
--  Quest XP Share (off by default): after you hand in a quest that gives
--  experience, a chat line says how much of a level it was: "Quest XP: That
--  quest gave 1,250 XP, 12% of a level." Handy for judging which quests are
--  worth the walk.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("questXPNote", { enabled = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

-- 1250 -> "1,250"
local function Comma(n)
    local text = tostring(math.floor(n))
    local out
    repeat
        text, out = text:gsub("^(%d+)(%d%d%d)", "%1,%2")
    until out == 0
    return text
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, _, questID, xp)
    xp = tonumber(Plain(xp))
    local most = tonumber(Plain(UnitXPMax("player")))
    if not xp or xp <= 0 or not most or most <= 0 then return end
    local share = xp / most * 100
    local shown = share < 1 and CUI.L("less than 1%") or ("%d%%"):format(math.floor(share + 0.5))
    -- Named, so several hand-ins at one quest giver can be told apart.
    questID = Plain(questID)
    local title = questID and C_QuestLog.GetTitleForQuestID and Plain(C_QuestLog.GetTitleForQuestID(questID))
    local text = type(title) == "string" and title ~= ""
            and CUI.Lf("%1$s gave %2$s XP, %3$s of a level.", title, Comma(xp), shown)
        or CUI.Lf("That quest gave %1$s XP, %2$s of a level.", Comma(xp), shown)
    CUI.Print("|cff4cc9f0" .. CUI.L("Quest XP:") .. "|r " .. CUI.SentenceCase(text))
end)

local function Apply()
    events:UnregisterAllEvents()
    if Enabled() then events:RegisterEvent("QUEST_TURNED_IN") end
end

CUI._QuestXPNote = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
