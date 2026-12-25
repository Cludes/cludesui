if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_DeclineParty.lua  (WoW Forever only)
--  Decline Invites from Strangers (off by default): a party invite from
--  someone who is not on your friends list (game or Battle.net) and not in
--  your guild is turned down for you, and chat says who asked. Friends and
--  guildmates still get the game's prompt, and so does anyone you whispered
--  in the last 15 minutes.
-------------------------------------------------------------------------------
local THIS_ADDON, module = ...

local F = module.Feature("declineParty", { enabled = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local function Say(text)
    CUI.Print("|cff4cc9f0" .. CUI.L("Decline Invites:") .. "|r " .. CUI.SentenceCase(text))
end

-- Players you whispered lately (an "inv please" to an LFM poster): their
-- invite is the one you asked for, so it is never turned down.
local WHISPER_GRACE = 15 * 60
local whispered = {}
local function BaseName(name) return (name:gsub("%-.*$", "")):lower() end

local function Known(guid)
    if
        C_BattleNet
        and C_BattleNet.GetGameAccountInfoByGUID
        and C_BattleNet.GetGameAccountInfoByGUID(guid)
    then
        return true
    end
    if C_FriendList and C_FriendList.IsFriend and C_FriendList.IsFriend(guid) then return true end
    return IsGuildMember and IsGuildMember(guid) or false
end

-- The inviter's GUID in the arguments after the name. The client puts
-- isCrossShard in front of it, which makes it the event's eighth argument;
-- before that it was the seventh.
local function InviterGUID(...)
    local seventh, eighth = select(6, ...)
    seventh, eighth = Plain(seventh), Plain(eighth)
    if type(seventh) == "string" then return seventh end
    return type(eighth) == "string" and eighth or nil
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, name, ...)
    if event == "CHAT_MSG_WHISPER_INFORM" then
        local target = Plain(...)
        if type(target) == "string" and target ~= "" then whispered[BaseName(target)] = GetTime() end
        return
    end
    local guid = InviterGUID(...)
    name = Plain(name)
    if
        type(name) == "string"
        and whispered[BaseName(name)]
        and GetTime() - whispered[BaseName(name)] < WHISPER_GRACE
    then
        return
    end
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
    Say(
        CUI.L(
            "The game does not let addons decline invites, so Decline Invites from Strangers has been turned off."
        )
    )
end)

function Apply()
    events:UnregisterAllEvents()
    blockWatch:UnregisterAllEvents()
    if not Enabled() then return end
    events:RegisterEvent("PARTY_INVITE_REQUEST")
    events:RegisterEvent("CHAT_MSG_WHISPER_INFORM")
    blockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
    blockWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
end

CUI._DeclineParty = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
