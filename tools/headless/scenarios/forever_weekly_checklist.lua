-- Weekly Checklist (CludesUIForeverEssentials_WeeklyChecklist.lua, Forever):
-- a fresh week shows everything to do (raids "opens 9 December" before that
-- date); the weekly quest turned in, saved to Onyxia, carrying the amulet and
-- the PvP line ticked by hand tick those off; the hand tick clears after the
-- weekly reset; the login reminder at level 60 says how many are left, and
-- below 60 says nothing. The window opens with one line per row.
local CUI = rawget(_G, "CludesUI")
local WC = CUI._WeeklyChecklist
if not WC then
    OUT:write("== no Weekly Checklist on this client\n")
    return
end
local questDone, saved, amulet, level = false, {}, 0, 60
local clock = time({ year = 2026, month = 12, day = 1, hour = 12 })
local realTime = time
time = function(t) if t then return realTime(t) end return clock end
C_QuestLog.IsQuestFlaggedCompleted = function(id) return id == 96076 and questDone end
C_QuestLog.IsOnQuest = function() return false end
GetNumSavedInstances = function() return #saved end
GetSavedInstanceInfo = function(i) return saved[i], 1, 400000, 1, true end
C_Item = C_Item or {}
C_Item.GetItemCount = function(id) return id == 16309 and amulet or 0 end
C_DateAndTime = C_DateAndTime or {}
C_DateAndTime.GetSecondsUntilWeeklyReset = function() return 3600 end
UnitLevel = function() return level end
CludesUIDB.weeklyChecklist = nil
local function Show(label)
    local out = {}
    for _, r in ipairs(WC.Rows()) do
        out[#out + 1] = r.label .. "=" .. (r.done and "done" or (r.note or "to do"))
    end
    OUT:write(("== %s: %s\n"):format(label, table.concat(out, ", ")))
end
Show("fresh week, 1 December")
-- The weekly quest in the log with one of its three items, then all three.
local objectives = {
    { text = "Felvine Seed: 1/1", finished = true },
    { text = "Ancient Memento: 0/1", finished = false },
    { text = "Earthstone Ring: 0/1", finished = false },
}
C_QuestLog.IsOnQuest = function(id) return id == 96076 end
C_QuestLog.GetQuestObjectives = function(id) return id == 96076 and objectives or {} end
local function QuestRow(label)
    local r = WC.Rows()[1]
    OUT:write(("== %s: %s | %s\n"):format(label, tostring(r.note), (r.detail:gsub("\n", " / "))))
end
QuestRow("quest in the log, 1 item")
objectives[2].finished, objectives[3].finished = true, true
QuestRow("all items")
C_QuestLog.IsOnQuest = function() return false end
-- Attunement step: an Alliance character with A Crumpled Up Note and an
-- older chain quest in the log, no amulet yet.
local savedAmulet = amulet
amulet = 0
UnitFactionGroup = function() return "Alliance" end
local log = { { title = "Burning Steppes", isHeader = true }, { title = "Marshal Windsor" }, { title = "A Crumpled Up Note" }, { title = "Some Other Quest" } }
C_QuestLog.GetNumQuestLogEntries = function() return #log end
C_QuestLog.GetInfo = function(i) return log[i] end
for _, r in ipairs(WC.Rows()) do
    if r.key == "attune" then OUT:write(("== attunement: %s | %s\n"):format(tostring(r.note), (r.detail:gsub("\n", " / ")))) end
end
amulet = savedAmulet
clock = time({ year = 2026, month = 12, day = 10, hour = 12 })
questDone, saved, amulet = true, { "Onyxia's Lair" }, 1
local guid = UnitGUID("player") or "?"
CludesUIDB.weeklyChecklist = { [guid] = { ticks = { pvp = true }, resetAt = clock + 3600 } }
Show("10 December, quest done, saved to Onyxia, amulet, PvP ticked")
clock = clock + 7200
Show("after the weekly reset (quest and raid flags as the game says)")
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
WC.Remind()
OUT:write("== login reminder at 60: " .. (said[1] or "nothing") .. "\n")
CUI.Print = oldPrint
-- Two other characters: one at 60 that did the quest and Onyxia before this
-- week's reset (so only the attunement still counts), one fresh this week
-- with everything done, and a level 30 alt that is not listed.
local function Snap(name, level, resetAt, doneKeys)
    local rows = {}
    for _, key in ipairs({ "quest", "pvp", "The Barrow Deeps", "Hyjal Summit", "Onyxia's Lair", "attune" }) do
        rows[#rows + 1] = { key = key, label = key, done = doneKeys[key] or nil }
    end
    return { snap = { name = name, class = "MAGE", level = level, at = clock - 86400, resetAt = resetAt, rows = rows }, ticks = {} }
end
local all = { quest = true, pvp = true, ["The Barrow Deeps"] = true, ["Hyjal Summit"] = true, ["Onyxia's Lair"] = true, attune = true }
CludesUIDB.weeklyChecklist["Player-1-OLDWEEK"] = Snap("Frostbolt", 60, clock - 60, { quest = true, ["Onyxia's Lair"] = true, attune = true })
CludesUIDB.weeklyChecklist["Player-1-THISWEEK"] = Snap("Healz", 60, clock + 86400, all)
CludesUIDB.weeklyChecklist["Player-1-LOWBIE"] = Snap("Lowbie", 30, clock + 86400, {})
local alts = {}
for _, a in ipairs(WC.Alts()) do alts[#alts + 1] = ("%s %d left"):format(a.name, a.left) end
OUT:write("== other characters: " .. table.concat(alts, ", ") .. "\n")
WC.Toggle()
local win = WC.Window()
local shown = 0
for _, child in ipairs({ win:GetChildren() }) do
    if child:IsObjectType("Button") and child:IsShown() and child.label then shown = shown + 1 end
end
OUT:write(("== window shown %s, %d lines, foot: %s\n"):format(tostring(win:IsShown()), shown, tostring(win.foot:GetText())))
UnitResistance = function(_, school) if school == 2 then return 0, 85, 85, 0 end return 0, 0, 0, 0 end
for _, r in ipairs(WC.Rows()) do
    if r.key == "Onyxia's Lair" or r.key == "Hyjal Summit" then
        OUT:write(("== %s detail: %s\n"):format(r.key, (r.detail:gsub("\n", " | "))))
    end
end
local broker = WC.Broker()
if broker then
    HARNESS_FIRE_EVENT("QUEST_TURNED_IN", 96076, 0, 0)
    local tip = {}
    local fakeTip = {
        AddLine = function(_, t) tip[#tip + 1] = t end,
        AddDoubleLine = function(_, l, r) tip[#tip + 1] = l .. "=" .. r end,
    }
    broker.OnTooltipShow(fakeTip)
    OUT:write(("== data broker text: %s | tooltip: %s\n"):format(tostring(broker.text), table.concat(tip, ", ")))
else
    OUT:write("== no data broker\n")
end
time = realTime
