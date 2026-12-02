if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_ReadyAlert.lua  (WoW Forever only)
--  Full Health and Mana Alert (off by default): after your health or mana
--  drops below 60% out of combat, a sound plays (and the game's taskbar icon
--  flashes) the moment both are full again, so you can eat and drink with
--  the game in the background. Optionally a chat line says so too.
--  Only out of combat; dying or a new fight cancels it.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("readyAlert", { enabled = false, chat = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local LOW = 0.6 -- below this share of health or mana the alert arms
local MANA = Enum and Enum.PowerType and Enum.PowerType.Mana or 0

local armed = false

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

-- Current and largest health and mana; nil when the game hides one.
local function Read()
    local hp, hpMax = Plain(UnitHealth("player")), Plain(UnitHealthMax("player"))
    local mp, mpMax = Plain(UnitPower("player", MANA)), Plain(UnitPowerMax("player", MANA))
    if not (hp and hpMax and mp and mpMax) or hpMax <= 0 then return nil end
    return hp, hpMax, mp, mpMax
end

local function Check()
    if InCombatLockdown() or UnitIsDeadOrGhost("player") then
        armed = false
        return
    end
    local hp, hpMax, mp, mpMax = Read()
    if not hp then return end
    local hasMana = mpMax > 0
    if hp < hpMax * LOW or (hasMana and mp < mpMax * LOW) then
        armed = true
        return
    end
    if armed and hp >= hpMax and (not hasMana or mp >= mpMax) then
        armed = false
        PlaySound(SOUNDKIT.READY_CHECK, "Master")
        if FlashClientIcon then FlashClientIcon() end
        if Get("chat") then
            local text = hasMana and "Your health and mana are full." or "Your health is full."
            CUI.Print("|cff4cc9f0" .. CUI.L("Ready:") .. "|r " .. CUI.SentenceCase(CUI.L(text)))
        end
    end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        armed = false
        return
    end
    Check()
end)

local function Apply()
    events:UnregisterAllEvents()
    armed = false
    if not Enabled() then return end
    events:RegisterUnitEvent("UNIT_HEALTH", "player")
    events:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
end

CUI._ReadyAlert = { Get = Get, Cfg = Cfg, Apply = Apply, Armed = function() return armed end }

F.Start(Apply)
