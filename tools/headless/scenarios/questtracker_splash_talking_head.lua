-- Closing the What's New splash lets the talking heads play again: Blizzard
-- holds them back while the splash is up, and the tracker's OnHide in place of
-- Blizzard's has to release them.
local CUI = rawget(_G, "CludesUI")
local mod = CUI and CUI._ModuleNS and CUI._ModuleNS.CludesUIQuestTracker
if not (mod and mod.EQT and mod.EQT.InitQoL) then OUT:write("== no quest tracker\n") return end
local deferred
-- The underscored name is not a game function (the fake client would make one up).
rawset(_G, "C_TalkingHead_SetConversationsDeferred", false)
C_TalkingHead = { SetConversationsDeferred = function(v) deferred = v end }
local splash = CreateFrame("Frame", "SplashFrame")
mod.EQT.InitQoL()
C_TalkingHead.SetConversationsDeferred(true) -- what Blizzard's OnShow does
splash:GetScript("OnHide")(splash)
OUT:write("== after closing the splash, talking heads held back: " .. tostring(deferred) .. "\n")
