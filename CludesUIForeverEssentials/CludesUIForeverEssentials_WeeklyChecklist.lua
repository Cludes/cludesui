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
--  character in CludesUIDB.weeklyChecklist[guid], with a copy of each level
--  60's rows (.snap) so the window lists your other characters too.
--  A data broker, "CludesUI Weekly", puts "Weekly 3 left" on any data bar.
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

local FIRE = 2 -- UnitResistance school index

-- 2d 5h / 5h 20m / 12m
local function Duration(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    local days, hours, minutes = math.floor(seconds / 86400), math.floor(seconds % 86400 / 3600), math.floor(seconds % 3600 / 60)
    if days > 0 then return ("%dd %dh"):format(days, hours) end
    if hours > 0 then return ("%dh %dm"):format(hours, minutes) end
    return ("%dm"):format(math.max(1, minutes))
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

-- The Drakefire Amulet chains as Blizzard's raid overview lists them, in
-- order (a title matches the start of a quest's name, so the four Test of
-- Skulls quests are one step).
local ATTUNEMENT = {
    Alliance = { "Dragonkin Menace", "The True Masters", "Marshal Windsor", "Abandoned Hope", "A Crumpled Up Note",
        "A Shred of Hope", "Jail Break!", "Stormwind Rendezvous", "The Great Masquerade", "The Dragon's Eye", "Drakefire Amulet" },
    Horde = { "Blood and Thunder", "Warlord's Command", "For the Horde!", "What the Wind Carries", "The Champion of the Horde",
        "The Testament of Rexxar", "Oculus Illusions", "Emberstrife", "The Test of Skulls", "Ascension",
        "Blood of the Black Dragon Champion" },
}

-- The furthest attunement quest in your log: step, steps in all, its title.
local function AttunementStep()
    local chain = ATTUNEMENT[UnitFactionGroup("player") or ""]
    if not chain or not C_QuestLog.GetNumQuestLogEntries then return nil end
    local best, bestTitle
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        local title = info and not info.isHeader and Plain(info.title)
        if type(title) == "string" then
            local lower = title:lower()
            for step, name in ipairs(chain) do
                if lower:sub(1, #name) == name:lower() and (not best or step > best) then best, bestTitle = step, title end
            end
        end
    end
    if best then return best, #chain, bestTitle end
end

-- Every row: { key, label, done, detail, manual, note }.
local function Rows()
    local rows = {}
    local quest = C_QuestLog.IsQuestFlaggedCompleted(WEEKLY_QUEST)
    local inLog = C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(WEEKLY_QUEST)
    local note = (not quest and inLog) and CUI.L("In your log") or nil
    local detail = CUI.L("Pix Xizzix in Booty Bay wants one item from each Dire Maul wing (East, West and North). The satchel holds 10 to 100 gold.")
    -- In the log: how many of its items you have, and each one's line.
    if not quest and inLog and C_QuestLog.GetQuestObjectives then
        local objectives = C_QuestLog.GetQuestObjectives(WEEKLY_QUEST) or {}
        local have, lines = 0, {}
        for _, objective in ipairs(objectives) do
            if objective.finished then have = have + 1 end
            if type(objective.text) == "string" and objective.text ~= "" then lines[#lines + 1] = objective.text end
        end
        if #objectives > 0 then
            note = have == #objectives and CUI.L("Ready to hand in") or CUI.Lf("%1$d of %2$d items", have, #objectives)
            if #lines > 0 then detail = detail .. "\n\n" .. table.concat(lines, "\n") end
        end
    end
    rows[#rows + 1] = {
        key = "quest", label = CUI.L("Weekly quest: In Demand"), done = quest and true or false,
        note = note,
        detail = detail,
    }
    rows[#rows + 1] = {
        key = "pvp", label = CUI.L("PvP season journey tasks"), done = Mine().ticks.pvp and true or false, manual = true,
        detail = CUI.L("The season's weekly PvP tasks give Honor and Rank Points. See them on the Character window's PvP tab. Click to tick this off; it clears at the weekly reset."),
    }
    local open = time() >= RAIDS_OPEN
    for _, raid in ipairs(RAIDS) do
        local saved, reset = SavedTo(raid)
        local detail = saved and CUI.Lf("You are saved. The lockout ends in %s.", Duration(reset))
            or CUI.L("Ticked once you are saved to it this week. Raids reset weekly.")
        if raid == "Onyxia's Lair" then
            local fire = Plain(select(2, UnitResistance("player", FIRE)))
            if fire then detail = detail .. "\n" .. CUI.Lf("Your fire resistance: %d. Guides recommend some for her fire breath.", fire) end
        end
        rows[#rows + 1] = {
            key = raid, label = CUI.L(raid), done = saved,
            note = (not saved and not open) and CUI.L("Opens 9 December") or nil,
            detail = detail,
        }
    end
    local amulet = (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(DRAKEFIRE_AMULET, true)) or 0
    local attuneDetail = CUI.L("Every raider needs the Drakefire Amulet to enter Onyxia's Lair. Alliance start with Dragonkin Menace in the Burning Steppes; Horde start with Blood and Thunder in Kargath.")
    local attuneNote
    if amulet == 0 then
        local step, total, title = AttunementStep()
        if step then
            attuneNote = CUI.Lf("Step %1$d of %2$d", step, total)
            attuneDetail = attuneDetail .. "\n\n" .. CUI.Lf("In your log: %s.", title)
        end
    end
    rows[#rows + 1] = {
        key = "attune", label = CUI.L("Onyxia attunement"), done = amulet > 0,
        note = attuneNote,
        detail = attuneDetail,
    }
    local ready = ReadyCooldowns()
    if ready then
        rows[#rows + 1] = {
            key = "cooldowns", label = CUI.L("Profession cooldowns"), done = ready == 0,
            note = ready > 0 and CUI.Lf("%d ready", ready) or nil,
            detail = CUI.L("Transmutes, Mooncloth and other long cooldowns that are ready on any of your characters. /ccd lists them."),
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
--  Your other characters: each level 60 keeps a copy of its rows (not the
--  account-wide cooldowns) as of its last login, so the window can say how
--  much each still has to do. Past that character's weekly reset, everything
--  but the attunement counts as to do again.
-------------------------------------------------------------------------------
local ONCE = { attune = true }

local function Snapshot()
    local level = UnitLevel("player") or 0
    if level < MAX_LEVEL then return end
    local entry = Mine()
    local snap = { name = UnitName("player"), class = select(2, UnitClass("player")), level = level, at = time(), resetAt = entry.resetAt, rows = {} }
    for _, row in ipairs(Rows()) do
        if row.key ~= "cooldowns" then snap.rows[#snap.rows + 1] = { key = row.key, label = row.label, done = row.done or nil } end
    end
    entry.snap = snap
end

-- { name, class, left, total, todo = { labels } } for every other level 60.
local function Alts()
    local me = UnitGUID("player")
    local now = time()
    local list = {}
    for guid, entry in pairs(CludesUIDB.weeklyChecklist or {}) do
        local snap = type(entry) == "table" and entry.snap
        if guid ~= me and snap and (snap.level or 0) >= MAX_LEVEL then
            local expired = snap.resetAt and now >= snap.resetAt
            local todo = {}
            for _, row in ipairs(snap.rows or {}) do
                local done = row.done and (ONCE[row.key] or not expired)
                if not done then todo[#todo + 1] = row.label end
            end
            list[#list + 1] = { name = snap.name or "?", class = snap.class, left = #todo, total = #(snap.rows or {}), todo = todo }
        end
    end
    table.sort(list, function(a, b) return a.left > b.left or (a.left == b.left and a.name < b.name) end)
    return list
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
    local count = #rows
    local alts = Alts()
    if #alts > 0 then
        count = count + 1
        local heading = Line(count)
        heading.key, heading.manual, heading.detail = nil, nil, nil
        heading.label:SetText(CUI.L("Your other characters"))
        local accentR, accentG, accentB = Kit.Accent()
        heading.label:SetTextColor(accentR, accentG, accentB)
        heading.status:SetText("")
        heading:Show()
        for _, alt in ipairs(alts) do
            count = count + 1
            local line = Line(count)
            line.key, line.manual = nil, nil
            line.detail = alt.left == 0 and CUI.L("Everything done this week.")
                or (CUI.L("Still to do:") .. "\n" .. table.concat(alt.todo, "\n"))
            local cc = alt.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[alt.class]
            line.label:SetText(alt.name)
            if cc then line.label:SetTextColor(cc.r, cc.g, cc.b) else line.label:SetTextColor(P.text[1], P.text[2], P.text[3]) end
            local colour = alt.left == 0 and P.green or P.amber
            line.status:SetText(alt.left == 0 and CUI.L("Done") or CUI.Lf("%d left", alt.left))
            line.status:SetTextColor(colour[1], colour[2], colour[3])
            line:Show()
        end
    end
    for i = count + 1, #lines do lines[i]:Hide() end
    local left = Left()
    local foot = left == 0 and CUI.L("All done this week.") or CUI.Lf("%d left this week. Hover a line for details.", left)
    local resetAt = Mine().resetAt
    if resetAt and resetAt > time() then foot = foot .. " " .. CUI.Lf("Resets in %s.", Duration(resetAt - time())) end
    window.foot:SetText(foot)
    window:SetHeight(Kit.HEADER_H + 16 + count * Kit.ROW_H + 24)
    Snapshot()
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
    CUI.Print("|cff4cc9f0" .. CUI.L("Weekly Checklist:") .. "|r " .. CUI.Lf("%1$d of %2$d weekly tasks left. Type /cweekly to see them.", left, total))
end

-------------------------------------------------------------------------------
--  Data broker "CludesUI Weekly": "Weekly 3 left" for any data bar (the Info
--  Bar's Data Broker block, or another addon's bar). Hover lists the rows,
--  click opens the window.
-------------------------------------------------------------------------------
local broker
local function BrokerText()
    local left = Left()
    return left == 0 and CUI.L("Weekly done") or CUI.Lf("Weekly %d left", left)
end

local function UpdateBroker()
    if broker then broker.text = BrokerText() end
end

local function MakeBroker()
    if broker then return end
    local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
    if not LDB then return end
    broker = LDB:NewDataObject("CludesUI Weekly", {
        type = "data source",
        label = CUI.L("Weekly"),
        icon = "Interface\\Icons\\INV_Misc_Note_01",
        text = BrokerText(),
        OnClick = function() Toggle() end,
        OnTooltipShow = function(tt)
            tt:AddLine(CUI.L("Weekly Checklist"))
            for _, row in ipairs(Rows()) do
                local status = row.done and CUI.L("Done") or (row.note or CUI.L("To do"))
                if row.done then
                    tt:AddDoubleLine(row.label, status, 0.9, 0.9, 0.9, 0.37, 0.77, 0.42)
                else
                    tt:AddDoubleLine(row.label, status, 0.9, 0.9, 0.9, 1, 0.7, 0.25)
                end
            end
            tt:AddLine(CUI.L("Click to open the checklist."), 0.64, 0.68, 0.71)
        end,
    })
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then
        if RequestRaidInfo then RequestRaidInfo() end
        C_Timer.After(5, function()
            Snapshot()
            Remind()
            UpdateBroker()
        end)
    elseif event == "PLAYER_LOGOUT" then
        Snapshot()
    else
        UpdateBroker()
    end
end)

local function Apply()
    events:UnregisterAllEvents()
    if not Enabled() then return end
    MakeBroker()
    UpdateBroker()
    for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT", "UPDATE_INSTANCE_INFO", "QUEST_TURNED_IN", "BAG_UPDATE_DELAYED" }) do
        events:RegisterEvent(ev)
    end
end

CUI._WeeklyChecklist = {
    Get = Get, Cfg = Cfg, Apply = Apply, Rows = Rows, Left = Left, Toggle = Toggle, Remind = Remind,
    Snapshot = Snapshot, Alts = Alts,
    Window = function() return window end,
    Broker = function() return broker end,
}

F.Start(Apply)
