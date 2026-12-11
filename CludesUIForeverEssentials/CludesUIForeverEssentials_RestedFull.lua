if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_RestedFull.lua  (WoW Forever only)
--  Rested XP Full Note (off by default): while you rest, a chat line says
--  once when your rested bonus reaches its cap (a level and a half of XP),
--  so you know waiting longer adds nothing. Full already at login says
--  nothing; after the bonus is spent below the cap it can say so again.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("restedFull", { enabled = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local CAP = 1.5 -- rested XP stops at a level and a half
local NEAR = 0.995 -- the server rounds; within half a percent counts as full

local full, ready = false, false

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

-- At the level cap rested XP means nothing (the XP bar's size can still read
-- above 0 there), so it is never "full".
local function AtLevelCap()
    local most = (GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion()) or 0
    if most <= 0 and GetMaxPlayerLevel then most = GetMaxPlayerLevel() or 0 end
    return most > 0 and (UnitLevel("player") or 0) >= most
end

local function IsFull()
    if AtLevelCap() then return false end
    local most = Plain(UnitXPMax("player"))
    if type(most) ~= "number" or most <= 0 then return false end
    local rested = Plain(GetXPExhaustion()) or 0
    return rested >= most * CAP * NEAR
end

local function Check()
    local now = IsFull()
    if now and not full and ready then
        CUI.Print("|cff4cc9f0" .. CUI.L("Rested XP:") .. "|r " .. CUI.SentenceCase(CUI.L("Your rested experience is full. Resting longer adds no more.")))
    end
    full, ready = now, true
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then ready = false end
    Check()
end)

local function Apply()
    events:UnregisterAllEvents()
    full, ready = false, false
    if not Enabled() then return end
    events:RegisterEvent("UPDATE_EXHAUSTION")
    events:RegisterEvent("PLAYER_UPDATE_RESTING")
    events:RegisterEvent("PLAYER_XP_UPDATE")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    Check()
end

CUI._RestedFull = { Get = Get, Cfg = Cfg, Apply = Apply, IsFull = IsFull }

F.Start(Apply)
