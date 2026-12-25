-- Raid Lead boss pace: the options page's Test button shows the bar and a second
-- press hides it; a real pull's bar is left alone.
local CUI = rawget(_G, "CludesUI")
local mod = CUI._ModuleNS.CludesUIRaidLead
if not (mod and mod.PaceSettings) then OUT:write("no raid lead\n") return end
local Test = mod.TestPace or mod.StartPace
local function Show(label)
    local bar = _G.CludesUIRaidLeadPace
    OUT:write(label, ": shown=", tostring(bar and bar:IsShown() and true or false), "\n")
end
local cfg = mod.PaceSettings()
cfg.enabled = true
cfg.targets = { { boss = "Alpha", seconds = 300 }, { boss = "Beta", seconds = 200 } }
Test("Alpha", 300)
Show("test")
Test("Alpha", 300)
Show("test pressed again")
Test("Alpha", 300)
Test("Beta", 200)
Show("another boss's test")
Test("Beta", 200)
Show("pressed again")
HARNESS_FIRE_EVENT("ENCOUNTER_START", 1, "Alpha", 16, 20)
Show("real pull")
Test("Alpha", 300)
Show("test during the pull")
HARNESS_FIRE_EVENT("ENCOUNTER_END", 1, "Alpha", 16, 20, 1)
Show("pull over")
Test("Alpha", 300)
HARNESS_FIRE_EVENT("ENCOUNTER_START", 1, "Alpha", 16, 20)
Test("Alpha", 300)
Show("pulled while testing, test pressed")
