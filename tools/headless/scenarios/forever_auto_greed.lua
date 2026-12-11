-- Auto Greed on Greens (CludesUIForeverEssentials_AutoGreed.lua, Forever):
-- off, nothing is rolled; on, a green roll gets Greed (2) and chat names it,
-- a blue and a white are left alone; so are a BiS green and a green recipe.
local CUI = rawget(_G, "CludesUI")
local AG = CUI._AutoGreed
if not AG then
    OUT:write("== no Auto Greed on this client\n")
    return
end
local ROLLS = { [11] = { 2, "Cadet Vest" }, [12] = { 3, "Cruel Barb" }, [13] = { 1, "Linen Cloth" } }
GetLootRollItemInfo = function(id) return 0, ROLLS[id][2], 1, ROLLS[id][1] end
GetLootRollItemLink = function(id) return "[" .. ROLLS[id][2] .. "]" end
local rolled = {}
RollOnLoot = function(id, kind) rolled[#rolled + 1] = ROLLS[id][2] .. "=" .. kind end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Roll(label)
    for id = 11, 13 do HARNESS_FIRE_EVENT("START_LOOT_ROLL", id, 60) end
    OUT:write(("== %s: rolled %s | %s\n"):format(label, #rolled > 0 and table.concat(rolled, ", ") or "nothing", table.concat(said, " / ")))
    wipe(rolled)
    wipe(said)
end
CludesUIDB.autoGreed = nil
AG.Apply()
Roll("off (default)")
CludesUIDB.autoGreed = { enabled = true }
AG.Apply()
Roll("on")
-- A green on your BiS list is left to you.
ROLLS[14] = { 2, "Thorbia's Gauntlets" }
GetLootRollItemLink = function(id) return id == 14 and "|Hitem:6078::|h[Thorbia's Gauntlets]|h" or "[" .. ROLLS[id][2] .. "]" end
local bisCfg = CUI._BiS.Cfg()
bisCfg.enabled = true
bisCfg.lists = { [select(2, UnitClass("player"))] = { [10] = 6078 } }
HARNESS_FIRE_EVENT("START_LOOT_ROLL", 14, 60)
HARNESS_FIRE_EVENT("START_LOOT_ROLL", 11, 60)
OUT:write(("== BiS green: rolled %s | %s\n"):format(#rolled > 0 and table.concat(rolled, ", ") or "nothing", table.concat(said, " / ")))
wipe(rolled)
wipe(said)
-- A green recipe is left to you (you may be able to learn it); the fake
-- client has no item class enum, the game's Recipe is 9.
Enum.ItemClass = type(Enum.ItemClass) == "table" and Enum.ItemClass or {}
Enum.ItemClass.Recipe = 9
ROLLS[15] = { 2, "Pattern: Red Linen Bag" }
GetLootRollItemLink = function(id) return id == 15 and "|Hitem:5771::|h[Pattern: Red Linen Bag]|h" or "[" .. ROLLS[id][2] .. "]" end
local realInstant = C_Item.GetItemInfoInstant
C_Item.GetItemInfoInstant = function(id)
    if id == 5771 then return 5771, "Recipe", "Tailoring", "", 0, 9, 2 end
    return realInstant(id)
end
HARNESS_FIRE_EVENT("START_LOOT_ROLL", 15, 60)
OUT:write(("== green recipe: rolled %s | %s\n"):format(#rolled > 0 and table.concat(rolled, ", ") or "nothing", table.concat(said, " / ")))
wipe(rolled)
wipe(said)
HARNESS_FIRE_EVENT("ADDON_ACTION_BLOCKED", "CludesUIForeverEssentials", "RollOnLoot()")
Roll("after the game blocked a roll")
OUT:write("== setting now " .. tostring(CludesUIDB.autoGreed.enabled) .. string.char(10))
CUI.Print = oldPrint
