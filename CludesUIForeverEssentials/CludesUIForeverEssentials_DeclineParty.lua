if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_DeclineParty.lua  (WoW Forever only)
--  Decline Invites from Strangers (off by default): a party invite from
--  someone who is not on your friends list (game or Battle.net) and not in
--  your guild is turned down for you, and chat says who asked. Friends and
--  guildmates still get the game's prompt.
-------------------------------------------------------------------------------
local THIS_ADDON, module = ...

local F = module.Feature("declineParty", { enabled = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local function Say(text)
    CUI.Print("|cff4cc9f0" .. CUI.L("Decline Invites:") .. "|r " .. CUI.SentenceCase(text))
end

local function Known(guid)
    if C_BattleNet and C_BattleNet.GetGameAccountInfoByGUID and C_BattleNet.GetGameAccountInfoByGUID(guid) then return true end
    if C_FriendList and C_FriendList.IsFriend and C_FriendList.IsFriend(guid) then return true end
    return IsGuildMember and IsGuildMember(guid) or false
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, _, name, _, _, _, _, _, guid)
    name, guid = Plain(name), Plain(guid)
    -- Without a GUID the inviter cannot be checked: the game's prompt stays.
    if type(name) ~= "string" or type(guid) ~= "string" or guid == "" or Known(guid) then return end
    DeclineGroup()
    StaticPopup_Hide("PARTY_INVITE")
    Say(CUI.Lf("Turned down a party invite from %s.", (name:gsub("%-.*$", ""))))
end)

local Apply

-- If the game will not let addons decline invites, the option turns itself off and says so once.
local blockWatch = CreateFrame("Frame")
blockWatch:SetScript("OnEvent", function(_, _, addon, func)
    if addon ~= THIS_ADDON or type(func) ~= "string" or not func:find("DeclineGroup", 1, true) then return end
    Cfg().enabled = false
    Apply()
    Say(CUI.L("The game does not let addons decline invites, so Decline Invites from Strangers has been turned off."))
end)

function Apply()
    events:UnregisterAllEvents()
    blockWatch:UnregisterAllEvents()
    if not Enabled() then return end
    events:RegisterEvent("PARTY_INVITE_REQUEST")
    blockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
    blockWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
end

CUI._DeclineParty = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
