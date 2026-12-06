-- Professions: a level 20 miner at 125 / 150 is ready for Expert. /cprof rank
-- prints the Rank Alert line; /cprof opens the window (Next rank and its
-- state). Then at 40 / 75, not ready yet.
local CUI = rawget(_G, "CludesUI")
local PR = CUI._Professions
if not (PR and CUI.IS_FOREVER) then
    OUT:write("== no Professions on this client\n")
    return
end
GetQuestDifficultyColor = function() return { r = 1, g = 0.82, b = 0 } end
local skill, max = 125, 150
GetProfessions = function() return 1 end
GetProfessionInfo = function() return "Mining", 136248, skill, max, 0, 0, 186 end
UnitLevel = function() return 20 end
local said = {}
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
PR.Cfg().enabled = true
PR.Cfg().rankAlert = false
PR.Apply()

local function Window(label)
    wipe(said)
    SlashCmdList.CUIPROF("rank")
    OUT:write("== " .. label .. " rank alert: " .. table.concat(said, " | ") .. "\n")
    local win = _G.CludesUIProfessions
    if win and win:IsShown() then win:Hide() end
    SlashCmdList.CUIPROF("")
    win = _G.CludesUIProfessions
    local out = {}
    local function Walk(frame)
        for _, region in ipairs({ frame:GetRegions() }) do
            local text = region.GetText and region:IsShown() and region:GetText()
            if text and (text:find("Next rank") or text:find("Ready") or text:find("At skill") or text:find("ready") or text:find("at skill")) then
                out[#out + 1] = (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
            end
        end
        for _, child in ipairs({ frame:GetChildren() }) do
            Walk(child)
        end
    end
    if win then Walk(win) end
    OUT:write("   window: " .. table.concat(out, " / ") .. "\n")
end

Window("125 / 150")
skill, max = 40, 75
Window("40 / 75")
