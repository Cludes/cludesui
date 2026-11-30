if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_BGRelease.lua  (WoW Forever only)
--  Release in Battlegrounds (off by default): dying in a battleground
--  releases your spirit straight away, so you are in the next graveyard wave.
--  A soulstone or any other way to come back where you fell keeps the
--  game's own choice up.
-------------------------------------------------------------------------------
local THIS_ADDON, module = ...

local F = module.Feature("bgRelease", { enabled = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local function InBattleground()
    local _, kind = IsInInstance()
    return kind == "pvp"
end

local function CanSelfRes()
    if C_DeathInfo and C_DeathInfo.GetSelfResurrectOptions then
        local options = C_DeathInfo.GetSelfResurrectOptions()
        if options and #options > 0 then return true end
    end
    return HasSoulstone and HasSoulstone() and true or false
end

local function Release()
    if not (Enabled() and InBattleground() and UnitIsDead("player")) then return end
    if CanSelfRes() then return end
    RepopMe()
end

local events = CreateFrame("Frame")
-- The death prompt is up a moment after PLAYER_DEAD.
events:SetScript("OnEvent", function() C_Timer.After(0.3, Release) end)

local Apply

-- If the game will not let addons release, the feature turns itself off and
-- says so once.
local blockWatch = CreateFrame("Frame")
blockWatch:SetScript("OnEvent", function(_, _, addon, func)
    if addon ~= THIS_ADDON or type(func) ~= "string" or not func:find("RepopMe", 1, true) then return end
    Cfg().enabled = false
    Apply()
    CUI.Print("|cff4cc9f0" .. CUI.L("Release in Battlegrounds:") .. "|r " .. CUI.L("The game does not let addons release your spirit, so it has been turned off."))
end)

function Apply()
    events:UnregisterAllEvents()
    blockWatch:UnregisterAllEvents()
    if not Enabled() then return end
    events:RegisterEvent("PLAYER_DEAD")
    blockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
    blockWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
end

CUI._BGRelease = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
