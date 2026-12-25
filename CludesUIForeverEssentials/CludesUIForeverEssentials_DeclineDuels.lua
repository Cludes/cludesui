if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_DeclineDuels.lua  (WoW Forever only)
--  Decline Duels (off by default): a duel request is turned down for you and
--  chat says who asked. Friends and guildmates still get the game's prompt
--  unless that is switched off too.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("declineDuels", { enabled = false, allowFriends = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

-- The declining itself is shared with Retail (CludesUI_Duels.lua).
local Apply = CUI.DuelDecliner({
    event = "DUEL_REQUESTED",
    popup = "DUEL_REQUESTED",
    cancelName = "CancelDuel",
    cancel = function() CancelDuel() end,
    title = "Decline Duels:",
    said = "Turned down a duel from %s.",
    blocked = "The game does not let addons decline duels, so it has been turned off.",
    enabled = Enabled,
    allowFriends = function() return Get("allowFriends") end,
    turnOff = function() Cfg().enabled = false end,
})

CUI._DeclineDuels = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
