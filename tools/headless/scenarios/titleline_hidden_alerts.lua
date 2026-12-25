-- Title Line alerts: nothing is announced about a line that is hidden, and
-- showing it again announces nothing old.
local CUI = rawget(_G, "CludesUI")
local mod = CUI._ModuleNS.CludesUITitleLine
local db = rawget(_G, "CludesUITitleLineDB")
if not (mod and db) then OUT:write("no title line\n") return end
local top, low = { key = "top", label = "0.1%" }, { key = "low", label = "1%" }
local gaps
mod.Data = { season = { slug = "s" } }
mod.Fmt = tostring
mod.Context = function()
    return {
        history = { actual = 1 },
        subject = { name = "Me" },
        regionKey = "eu",
        now = 0,
        summary = {
            tiers = {
                { tier = top, gap = gaps[1], lineNow = 3000 },
                { tier = low, gap = gaps[2], lineNow = 2000 },
            },
        },
    }
end
local said = {}
mod.Print = function(t) said[#said + 1] = t end
local function Check(label, a, b)
    gaps = { a, b }
    mod.CheckAlerts()
    OUT:write(label, ": ", table.concat(said, " / "), "\n")
    wipe(said)
end
db.alerts, db.alertState, db.hidden = true, {}, { low = true }
Check("first look, below both", 10, 10)
Check("passed both, 1% hidden", -1, -1)
db.hidden.low = nil
Check("1% shown again", -1, -1)
Check("fell below both", 10, 10)
