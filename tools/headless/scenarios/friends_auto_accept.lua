-- Auto Accept Friend Invites (CludesUI_FriendsKit.lua): the inviter is found
-- in the 12.1.7 event shape (isCrossShard before the GUID) and in the older
-- one; a stranger keeps the game's prompt; off registers nothing.
local CUI = rawget(_G, "CludesUI")
local FRIEND = "Player-1-F"
C_FriendList.IsFriend = function(g) return g == FRIEND end
C_BattleNet = { GetGameAccountInfoByGUID = function() return nil end }
IsGuildMember = function() return false end
IsInGroup = function() return false end
local accepted = 0
AcceptGroup = function() accepted = accepted + 1 end
StaticPopup_Hide = function() end
local prefs = { enabled = true, autoAcceptFriendInvites = false }
local function Sync() CUI.FriendsKit.SyncAutoAccept(function() return prefs end) end
local function Fire(label, ...)
    HARNESS_FIRE_EVENT("PARTY_INVITE_REQUEST", ...)
    OUT:write(("== %s: accepted %d\n"):format(label, accepted))
end

Sync()
Fire("off, friend", "Pal", false, false, false, true, false, false, FRIEND, false)
prefs.autoAcceptFriendInvites = true
Sync()
Fire("12.1.7 shape, friend", "Pal", false, false, false, true, false, false, FRIEND, false)
Fire("older shape, friend", "Pal", false, false, false, true, false, FRIEND, false)
Fire("12.1.7 shape, stranger", "Who", false, false, false, true, false, false, "Player-1-S", false)
Fire("quest session invite", "Pal", false, false, false, true, false, false, FRIEND, true)
WillAcceptInviteRemoveQueues = function() return true end
Fire("friend while queued", "Pal", false, false, false, true, false, false, FRIEND, false)
WillAcceptInviteRemoveQueues = function() return false end
Fire("friend, not queued", "Pal", false, false, false, true, false, false, FRIEND, false)
