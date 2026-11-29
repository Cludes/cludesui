-- Settings search: words players bring from other addons (questie, quest
-- helper, boss mods, dbm, bigwigs) find CludesUI's own settings for the same
-- job (quest giver pins on Forever, the Boss Timeline on retail).
local CUI = rawget(_G, "CludesUI")
CUI:Show()
HARNESS_ADVANCE(0.2)
local box = CUI._sidebarSearchBox
local function Rows(frame, out)
    for _, kid in ipairs({ frame:GetChildren() }) do
        if kid._label and kid._sub and kid:IsShown() then out[#out + 1] = (kid._label:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
        Rows(kid, out)
    end
    return out
end
for _, q in ipairs({ "questie", "quest helper", "boss mods", "dbm", "bigwigs" }) do
    box:SetText(q)
    box:GetScript("OnTextChanged")(box)
    HARNESS_ADVANCE(0.3)
    local rows = Rows(CUI._mainFrame, {})
    OUT:write(("== %s: %s\n"):format(q, table.concat(rows, " ; "):sub(1, 160)))
end
