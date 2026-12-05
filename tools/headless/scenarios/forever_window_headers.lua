-- Forever tool windows share Kit.Header: an accent title, the line under it
-- and the close glyph. Opens Discovery, Professions, the Dungeon Journal,
-- Player History and PvP Statistics through their commands and reads each
-- one's header; the close glyph hides the window.
local CUI = rawget(_G, "CludesUI")
if not (CUI and CUI.IS_FOREVER) then
    OUT:write("== not Forever\n")
    return
end
-- The fake client has no quest difficulty colors; the game always returns one.
GetQuestDifficultyColor = function() return { r = 1, g = 0.82, b = 0 } end
-- The fake client's IsClampedToScreen always says no: remember SetClampedToScreen.
local frameMethods = getmetatable(CreateFrame("Frame")).__index
local clamped = setmetatable({}, { __mode = "k" })
local setClamped = frameMethods.SetClampedToScreen
frameMethods.SetClampedToScreen = function(self, on, ...)
    clamped[self] = on and true or nil
    if setClamped then return setClamped(self, on, ...) end
end
frameMethods.IsClampedToScreen = function(self) return clamped[self] == true end
for _, api in ipairs({ CUI._Discovery, CUI._Professions }) do
    if api and api.Cfg then
        api.Cfg().enabled = true
        if api.Apply then api.Apply() end
    end
end
local list = {
    { "CludesUIDiscovery", function() SlashCmdList.CUIDISCOVERY("") end },
    { "CludesUIProfessions", function() SlashCmdList.CUIPROF("") end },
    { "CludesUIJournal", function() SlashCmdList.CUIJOURNAL("") end },
    { "CludesUIPlayerHistory", function() SlashCmdList.CUIHISTORY("") end },
    { "CludesUIPvPStats", function() SlashCmdList.CUIPVP("stats") end },
}
for _, entry in ipairs(list) do
    local ok, err = pcall(entry[2])
    HARNESS_ADVANCE(0.1)
    local win = _G[entry[1]]
    local line = ("== %s: opened=%s"):format(entry[1], tostring(ok and win and win:IsShown()))
    if win then
        line = line .. (" title=%s header=%s clamped=%s"):format(tostring(win.title and win.title:GetText()),
            tostring(win.header ~= nil), tostring(win:IsClampedToScreen()))
        if win.close then
            win.close:GetScript("OnClick")(win.close, "LeftButton")
            line = line .. " closeHides=" .. tostring(not win:IsShown())
        else
            line = line .. " close=nil"
        end
    end
    if not ok then line = line .. " err=" .. tostring(err) end
    OUT:write(line .. "\n")
end
