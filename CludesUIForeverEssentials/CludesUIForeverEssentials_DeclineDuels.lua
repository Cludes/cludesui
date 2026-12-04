if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_DeclineDuels.lua  (WoW Forever only)
--  Decline Duels (off by default): a duel request is turned down for you and
--  chat says who asked. Friends and guildmates still get the game's prompt
--  unless that is switched off too.
-------------------------------------------------------------------------------
local THIS_ADDON, module = ...

local F = module.Feature("declineDuels", { enabled = false, allowFriends = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local function Short(name) return (name:gsub("%-.*$", "")) end

-- A Battle.net friend playing this character.
local function BattleNetFriend(short)
    if not (BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo) then return false end
    short = short:lower()
    for index = 1, (BNGetNumFriends()) or 0 do
        local info = C_BattleNet.GetFriendAccountInfo(index)
        local game = info and info.gameAccountInfo
        local character = game and Plain(game.characterName)
        if type(character) == "string" and character:lower() == short then return true end
    end
    return false
end

-- A friend on your friends list (game or Battle.net), or someone in your guild.
local function Known(name)
    if C_FriendList and C_FriendList.GetFriendInfo and C_FriendList.GetFriendInfo(Short(name)) then return true end
    if BattleNetFriend(Short(name)) then return true end
    if IsInGuild() then
        local short = Short(name)
        for i = 1, GetNumGuildMembers() do
            local member = GetGuildRosterInfo(i)
            if member and Short(member) == short then return true end
        end
    end
    return false
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, _, name)
    name = Plain(name)
    if type(name) ~= "string" then return end
    if Get("allowFriends") and Known(name) then return end
    CancelDuel()
    StaticPopup_Hide("DUEL_REQUESTED")
    CUI.Print("|cff4cc9f0" .. CUI.L("Decline Duels:") .. "|r " .. CUI.Lf("Turned down a duel from %s.", name))
end)

local Apply

-- If the game will not let addons cancel a duel, the feature turns itself off
-- and says so once.
local blockWatch = CreateFrame("Frame")
blockWatch:SetScript("OnEvent", function(_, _, addon, func)
    if addon ~= THIS_ADDON or type(func) ~= "string" or not func:find("CancelDuel", 1, true) then return end
    Cfg().enabled = false
    Apply()
    CUI.Print("|cff4cc9f0" .. CUI.L("Decline Duels:") .. "|r " .. CUI.L("The game does not let addons decline duels, so it has been turned off."))
end)

function Apply()
    events:UnregisterAllEvents()
    blockWatch:UnregisterAllEvents()
    if not Enabled() then return end
    events:RegisterEvent("DUEL_REQUESTED")
    blockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
    blockWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
end

CUI._DeclineDuels = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
