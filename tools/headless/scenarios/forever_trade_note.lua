-- Trade Partner Note (CludesUIForeverEssentials_TradeNote.lua, Forever): off,
-- nothing; on, a trade window names the partner with level, class and guild;
-- someone not in a guild reads so; a partner whose level is unknown is named
-- without it.
local CUI = rawget(_G, "CludesUI")
local TN = CUI._TradeNote
if not TN then
    OUT:write("== no Trade Partner Note on this client\n")
    return
end
local partner = { name = "Morwenna", level = 40, className = "Mage", class = "MAGE", guild = "Iron Vanguard" }
UnitName = function(u) return u == "NPC" and partner.name or nil end
UnitLevel = function(u) return u == "NPC" and partner.level or 0 end
UnitClass = function(u) if u == "NPC" then return partner.className, partner.class end end
local myGuild = nil
GetGuildInfo = function(u) if u == "player" then return myGuild end return u == "NPC" and partner.guild or nil end
UnitGUID = function(u) return u == "NPC" and ("Player-1-" .. partner.name) or "Player-1-ME" end
local friends = {}
C_FriendList = C_FriendList or {}
C_FriendList.IsFriend = function(guid) return friends[guid] == true end
C_ClassColor = { GetClassColor = function() return nil end }
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Trade(label)
    HARNESS_FIRE_EVENT("TRADE_SHOW")
    OUT:write(("== %s: %s\n"):format(label, #said > 0 and table.concat(said, " / ") or "(nothing)"))
    wipe(said)
end

OUT:write("== default on " .. tostring(TN.Get("enabled")) .. "\n")
Trade("off")
TN.Cfg().enabled = true
TN.Apply()
Trade("on, guilded mage")
partner = { name = "Tobin", level = 12, className = "Warrior", class = "WARRIOR" }
Trade("no guild")
partner = { name = "Faraway", level = -1 }
Trade("level unknown")
-- A guildmate and a friend are said to be one.
myGuild = "Iron Vanguard"
partner = { name = "Morwenna", level = 40, className = "Mage", class = "MAGE", guild = "Iron Vanguard" }
Trade("guildmate")
myGuild = nil
partner = { name = "Tobin", level = 12, className = "Warrior", class = "WARRIOR" }
friends["Player-1-Tobin"] = true
Trade("friend")
TN.Cfg().enabled = nil
TN.Apply()
CUI.Print = oldPrint
