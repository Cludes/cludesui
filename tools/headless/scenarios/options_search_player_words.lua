-- Settings search: game words and everyday names (heroism, cutscene, damage
-- numbers, new item, copy chat) find the rows that carry another name.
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
for _, q in ipairs({ "heroism", "time warp", "cutscene", "damage numbers", "new item", "copy chat", "damage meter" }) do
    box:SetText(q)
    box:GetScript("OnTextChanged")(box)
    HARNESS_ADVANCE(0.3)
    local rows = Rows(CUI._mainFrame, {})
    OUT:write(("== %s: %d | %s\n"):format(q, #rows, table.concat(rows, " ; "):sub(1, 200)))
end
