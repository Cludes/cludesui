-- Macro Manager's /cuimacros (Forever): on, it opens the Macros page; in
-- combat and after the switch is turned off it says why in chat.
local CUI = rawget(_G, "CludesUI")
local MM = CUI and CUI._MacroManager
if not (MM and CUI.IS_FOREVER) then
    OUT:write("== no Macro Manager on this client\n")
    return
end
local said, opened = {}, {}
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
CUI.NavigateToElementSettings = function(_, addon, page) opened[#opened + 1] = addon .. " > " .. page end
local combat = false
InCombatLockdown = function() return combat end
MM.Cfg().enabled = true
MM.Apply()
local function Run(label)
    wipe(said)
    wipe(opened)
    SlashCmdList.CUIMACROS("")
    OUT:write(("== %s: opened %s; said %s\n"):format(label, table.concat(opened, ", "), table.concat(said, " | ")))
end
Run("on")
combat = true
Run("in combat")
combat = false
MM.Cfg().enabled = false
MM.Apply()
Run("off")
