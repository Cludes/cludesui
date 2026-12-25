-- Raid Lead reminders: a boss's own note is used even when an "any" note was
-- added before it.
local CUI = rawget(_G, "CludesUI")
local mod = CUI._ModuleNS.CludesUIRaidLead
if not (mod and mod.NoteFor) then OUT:write("no raid lead\n") return end
local notes = mod.ReminderSettings().notes
notes[#notes + 1] = { boss = "any", text = "everyone note" }
notes[#notes + 1] = { boss = "Ulgrax", text = "ulgrax note" }
OUT:write("Ulgrax: ", tostring(mod.NoteFor("Ulgrax")), "\n")
OUT:write("Other: ", tostring(mod.NoteFor("Other")), "\n")
