-- Upgrade Calculator (CludesUIQoL/CUI_UpgradeCalc.lua): the character pane's
-- item level line before any scan, and every FontString's text on the pane.
local frame = rawget(_G, "CUIUpgCalcFrame")
OUT:write("== calc " .. tostring(frame ~= nil) .. "\n")
if not (frame and frame.charPane) then return end
local texts = {}
for _, region in ipairs({ frame.charPane:GetRegions() }) do
    if region.GetObjectType and region:GetObjectType() == "FontString" then
        local t = region:GetText()
        if t and t ~= "" then texts[#texts + 1] = t end
    end
end
table.sort(texts)
for _, t in ipairs(texts) do
    OUT:write("text " .. t .. "\n")
end
