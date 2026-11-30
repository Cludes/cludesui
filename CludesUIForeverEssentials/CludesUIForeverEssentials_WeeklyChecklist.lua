if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_WeeklyChecklist.lua  (WoW Forever only)
--  Weekly Checklist (/cweekly): what a level 60 does each week, ticked by
--  what the game says wherever it can:
--    Weekly quest    "In Demand" from Pix Xizzix in Booty Bay (an item from
--                    each Dire Maul wing for a satchel worth 10 to 100 gold),
--                    done when the game flags the quest complete
--    PvP journey     the season's weekly PvP tasks (Character > PvP tab);
--                    the game does not tell addons, so it is ticked by hand
--                    and clears at the weekly reset
--    Raids           The Barrow Deeps, Hyjal Summit, Onyxia's Lair (weekly
--                    reset, open from 9 December 2026): done once saved
--    Attunement      the Drakefire Amulet for Onyxia's Lair, once
--    Cooldowns       profession cooldowns ready on any character (from
--                    Profession Cooldowns)
--  At level 60, logging in says how many are left. Hand ticks are kept per
--  character in CludesUIDB.weeklyChecklist[guid].
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("weeklyChecklist", { enabled = true, remind = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg
local Kit = CUI.Kit

local WEEKLY_QUEST = 96076 -- In Demand - Ancient Elven Curiosities
local DRAKEFIRE_AMULET = 16309
local RAIDS = { "The Barrow Deeps", "Hyjal Summit", "Onyxia's Lair" }
local RAIDS_OPEN = time({ year = 2026, month = 12, day = 9, hour = 0 })
local MAX_LEVEL = 60

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

-- This character's hand ticks, cleared once the weekly reset has passed.
local function Mine()
    CludesUIDB.weeklyChecklist = CludesUIDB.weeklyChecklist or {}
    local guid = UnitGUID("player") or "?"
    local entry = CludesUIDB.weeklyChecklist[guid]
    if not entry then
        entry = { ticks = {} }
        CludesUIDB.weeklyChecklist[guid] = entry
    end
    local now = time()
    if entry.resetAt and now >= entry.resetAt then
        wipe(entry.ticks)
        entry.resetAt = nil
    end
    if not entry.resetAt and C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset then
        local left = Plain(C_DateAndTime.GetSecondsUntilWeeklyReset())
        if left and left > 0 then entry.resetAt = now + left end
    end
    return entry
end

local function SavedTo(raid)
    for i = 1, GetNumSavedInstances() or 0 do
        local name, _, reset, _, locked = GetSavedInstanceInfo(i)
        if name == raid and locked and (reset or 0) > 0 then return true, reset end
    end
    return false
end

local function ReadyCooldowns()
    local PC = CUI._ProfessionCooldowns
    if not (PC and PC.All) then return nil end
    local ready = 0
    for _, row in ipairs(PC.All(time())) do
        if (row.left or 1) <= 0 then ready = ready + 1 end
    end
    return ready
end

-- Every row: { key, label, done, detail, manual, note }.
local function Rows()
    local rows = {}
    local quest = C_QuestLog.IsQuestFlaggedCompleted(WEEKLY_QUEST)
    local inLog = C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(WEEKLY_QUEST)
    rows[#rows + 1] = {
        key = "quest", label = CUI.L("Weekly quest: In Demand"), done = quest and true or false,
        note = (not quest and inLog) and CUI.L("in your log") or nil,
        detail = CUI.L("Pix Xizzix in Booty Bay wants one item from each Dire Maul wing (East, West and North). The satchel holds 10 to 100 gold."),
    }
    rows[#rows + 1] = {
        key = "pvp", label = CUI.L("PvP season journey tasks"), done = Mine().ticks.pvp and true or false, manual = true,
        detail = CUI.L("The season's weekly PvP tasks give Honor and Rank Points. See them on the Character window's PvP tab. Click to tick this off; it clears at the weekly reset."),
    }
    local open = time() >= RAIDS_OPEN
    for _, raid in ipairs(RAIDS) do
        local saved = SavedTo(raid)
        rows[#rows + 1] = {
            key = raid, label = CUI.L(raid), done = saved,
            note = (not saved and not open) and CUI.L("opens 9 December") or nil,
            detail = CUI.L("Done once you are saved to it this week. Raids reset weekly."),
        }
    end
    local amulet = (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(DRAKEFIRE_AMULET, true)) or 0
    rows[#rows + 1] = {
        key = "attune", label = CUI.L("Onyxia attunement"), done = amulet > 0,
        detail = CUI.L("Every raider needs the Drakefire Amulet to enter Onyxia's Lair. Alliance start Dragonkin Menace in the Burning Steppes, Horde start Blood and Thunder in Kargath."),
    }
    local ready = ReadyCooldowns()
    if ready then
        rows[#rows + 1] = {
            key = "cooldowns", label = CUI.L("Profession cooldowns"), done = ready == 0,
            note = ready > 0 and CUI.Lf("%d ready", ready) or nil,
            detail = CUI.L("Transmutes, Mooncloth and other long cooldowns ready on any of your characters. /ccd lists them."),
        }
    end
    return rows
end

local function Left()
    local left, total = 0, 0
    for _, row in ipairs(Rows()) do
        total = total + 1
        if not row.done then left = left + 1 end
    end
    return left, total
end

-------------------------------------------------------------------------------
--  Window
-------------------------------------------------------------------------------
local WIN_W = 360
local window
local lines = {}

local Refresh

local function Line(index)
    local line = lines[index]
    if line then return line end
    line = CreateFrame("Button", nil, window)
    line:SetHeight(Kit.ROW_H)
    line:SetPoint("TOPLEFT", 10, -(Kit.HEADER_H + 8) - (index - 1) * Kit.ROW_H)
    line:SetPoint("RIGHT", -10, 0)
    line.status = line:CreateFontString(nil, "OVERLAY")
    Kit.Font(line.status, Kit.TEXT_SIZE, "essentials")
    line.status:SetPoint("RIGHT")
    line.label = line:CreateFontString(nil, "OVERLAY")
    Kit.Font(line.label, Kit.TEXT_SIZE, "essentials")
    line.label:SetPoint("LEFT")
    line.label:SetPoint("RIGHT", line.status, "LEFT", -8, 0)
    line.label:SetJustifyH("LEFT")
    line:SetScript("OnEnter", function(self)
        if self.detail then CUI.ShowWidgetTooltip(self, self.detail) end
    end)
    line:SetScript("OnLeave", function() CUI.HideWidgetTooltip() end)
    line:SetScript("OnClick", function(self)
        if not self.manual then return end
        local ticks = Mine().ticks
        ticks[self.key] = not ticks[self.key] or nil
        Refresh()
    end)
    lines[index] = line
    return line
end

function Refresh()
    if not (window and window:IsShown()) then return end
    local P = Kit.Palette
    local rows = Rows()
    for i, row in ipairs(rows) do
        local line = Line(i)
        line.key, line.manual, line.detail = row.key, row.manual, row.detail
        line.label:SetText(row.label)
        line.label:SetTextColor(P.text[1], P.text[2], P.text[3])
        local colour = row.done and P.green or (row.note and P.amber or P.muted)
        line.status:SetText(row.done and CUI.L("Done") or (row.note or CUI.L("To do")))
        line.status:SetTextColor(colour[1], colour[2], colour[3])
        line:Show()
    end
    for i = #rows + 1, #lines do lines[i]:Hide() end
    local left = Left()
    window.foot:SetText(left == 0 and CUI.L("All done this week.") or CUI.Lf("%d left this week. Hover a line for details.", left))
    window:SetHeight(Kit.HEADER_H + 16 + #rows * Kit.ROW_H + 24)
end

local watch = CreateFrame("Frame")
watch:SetScript("OnEvent", function() Refresh() end)

local function Build()
    window = Kit.Window("CludesUIWeeklyChecklist", WIN_W, 240, CUI.L("Weekly Checklist"), { key = "essentials" })
    window.foot = window:CreateFontString(nil, "OVERLAY")
    Kit.Font(window.foot, Kit.SMALL_SIZE, "essentials")
    window.foot:SetPoint("BOTTOMLEFT", 10, 8)
    local muted = Kit.Palette.muted
    window.foot:SetTextColor(muted[1], muted[2], muted[3])
    window:HookScript("OnShow", function()
        for _, ev in ipairs({ "UPDATE_INSTANCE_INFO", "QUEST_TURNED_IN", "QUEST_LOG_UPDATE", "BAG_UPDATE_DELAYED" }) do
            watch:RegisterEvent(ev)
        end
        if RequestRaidInfo then RequestRaidInfo() end
        Refresh()
    end)
    window:HookScript("OnHide", function() watch:UnregisterAllEvents() end)
    window:Hide()
end

local function Toggle()
    if not window then Build() end
    window:SetShown(not window:IsShown())
end

SLASH_CUIWEEKLY1 = "/cweekly"
SlashCmdList.CUIWEEKLY = Toggle

-------------------------------------------------------------------------------
--  Login reminder (level 60, once a session; raid info arrives a moment late)
-------------------------------------------------------------------------------
local reminded = false
local function Remind()
    if reminded or not (Enabled() and Get("remind")) then return end
    if (UnitLevel("player") or 0) < MAX_LEVEL then return end
    reminded = true
    local left, total = Left()
    if left == 0 then return end
    CUI.Print("|cff4cc9f0" .. CUI.L("Weekly Checklist:") .. "|r " .. CUI.Lf("%1$d of %2$d left this week. /cweekly to see them.", left, total))
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then
        if RequestRaidInfo then RequestRaidInfo() end
        C_Timer.After(5, Remind)
    end
end)

local function Apply()
    events:UnregisterAllEvents()
    if Enabled() and Get("remind") then events:RegisterEvent("PLAYER_ENTERING_WORLD") end
end

CUI._WeeklyChecklist = {
    Get = Get, Cfg = Cfg, Apply = Apply, Rows = Rows, Left = Left, Toggle = Toggle, Remind = Remind,
    Window = function() return window end,
}

F.Start(Apply)
