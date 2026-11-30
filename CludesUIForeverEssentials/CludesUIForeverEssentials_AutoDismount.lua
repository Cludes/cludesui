if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_AutoDismount.lua  (WoW Forever only)
--  Auto Dismount and Auto Stand: when the game refuses a spell, an attack, a
--  flight or looting because you are mounted or sitting, you are taken off
--  the mount or stood up, so pressing it again works. Both are on by default.
-------------------------------------------------------------------------------
local THIS_ADDON, module = ...

local F = module.Feature("autoDismount", { enabled = true, stand = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local MOUNTED = { "ERR_ATTACK_MOUNTED", "ERR_NOT_WHILE_MOUNTED", "ERR_TAXIPLAYERALREADYMOUNTED", "SPELL_FAILED_NOT_MOUNTED" }
local SITTING = { "SPELL_FAILED_NOT_STANDING", "ERR_CANTATTACK_NOTSTANDING", "ERR_LOOT_NOTSTANDING", "ERR_TAXINOTSTANDING" }

local mountedText, sittingText
local function Texts(names)
    local set = {}
    for _, name in ipairs(names) do
        local text = _G[name]
        if type(text) == "string" and text ~= "" then set[text] = true end
    end
    return set
end

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, _, message)
    if event == "TAXIMAP_OPENED" then
        if IsMounted() then Dismount() end
        return
    end
    message = Plain(message)
    if type(message) ~= "string" then return end
    mountedText = mountedText or Texts(MOUNTED)
    sittingText = sittingText or Texts(SITTING)
    if mountedText[message] then
        if IsMounted() then Dismount() end
    elseif sittingText[message] and Get("stand") then
        DoEmote("STAND")
    end
end)

local Apply

-- If the game will not let addons dismount, the feature turns itself off and
-- says so once.
local blockWatch = CreateFrame("Frame")
blockWatch:SetScript("OnEvent", function(_, _, addon, func)
    if addon ~= THIS_ADDON or type(func) ~= "string" or not func:find("Dismount", 1, true) then return end
    Cfg().enabled = false
    Apply()
    CUI.Print("|cff4cc9f0" .. CUI.L("Auto Dismount:") .. "|r " .. CUI.L("The game does not let addons dismount you, so it has been turned off."))
end)

function Apply()
    events:UnregisterAllEvents()
    blockWatch:UnregisterAllEvents()
    if not Enabled() then return end
    events:RegisterEvent("UI_ERROR_MESSAGE")
    events:RegisterEvent("TAXIMAP_OPENED")
    blockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
    blockWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
end

CUI._AutoDismount = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
