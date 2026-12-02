-- Grey Quest Note (CludesUIForeverEssentials_GreyQuests.lua, Forever): at
-- login the grey quests are only remembered; after a level-up the quests that
-- newly turned grey are named once (finished ones and old grey ones not);
-- a single new one reads as one sentence; off, nothing.
local CUI = rawget(_G, "CludesUI")
local GQ = CUI._GreyQuests
if not GQ then
    OUT:write("== no Grey Quest Note on this client\n")
    return
end
local level = 20
local log = {
    { questID = 1, title = "Old Grey Quest", level = 10 },
    { questID = 2, title = "Wanted: Gath'Ilzogg", level = 14 },
    { questID = 3, title = "The Collector", level = 15, done = true },
    { questID = 4, title = "Bounty on Murlocs", level = 16 },
    { questID = 5, title = "Report to Gryan", level = 17 },
}
local function Trivial(id)
    for _, q in ipairs(log) do
        if q.questID == id then return q.level < level - 6 end
    end
end
C_QuestLog.GetNumQuestLogEntries = function() return #log end
C_QuestLog.GetInfo = function(i) return log[i] end
C_QuestLog.IsQuestTrivial = Trivial
C_QuestLog.IsComplete = function(id) return log[id] and log[id].done or false end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Report(label)
    OUT:write(("== %s: %s\n"):format(label, #said > 0 and table.concat(said, " / ") or "(nothing)"))
    wipe(said)
end

OUT:write("== default on " .. tostring(GQ.Get("enabled")) .. "\n")
GQ.Apply()
HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD")
Report("login at 20 (Old Grey Quest grey already)")
level = 21
HARNESS_FIRE_EVENT("PLAYER_LEVEL_UP", 21)
HARNESS_TICK(0.1, 25)
Report("level 21")
level = 24
HARNESS_FIRE_EVENT("PLAYER_LEVEL_UP", 24)
HARNESS_TICK(0.1, 25)
Report("level 24 (two new, The Collector finished)")
level = 25
HARNESS_FIRE_EVENT("PLAYER_LEVEL_UP", 25)
HARNESS_TICK(0.1, 25)
Report("level 25 (nothing new)")
GQ.Cfg().enabled = false
GQ.Apply()
level = 27
HARNESS_FIRE_EVENT("PLAYER_LEVEL_UP", 27)
HARNESS_TICK(0.1, 25)
Report("off, level 27")
GQ.Cfg().enabled = nil
CUI.Print = oldPrint
