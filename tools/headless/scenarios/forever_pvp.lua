-- PvP: /cpvp chat answers, Kill on Sight, the Statistics count (one enemy,
-- then two) and the window's rows.
local CUI = rawget(_G, "CludesUI")
if not (CUI and CUI.IS_FOREVER) then
    OUT:write("== not Forever\n")
    return
end
local said = {}
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Run(cmd)
    wipe(said)
    SlashCmdList.CUIPVP(cmd)
    HARNESS_ADVANCE(0.2)
    OUT:write(("== /cpvp %s: %s\n"):format(cmd, table.concat(said, " | ")))
end
local api = CUI._PvP
api.Cfg().enabled = true
api.Apply()
HARNESS_ADVANCE(0.2)
Run("watch")
Run("watchlist")
Run("kos Grimbash")
local stats
Run("stats")
stats = _G.CludesUIPvPStats
OUT:write(("== stats: %s\n"):format(tostring(stats and stats.count:GetText())))
Run("kos Velra")
SlashCmdList.CUIPVP("stats")
SlashCmdList.CUIPVP("stats")
HARNESS_ADVANCE(0.2)
OUT:write(("== stats: %s\n"):format(tostring(stats.count:GetText())))
Run("watch Tamsin Vale: ninja looted")
Run("watchlist")
Run("watch Tamsin Vale")

-- The list rows are secure target buttons: open the window, step to the
-- Kill on Sight tab (Grimbash and Velra), read a row's click setup.
SlashCmdList.CUIPVP("")
local pvpWin = _G.CludesUIPvP
local nextTab
for _, child in ipairs({ pvpWin:GetChildren() }) do
    if child.t and child.t:GetText() == ">" then nextTab = child end
end
nextTab:GetScript("OnClick")(nextTab)
nextTab:GetScript("OnClick")(nextTab)
for _, child in ipairs({ pvpWin:GetChildren() }) do
    if child:IsShown() and child.GetAttribute and child:GetAttribute("type1") == "macro" then
        OUT:write(("== row %s: useOnKeyDown %s, macro %s" .. string.char(10)):format(tostring(child.player),
            tostring(child:GetAttribute("useOnKeyDown")), (tostring(child:GetAttribute("macrotext1")):gsub(string.char(10), " / "))))
        break
    end
end
