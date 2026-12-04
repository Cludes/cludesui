-- Group Quest LFM (CludesUIForeverEssentials_GroupQuests.lua, Forever):
-- the log holds two group quests (one done) and a solo one; /clfm opens the
-- chat box for the LookingForGroup channel with an LFM line for the one not
-- done; without that channel it uses General; with no group quests it says so.
local CUI = rawget(_G, "CludesUI")
local GQ = CUI._GroupQuests
if not GQ then
    OUT:write("== no Group Quests on this client\n")
    return
end
local log = {
    { title = "Westfall", isHeader = true },
    { title = "The Defias Brotherhood", questID = 166, level = 22, suggestedGroup = 5 },
    { title = "Patrolling Westfall", questID = 102, level = 14 },
    { title = "Keeper of the Flame", questID = 300, level = 20, suggestedGroup = 3 },
}
local done = { [300] = true }
C_QuestLog.GetNumQuestLogEntries = function() return #log end
C_QuestLog.GetInfo = function(i) return log[i] end
C_QuestLog.IsComplete = function(id) return done[id] == true end
GetNumGroupMembers = function() return 2 end
local channels = { 1, "General - Westfall", false, 4, "LookingForGroup", false }
GetChannelList = function() return unpack(channels) end
local opened
ChatFrameUtil = ChatFrameUtil or {}
ChatFrameUtil.OpenChat = function(text) opened = text end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Report(label)
    OUT:write(("== %s: chat box %q | %s\n"):format(label, opened or "", table.concat(said, " / ")))
    opened = nil
    wipe(said)
end
GQ.Post()
Report("in LookingForGroup")
channels = { 1, "General - Westfall", false }
GQ.Post()
Report("no LFG channel")
done[166] = true
GQ.Post()
Report("all done")
CUI.Print = oldPrint

-- A log full of long group quest names: the line stays inside a chat line's
-- 255 characters and ends "and N more".
local long = {}
for i = 1, 14 do
    long[i] = { title = "The Very Long Elite Group Quest Number " .. i, level = 40 + i, size = 5 }
end
local text = GQ.LfmText(long)
OUT:write(("== long log: %d characters, ends %q\n"):format(#text, text:sub(-60)))
