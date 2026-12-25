if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
-------------------------------------------------------------------------------
--  CludesUI_Duels.lua
--  Decline Duels, shared by WoW Forever (its options live in Forever
--  Essentials) and Retail, which also has pet battle duels: a request is
--  turned down for you and chat says who asked. Friends and guildmates still
--  get the game's prompt unless that is switched off too.
-------------------------------------------------------------------------------
local CUI = CludesUI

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
    local friends = C_FriendList and C_FriendList.GetFriendInfo
    -- A friend from another realm is listed with the realm.
    if friends and (friends(name) or friends(Short(name))) then return true end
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

-- opts: event, popup, cancel() and cancelName (the protected call), title,
-- said and blocked (chat lines), enabled(), allowFriends(), turnOff().
-- Returns Apply, to run after the setting changes.
function CUI.DuelDecliner(opts)
    local function Say(text) CUI.Print("|cff4cc9f0" .. CUI.L(opts.title) .. "|r " .. text) end
    local events = CreateFrame("Frame")
    events:SetScript("OnEvent", function(_, _, name)
        name = Plain(name)
        if type(name) ~= "string" then return end
        if opts.allowFriends() and Known(name) then return end
        opts.cancel()
        StaticPopup_Hide(opts.popup)
        Say(CUI.Lf(opts.said, name))
    end)

    local Apply
    -- If the game will not let addons cancel a duel, the feature turns itself
    -- off and says so once.
    local blockWatch = CreateFrame("Frame")
    blockWatch:SetScript("OnEvent", function(_, _, addon, func)
        -- Any of our folders: the call starts here but can run a caller's function.
        if type(addon) ~= "string" or not addon:find("^CludesUI") then return end
        if type(func) ~= "string" or not func:find(opts.cancelName, 1, true) then return end
        opts.turnOff()
        Apply()
        Say(CUI.L(opts.blocked))
    end)

    function Apply()
        events:UnregisterAllEvents()
        blockWatch:UnregisterAllEvents()
        if not opts.enabled() then return end
        events:RegisterEvent(opts.event)
        blockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
        blockWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
    end
    return Apply
end

if CUI.IS_FOREVER then return end

-- Retail: CludesUIDB.declineDuels, .declinePetDuels and .declineDuelsFriends
-- (true: friends and guildmates are declined too).
local function Setting(key) return CludesUIDB and CludesUIDB[key] == true end

local function Retail(key, event, cancelName, cancel, title, said)
    return CUI.DuelDecliner({
        event = event,
        popup = event,
        cancelName = cancelName,
        cancel = cancel,
        title = title,
        said = said,
        blocked = "The game does not let addons decline duels, so it has been turned off.",
        enabled = function() return Setting(key) end,
        allowFriends = function() return not Setting("declineDuelsFriends") end,
        turnOff = function() CludesUIDB[key] = false end,
    })
end

local duels = Retail(
    "declineDuels",
    "DUEL_REQUESTED",
    "CancelDuel",
    function() CancelDuel() end,
    "Decline Duels:",
    "Turned down a duel from %s."
)
local petDuels = Retail(
    "declinePetDuels",
    "PET_BATTLE_PVP_DUEL_REQUESTED",
    "CancelPVPDuel",
    function() C_PetBattles.CancelPVPDuel() end,
    "Decline Pet Duels:",
    "Turned down a pet duel from %s."
)

function CUI._ApplyDeclineDuels()
    duels()
    petDuels()
end

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    CUI._ApplyDeclineDuels()
end)
