if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_Layers.lua  (WoW Forever only)
--  Auto-Accept Layer Swap: confirms the game's layer swap prompt when you
--  join a group. (The Layer Tracker, which read your layer from NPC GUIDs,
--  was removed: the game no longer gives it away. Its saved settings,
--  layerTracker, are left alone.)
-------------------------------------------------------------------------------
local _, module = ...

-------------------------------------------------------------------------------
--  Auto-Accept Layer Swap
-------------------------------------------------------------------------------
local S = module.Feature("layerSwap", { enabled = false })
local swapEv = CreateFrame("Frame")
local hooked

local function Accept()
    local prompt = _G.ShardTransferImminentFrame
    if not (S.Enabled() and IsInGroup() and prompt and prompt:IsShown()) then return end
    local wasUp = StaticPopup1 and StaticPopup1:IsShown()
    prompt:Click("LeftButton", true)
    if not wasUp and StaticPopup1 and StaticPopup1:IsShown() then StaticPopup1Button1:Click() end
end

local function HookSwapPrompt()
    local prompt = _G.ShardTransferImminentFrame
    if hooked or not prompt then return end
    prompt:HookScript("OnShow", Accept)
    hooked = true
end

swapEv:SetScript("OnEvent", function()
    HookSwapPrompt()
    Accept()
end)

S.Start(function()
    if S.Enabled() then
        swapEv:RegisterEvent("GROUP_JOINED")
        HookSwapPrompt()
    else
        swapEv:UnregisterAllEvents()
    end
end)

CUI._Layers = { swap = { Get = S.Get, Cfg = S.Cfg } }
