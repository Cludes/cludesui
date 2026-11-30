if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_RestWarning.lua  (WoW Forever only)
--  Logout Rest Warning: starting to log out away from an inn or a city, while
--  still levelling, says so on screen and in chat during the countdown:
--  rested XP builds four times slower out here, so there is time to cancel
--  and walk to an inn.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("restWarning", { enabled = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local function Levelling()
    local level = UnitLevel("player") or 0
    local most = (GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion()) or 0
    if most <= 0 and GetMaxPlayerLevel then most = GetMaxPlayerLevel() or 0 end
    return most <= 0 or level < most
end

local function Check()
    if not Enabled() or IsResting() or not Levelling() then return false end
    local text = CUI.L("Not resting here: rested XP builds four times slower than at an inn or in a city.")
    CUI.Print("|cff4cc9f0" .. CUI.L("Logout:") .. "|r " .. text)
    if UIErrorsFrame then UIErrorsFrame:AddMessage(text, 1, 0.82, 0) end
    return true
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", Check)

local function Apply()
    events:UnregisterAllEvents()
    if Enabled() then events:RegisterEvent("PLAYER_CAMPING") end
end

CUI._RestWarning = { Get = Get, Cfg = Cfg, Apply = Apply, Check = Check }

F.Start(Apply)
