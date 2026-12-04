if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_AutoSummon.lua  (WoW Forever only)
--  Auto Accept Summon (off by default): a warlock's or meeting stone summon
--  is accepted for you after a short wait, never in combat, and chat says who
--  summoned you and where to. In combat the game's own prompt stays up, and
--  the summon is accepted once the fight ends if it is still waiting.
-------------------------------------------------------------------------------
local THIS_ADDON, module = ...

local F = module.Feature("autoSummon", { enabled = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local WAIT = 1.5 -- seconds before accepting, so a mistaken summon can be seen

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local events = CreateFrame("Frame")

local function Accept()
    if not Enabled() then return end
    if InCombatLockdown() or UnitAffectingCombat("player") then
        events:RegisterEvent("PLAYER_REGEN_ENABLED") -- try again when the fight ends
        return
    end
    local left = Plain(C_SummonInfo.GetSummonConfirmTimeLeft())
    if not (left and left > 0) then return end
    local who = Plain(C_SummonInfo.GetSummonConfirmSummoner())
    local where = Plain(C_SummonInfo.GetSummonConfirmAreaName())
    C_SummonInfo.ConfirmSummon()
    StaticPopup_Hide("CONFIRM_SUMMON")
    CUI.Print("|cff4cc9f0" .. CUI.L("Auto Summon:") .. "|r "
        .. CUI.Lf("Accepted %1$s's summon to %2$s.", who or CUI.L("someone"), where or CUI.L("somewhere")))
end

events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then events:UnregisterEvent("PLAYER_REGEN_ENABLED") end
    C_Timer.After(WAIT, Accept)
end)

local Apply

-- If the game will not let addons accept a summon, the feature turns itself
-- off and says so once.
local blockWatch = CreateFrame("Frame")
blockWatch:SetScript("OnEvent", function(_, _, addon, func)
    if addon ~= THIS_ADDON or type(func) ~= "string" or not func:find("ConfirmSummon", 1, true) then return end
    Cfg().enabled = false
    Apply()
    CUI.Print("|cff4cc9f0" .. CUI.L("Auto Summon:") .. "|r " .. CUI.L("The game does not let addons accept summons, so it has been turned off."))
end)

function Apply()
    events:UnregisterAllEvents()
    blockWatch:UnregisterAllEvents()
    if not Enabled() then return end
    events:RegisterEvent("CONFIRM_SUMMON")
    blockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
    blockWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
end

CUI._AutoSummon = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
