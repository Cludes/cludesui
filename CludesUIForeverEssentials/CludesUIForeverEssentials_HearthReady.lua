if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_HearthReady.lua  (WoW Forever only)
--  Hearthstone Ready Note (off by default): when your Hearthstone comes off
--  its cooldown, a chat line says so and where it takes you. Only after a
--  cooldown it saw run: a Hearthstone already ready at login says nothing.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("hearthReady", { enabled = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local HEARTHSTONE = 6948
local GCD = 2 -- shorter cooldowns are the global one, not the Hearthstone's

local waitingFor -- the time the cooldown being waited on ends
local token = 0 -- a newer wait makes older timers do nothing

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local function Remaining()
    if not (C_Container and C_Container.GetItemCooldown) then return 0 end
    local start, duration = C_Container.GetItemCooldown(HEARTHSTONE)
    start, duration = Plain(start), Plain(duration)
    if type(start) ~= "number" or type(duration) ~= "number" or start <= 0 or duration <= GCD then return 0, nil end
    return math.max(0, start + duration - GetTime()), start + duration
end

local function Ready()
    if not Enabled() or Remaining() > 0 then return end
    local where = Plain(GetBindLocation())
    local text = type(where) == "string" and where ~= ""
            and CUI.Lf("Your Hearthstone is ready. It takes you to %s.", where)
        or CUI.L("Your Hearthstone is ready.")
    CUI.Print("|cff4cc9f0" .. CUI.L("Hearthstone:") .. "|r " .. CUI.SentenceCase(text))
end

local function Watch()
    local left, ends = Remaining()
    if not ends or left <= 0 then return end
    if waitingFor and math.abs(waitingFor - ends) < 0.5 then return end -- already waiting on this one
    waitingFor = ends
    token = token + 1
    local mine = token
    C_Timer.After(left + 0.2, function()
        if mine ~= token then return end
        waitingFor = nil
        Ready()
    end)
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", Watch)

local function Apply()
    events:UnregisterAllEvents()
    token, waitingFor = token + 1, nil
    if not Enabled() then return end
    events:RegisterEvent("BAG_UPDATE_COOLDOWN")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    Watch()
end

CUI._HearthReady = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
