-- Quest Item Hotkey with two quest items: the focused (super-tracked) quest's
-- item is the one on the key, and it follows the focus as it moves.
local db = rawget(_G, "_CUQT_DB")
if not db then OUT:write("== no quest tracker\n") return end
db.profile.questTracker.questItemHotkey = "F5"
local quests = { { questID = 11, item = "Torch" }, { questID = 22, item = "Net" } }
C_QuestLog.GetNumQuestLogEntries = function() return #quests end
C_QuestLog.GetInfo = function(i) return { questID = quests[i].questID } end
C_QuestLog.GetLogIndexForQuestID = function(id) for i, q in ipairs(quests) do if q.questID == id then return i end end end
C_QuestLog.GetQuestWatchType = function() return 0 end
GetQuestLogSpecialItemInfo = function(i) return "|Hitem:1|h[" .. quests[i].item .. "]|h" end
local focus = 0
C_SuperTrack.GetSuperTrackedQuestID = function() return focus end
local function Item() local b = rawget(_G, "CUI_QuestItemHotkeyBtn") return b and tostring(b:GetAttribute("item")) or "no button" end
HARNESS_FIRE_EVENT("PLAYER_REGEN_ENABLED")
OUT:write("== nothing focused: " .. Item() .. "\n")
focus = 22
HARNESS_FIRE_EVENT("SUPER_TRACKING_CHANGED")
HARNESS_ADVANCE(1)
OUT:write("== second quest focused: " .. Item() .. "\n")
focus = 11
HARNESS_FIRE_EVENT("SUPER_TRACKING_CHANGED")
HARNESS_ADVANCE(1)
OUT:write("== first quest focused: " .. Item() .. "\n")
