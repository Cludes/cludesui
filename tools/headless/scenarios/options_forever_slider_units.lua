-- Forever Tools options: the sliders whose unit is in their label (the value
-- box shows a bare number). Opens each page and lists the matching labels.
local CUI = rawget(_G, "CludesUI")
if not (CUI and CUI.IS_FOREVER) then
    OUT:write("== not Forever\n")
    return
end
local WANT = { "Low Health Below", "Warn When Behind By", "Quest Area Opacity", "Keep on Nearby List For", "Background Opacity (%)" }
local seen
local function Labels(frame, out)
    for _, region in ipairs({ frame:GetRegions() }) do
        local text = region.GetText and region:GetText()
        if type(text) == "string" then
            for _, want in ipairs(WANT) do
                if text:find(want, 1, true) == 1 and not seen[text] then
                    seen[text] = true
                    out[#out + 1] = text
                end
            end
        end
    end
    for _, child in ipairs({ frame:GetChildren() }) do
        Labels(child, out)
    end
    return out
end
for _, page in ipairs({ "Combat", "General", "PvP", "Loot" }) do
    CUI:SelectModule("CludesUIFriends")
    CUI:InvalidatePageCache()
    CUI:SelectModule("CludesUIForeverEssentials")
    CUI:SelectPage(page)
    seen = {}
    local found = Labels(CUI._scrollFrame, {})
    table.sort(found)
    OUT:write(("== %s: %s\n"):format(page, table.concat(found, " | ")))
end
