-- Option wording: no label or tooltip leans on the one before it with "Also ..."
-- (each says what it does on its own). Builds every Forever Essentials page
-- (Forever) or a few retail pages, walks the shown text and the row tooltips,
-- and lists anything that still starts with "Also" or ends "Also /command.".
local CUI = rawget(_G, "CludesUI")
CUI:Show()
HARNESS_ADVANCE(0.2)

local bad, seen = {}, 0
local function Check(where, text)
    if type(text) ~= "string" or text == "" then return end
    seen = seen + 1
    if text:find("^Also ") or text:find("%. Also /") or text:find("^Also try") then
        bad[#bad + 1] = where .. ": " .. text
    end
end
local function Walk(frame, where, depth)
    if depth > 14 or not frame then return end
    for _, region in ipairs({ frame:GetRegions() }) do
        if region.GetObjectType and region:GetObjectType() == "FontString" and region.GetText then
            Check(where, region:GetText())
        end
    end
    for _, child in ipairs({ frame:GetChildren() }) do
        if type(child) == "table" then
            for _, field in ipairs({ "tooltip", "_tooltip", "tooltipText", "desc" }) do
                Check(where, rawget(child, field))
            end
            Walk(child, where, depth + 1)
        end
    end
end

local pages
if CUI.IS_FOREVER then
    CUI:SelectModule("CludesUIForeverEssentials")
    pages = { "General", "Dungeons", "Questing", "Combat", "Gear", "Trinkets", "Trade", "Travel", "Threat", "Loot", "Macros", "Training", "PvP" }
    for _, page in ipairs(pages) do
        CUI:SelectPage(page)
        HARNESS_ADVANCE(0.1)
        Walk(CUI._mainFrame, page, 0)
    end
else
    CUI:SelectModule("CludesUIBags")
    HARNESS_ADVANCE(0.1)
    Walk(CUI._mainFrame, "Bags", 0)
end
OUT:write(("== texts checked %d, still leaning on Also: %d\n"):format(seen, #bad))
for _, line in ipairs(bad) do OUT:write("   " .. line .. "\n") end

-- The Trinket Menu window: no buttons for other addons under its tabs.
local TM = CUI._TrinketMenu
if TM then
    SlashCmdList.FOREVERTRINKETMENU("options")
    local o = TM.options
    OUT:write(("== Trinket Menu window: other-addon buttons %s, panel top %s\n"):format(
        tostring(o.omniccSplash ~= nil or o.pulseSplash ~= nil or o.omniccFold ~= nil),
        tostring(select(5, o.panels[o.currentTab or "general"]:GetPoint(1)))))
    o:Hide()
end
