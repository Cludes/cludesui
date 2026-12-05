-- Discovery's Quest List and Rares tabs, and the Rare Alert card.
-- Opens each tab, prints the shown text, searches each one (a single match
-- and several), raises a test alert and a minimap vignette alert for a rare
-- whose level is a range.
local CUI = rawget(_G, "CludesUI")
if not (CUI and CUI.IS_FOREVER) then
    OUT:write("== not Forever\n")
    return
end
-- The fake client has no quest difficulty colors; the game always returns one.
GetQuestDifficultyColor = function() return { r = 1, g = 0.82, b = 0 } end
-- A minimap vignette for Terrowulf Packlord (levels 31-32, Ashenvale).
C_VignetteInfo = C_VignetteInfo or {}
C_VignetteInfo.GetVignetteInfo = function()
    return { objectGUID = "Creature-0-0-0-0-3792-0000000000", name = "Terrowulf Packlord", atlasName = "VignetteKill" }
end
C_VignetteInfo.GetVignettePosition = function()
    return { GetXY = function() return 0.5, 0.396 end }
end

CUI._Discovery.Cfg().enabled = true
CUI._Discovery.Apply()
CUI._QuestList.Apply()

local function Texts(frame, out)
    out = out or {}
    if not frame:IsShown() then return out end
    for _, region in ipairs({ frame:GetRegions() }) do
        if region.GetText and region:IsShown() then
            local text = region:GetText()
            if text and text ~= "" then out[#out + 1] = (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
        end
    end
    for _, child in ipairs({ frame:GetChildren() }) do
        Texts(child, out)
    end
    return out
end

local function Dump(label, limit)
    HARNESS_ADVANCE(0.3)
    HARNESS_ADVANCE(0.3)
    local win = _G.CludesUIDiscovery
    local lines = Texts(win)
    OUT:write(("== %s (%d texts)\n"):format(label, #lines))
    -- Skip the title, close glyph and the five tab labels.
    for index = 8, math.min(#lines, 7 + (limit or 40)) do
        OUT:write("  " .. lines[index]:gsub("\n", " / ") .. "\n")
    end
end

local function Search(text)
    for _, child in ipairs({ _G.CludesUIDiscovery.tools:GetChildren() }) do
        if child:IsShown() and child.GetText and child.SetText and child:GetObjectType() == "EditBox" then
            child:SetText(text)
            local handler = child:GetScript("OnTextChanged")
            if handler then handler(child, true) end
            return true
        end
    end
end

SlashCmdList.CUIDISCOVERY("quests")
Dump("quests, your zone")
Search("hogger")
Dump("quests, search hogger")
Search("the")
Dump("quests, search the", 6)
Search("")
SlashCmdList.CUIDISCOVERY("rares")
Dump("rares, your zone")
Search("mist howler")
Dump("rares, search mist howler")
Search("")

CUI._QuestList.TestAlert()
local card = _G.CludesUIRareAlert
OUT:write(("== test alert: %s | %s\n"):format(tostring(card and card.name:GetText()), tostring(card and card.detail:GetText())))
card:Hide()
HARNESS_FIRE_EVENT("VIGNETTE_MINIMAP_UPDATED", "vignette-1", true)
OUT:write(("== vignette alert: shown=%s %s | %s\n"):format(tostring(card:IsShown()), tostring(card.name:GetText()), tostring(card.detail:GetText())))
