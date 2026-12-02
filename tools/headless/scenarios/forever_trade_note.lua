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
GetGuildInfo = function(u) return u == "NPC" and partner.guild or nil end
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
TN.Cfg().enabled = nil
TN.Apply()
CUI.Print = oldPrint
