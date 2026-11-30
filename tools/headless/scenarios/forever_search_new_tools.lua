-- Settings search on Forever: the words players use for the 1.7 tools (gold
-- seller, meeting stone, loot roll, lockout, roster, win rate, postal and
-- more) find those settings.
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
for _, q in ipairs({ "gold seller", "spam", "guild recruit", "meeting stone", "mounted", "loot roll", "lockout", "roster", "honorable kills", "win rate", "release spirit", "rep bar", "postal", "inn" }) do
    box:SetText(q)
    box:GetScript("OnTextChanged")(box)
    HARNESS_ADVANCE(0.3)
    local rows = Rows(CUI._mainFrame, {})
    OUT:write(("== %s: %d | %s\n"):format(q, #rows, table.concat(rows, " ; "):sub(1, 160)))
end
