-- Run summary: a key already running when counting begins (a reload, or the
-- option turned on mid-key) is marked, since earlier numbers are missing.
local CUI = rawget(_G, "CludesUI")
local mod = CUI._ModuleNS.CludesUIMythicTimer
if not (mod and mod.RS_Apply and CUI._MythicRuns) then OUT:write("no run summary\n") return end
C_ChallengeMode = C_ChallengeMode or {}
C_ChallengeMode.GetChallengeCompletionInfo = function()
    return { mapChallengeModeID = 1, level = 10, time = 1000, onTime = true, members = {} }
end
local db = _G._CUMT_AceDB
db.profile.runSummary = db.profile.runSummary or {}
db.profile.runSummary.enabled = true
local function Run(midKey)
    C_ChallengeMode.IsChallengeModeActive = function() return midKey end
    mod.RS_Apply()
    if not midKey then HARNESS_FIRE_EVENT("CHALLENGE_MODE_START") end
    HARNESS_FIRE_EVENT("CHALLENGE_MODE_COMPLETED")
    HARNESS_ADVANCE(5)
    local runs = mod.RS_GetRuns()
    OUT:write(midKey and "mid-key" or "from start", ": runs=", #runs,
        " startedLate=", tostring((runs[1] or runs[#runs] or {}).startedLate), "\n")
    HARNESS_FIRE_EVENT("CHALLENGE_MODE_RESET")
    mod.RS_ClearHistory()
    HARNESS_FIRE_EVENT("CHALLENGE_MODE_START")
    HARNESS_FIRE_EVENT("CHALLENGE_MODE_RESET")
end
Run(true)
Run(false)
