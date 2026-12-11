-- Discovery: the Library Books tab with every book carried (its states on the
-- right), and the nearby alert's chat line standing on top of the books of
-- Elwynn Forest.
local CUI = rawget(_G, "CludesUI")
if not (CUI and CUI.IS_FOREVER) then
    OUT:write("== not Forever\n")
    return
end
GetQuestDifficultyColor = function() return { r = 1, g = 0.82, b = 0 } end
local said = {}
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
-- No book held at first (the nearby alert), then every one (the tab);
-- standing in Elwynn Forest (1429) on top of every spot.
local held = 0
C_Item.GetItemCount = function() return held end
C_Map.GetBestMapForUnit = function() return 1429 end
C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.5, 0.5 end } end
C_Map.GetWorldPosFromMapPos = function() return 0, { GetXY = function() return 0, 0 end } end
IsPlayerMoving = function() return false end

local api = CUI._Discovery
api.Cfg().enabled = true
api.Apply()
HARNESS_ADVANCE(0.5)
OUT:write("== nearby chat:\n")
for _, line in ipairs(said) do
    OUT:write("  " .. line .. "\n")
end

local function Texts(frame, out)
    if not frame:IsShown() then return out end
    for _, region in ipairs({ frame:GetRegions() }) do
        if region.GetText and region:IsShown() then
            local text = region:GetText()
            if text and text ~= "" then out[#out + 1] = (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "#"):gsub("\n", " / ")) end
        end
    end
    for _, child in ipairs({ frame:GetChildren() }) do
        Texts(child, out)
    end
    return out
end
held = 1
SlashCmdList.CUIDISCOVERY("books")
HARNESS_ADVANCE(0.3)
local lines = Texts(_G.CludesUIDiscovery, {})
OUT:write(("== books tab (%d texts), first 30 after the tabs:\n"):format(#lines))
for index = 8, math.min(#lines, 37) do
    OUT:write("  " .. lines[index] .. "\n")
end
-- The goal states go through translation: with a translator that marks what
-- it is given, they read <...>.
local realL, realLf = CUI.L, CUI.Lf
CUI.L = function(s) return "<" .. s .. ">" end
CUI.Lf = function(fmt, ...) return "<" .. fmt:format(...) .. ">" end
_G.CludesUIDiscovery:Hide()
SlashCmdList.CUIDISCOVERY("books")
HARNESS_ADVANCE(0.3)
local marked = {}
for _, text in ipairs(Texts(_G.CludesUIDiscovery, {})) do
    if text:find("to go", 1, true) or text:find("Claimed", 1, true) or text:find("Ready to hand in", 1, true) or text:find(" or ", 1, true) then
        marked[#marked + 1] = text
    end
end
OUT:write("== goal states, marked translation: " .. table.concat(marked, " | ", 1, math.min(#marked, 4)) .. "\n")
CUI.L, CUI.Lf = realL, realLf
