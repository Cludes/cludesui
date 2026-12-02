if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_LevelShot.lua  (WoW Forever only)
--  Level-Up Screenshot (off by default): a moment after each new level, once
--  the level-up glow and banner are on screen, the game takes a screenshot
--  (saved in the Screenshots folder, as the Print Screen key does).
-------------------------------------------------------------------------------
local THIS_ADDON, module = ...

local F = module.Feature("levelShot", { enabled = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local DELAY = 1.5 -- seconds after the level-up: the glow and banner are showing

local function Say(text)
    CUI.Print("|cff4cc9f0" .. CUI.L("Level-Up Screenshot:") .. "|r " .. CUI.SentenceCase(CUI.L(text)))
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function()
    C_Timer.After(DELAY, function()
        if Enabled() and Screenshot then Screenshot() end
    end)
end)

local Apply

-- If the game will not let addons take screenshots, the feature turns itself
-- off and says so once.
local blockWatch = CreateFrame("Frame")
blockWatch:SetScript("OnEvent", function(_, _, addon, func)
    if addon ~= THIS_ADDON or type(func) ~= "string" or not func:find("Screenshot", 1, true) then return end
    Cfg().enabled = false
    Apply()
    Say("The game does not let addons take screenshots, so it has been turned off.")
end)

function Apply()
    events:UnregisterAllEvents()
    blockWatch:UnregisterAllEvents()
    if not Enabled() then return end
    events:RegisterEvent("PLAYER_LEVEL_UP")
    blockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
    blockWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
end

CUI._LevelShot = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
