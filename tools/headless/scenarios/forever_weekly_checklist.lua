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
WC.Toggle()
local win = WC.Window()
local shown = 0
for _, child in ipairs({ win:GetChildren() }) do
    if child:IsObjectType("Button") and child:IsShown() and child.label then shown = shown + 1 end
end
OUT:write(("== window shown %s, %d lines, foot: %s\n"):format(tostring(win:IsShown()), shown, tostring(win.foot:GetText())))
time = realTime
