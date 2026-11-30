-- Auto Greed on Greens (CludesUIForeverEssentials_AutoGreed.lua, Forever):
-- off, nothing is rolled; on, a green roll gets Greed (2) and chat names it,
-- a blue and a white are left alone.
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
HARNESS_FIRE_EVENT("ADDON_ACTION_BLOCKED", "CludesUIForeverEssentials", "RollOnLoot()")
Roll("after the game blocked a roll")
OUT:write("== setting now " .. tostring(CludesUIDB.autoGreed.enabled) .. string.char(10))
CUI.Print = oldPrint
