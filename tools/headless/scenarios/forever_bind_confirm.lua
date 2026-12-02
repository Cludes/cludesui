-- Confirm Bind on Pickup When Solo (CludesUIForeverEssentials_BindConfirm.lua,
-- Forever): off, the game's question stays; on and solo, the slot is
-- confirmed, the question hidden and chat names the item; in a group, the
-- question stays; if the game blocks ConfirmLootSlot, it turns off and says so.
local CUI = rawget(_G, "CludesUI")
local BC = CUI._BindConfirm
if not BC then
    OUT:write("== no Confirm Bind on Pickup When Solo on this client\n")
    return
end
local grouped = false
local confirmed, hidden = {}, 0
IsInGroup = function() return grouped end
GetLootSlotLink = function(slot) return "[Fang of the Crystal Spider " .. slot .. "]" end
ConfirmLootSlot = function(slot) confirmed[#confirmed + 1] = slot end
StaticPopup_Hide = function(which) if which == "LOOT_BIND" then hidden = hidden + 1 end end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Report(label)
    OUT:write(("== %s: confirmed [%s], popups hidden %d%s\n"):format(label, table.concat(confirmed, ","), hidden,
        #said > 0 and (" | " .. table.concat(said, " / ")) or ""))
    wipe(said)
end

OUT:write("== default on " .. tostring(BC.Get("enabled")) .. "\n")
HARNESS_FIRE_EVENT("LOOT_BIND_CONFIRM", 1)
Report("off, solo")
BC.Cfg().enabled = true
BC.Apply()
HARNESS_FIRE_EVENT("LOOT_BIND_CONFIRM", 2)
Report("on, solo")
grouped = true
HARNESS_FIRE_EVENT("LOOT_BIND_CONFIRM", 3)
Report("on, in a group")
grouped = false
HARNESS_FIRE_EVENT("ADDON_ACTION_BLOCKED", "CludesUIForeverEssentials", "ConfirmLootSlot()")
HARNESS_FIRE_EVENT("LOOT_BIND_CONFIRM", 4)
Report("blocked, then solo again (on " .. tostring(BC.Get("enabled")) .. ")")
BC.Cfg().enabled = nil
BC.Apply()
CUI.Print = oldPrint
