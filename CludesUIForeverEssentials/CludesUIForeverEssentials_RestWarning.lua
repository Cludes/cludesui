if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_RestWarning.lua  (WoW Forever only)
--  Logout Rest Warning: starting to log out or exit the game away from an
--  inn or a city, while still leveling, says so on screen and in chat during
--  the countdown: rested XP builds four times slower out here, so there is
--  time to cancel and walk to an inn. Nothing is said when your rested XP is
--  already full, since resting would add nothing.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("restWarning", { enabled = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local function Leveling()
    local level = UnitLevel("player") or 0
    local most = (GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion()) or 0
    if most <= 0 and GetMaxPlayerLevel then most = GetMaxPlayerLevel() or 0 end
    return most <= 0 or level < most
end

-- The on-screen line sits just above the logout countdown window (the game's
-- error text would land behind it) and goes when that window does.
local banner, watcher
local popupName = "CAMP" -- "QUIT" while exiting the game
local function CampPopup()
    return StaticPopup_FindVisible and StaticPopup_FindVisible(popupName) or nil
end

local function ShowBanner(text)
    if not banner then
        banner = CreateFrame("Frame", "CludesUIRestWarning", UIParent)
        banner:SetFrameStrata("DIALOG")
        banner:SetFrameLevel(100)
        banner:SetSize(420, 40)
        banner.text = banner:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        banner.text:SetAllPoints()
        banner.text:SetTextColor(1, 0.82, 0)
        banner.text:SetShadowOffset(1, -1)
        banner.text:SetWordWrap(true)
    end
    banner.text:SetText(text)
    banner:ClearAllPoints()
    local popup = CampPopup()
    if popup then
        banner:SetPoint("BOTTOM", popup, "TOP", 0, 8)
    else
        banner:SetPoint("CENTER", UIParent, "CENTER", 0, 220)
    end
    banner:Show()
    if watcher then watcher:Cancel() end
    local waited = 0
    watcher = C_Timer.NewTicker(0.25, function(self)
        waited = waited + 0.25
        if (popup and not popup:IsShown()) or (not popup and waited >= 20) then
            banner:Hide()
            self:Cancel()
            watcher = nil
        end
    end)
end

local function Check(_, event)
    if not Enabled() or IsResting() or not Leveling() then return false end
    local RF = CUI._RestedFull
    if RF and RF.IsFull and RF.IsFull() then return false end
    popupName = event == "PLAYER_QUITING" and "QUIT" or "CAMP"
    local text = CUI.L("You are not at an inn or in a city. You will earn less rested XP while logged out here.")
    CUI.Print("|cff4cc9f0" .. CUI.L("Rested XP:") .. "|r " .. text)
    ShowBanner(text)
    return true
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", Check)

local function Apply()
    events:UnregisterAllEvents()
    if Enabled() then
        events:RegisterEvent("PLAYER_CAMPING")
        events:RegisterEvent("PLAYER_QUITING") -- the game's own spelling
    end
end

CUI._RestWarning = { Get = Get, Cfg = Cfg, Apply = Apply, Check = Check }

F.Start(Apply)
