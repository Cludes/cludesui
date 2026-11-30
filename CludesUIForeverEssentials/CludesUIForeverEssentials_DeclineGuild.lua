if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_DeclineGuild.lua  (WoW Forever only)
--  Decline Guild Invites (off by default): a guild invite from someone who is
--  not on your friends list is turned down for you, and chat says who asked
--  and for which guild. A friend's invite still shows the game's prompt.
-------------------------------------------------------------------------------
local THIS_ADDON, module = ...

local F = module.Feature("declineGuildInvites", { enabled = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local function Friend(name)
    return C_FriendList and C_FriendList.GetFriendInfo and C_FriendList.GetFriendInfo((name:gsub("%-.*$", ""))) and true or false
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, _, inviter, guild)
    inviter, guild = Plain(inviter), Plain(guild)
    if type(inviter) == "string" and Friend(inviter) then return end
    DeclineGuild()
    StaticPopup_Hide("GUILD_INVITE")
    if GuildInviteFrame and GuildInviteFrame:IsShown() then GuildInviteFrame:Hide() end
    CUI.Print("|cff4cc9f0" .. CUI.L("Decline Guild Invites:") .. "|r "
        .. CUI.Lf("Turned down %1$s's invite to %2$s.", inviter or CUI.L("someone"), guild or CUI.L("a guild")))
end)

local Apply

-- If the game will not let addons decline, the feature turns itself off and
-- says so once.
local blockWatch = CreateFrame("Frame")
blockWatch:SetScript("OnEvent", function(_, _, addon, func)
    if addon ~= THIS_ADDON or type(func) ~= "string" or not func:find("DeclineGuild", 1, true) then return end
    Cfg().enabled = false
    Apply()
    CUI.Print("|cff4cc9f0" .. CUI.L("Decline Guild Invites:") .. "|r " .. CUI.L("The game does not let addons decline guild invites, so it has been turned off."))
end)

function Apply()
    events:UnregisterAllEvents()
    blockWatch:UnregisterAllEvents()
    if not Enabled() then return end
    events:RegisterEvent("GUILD_INVITE_REQUEST")
    blockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
    blockWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
end

CUI._DeclineGuild = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
