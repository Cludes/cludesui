-- The Threat Meter: /cuitm's chat answers, and the preview rows (/cuitm test)
-- with their names and values.
local CUI = rawget(_G, "CludesUI")
if not (CUI and CUI.IS_FOREVER) then
    OUT:write("== not Forever\n")
    return
end
local said = {}
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Run(cmd)
    wipe(said)
    SlashCmdList.CLUDESUITHREAT(cmd)
    HARNESS_ADVANCE(0.3)
    OUT:write(("== /cuitm %s: %s\n"):format(cmd, table.concat(said, " | ")))
end

local api = CUI._ThreatMeter
Run("test")
api.Cfg().enabled = true
api.Apply()
HARNESS_ADVANCE(0.3)
Run("test")
HARNESS_ADVANCE(0.3)
local win = _G.CludesUIThreatMeterFrame
OUT:write(("== meter shown=%s title=%s\n"):format(tostring(win and win:IsShown()), tostring(win and win.title:GetText())))
for index, row in ipairs(win and win.rows or {}) do
    if row:IsShown() then
        OUT:write(("  row %d: %s | %s | fill %.0f\n"):format(index, tostring(row.label:GetText()), tostring(row.value:GetText()), row.fill:GetValue()))
    end
end
Run("focus")
Run("target")
Run("pets")
Run("pets")
Run("reset")
Run("help")
