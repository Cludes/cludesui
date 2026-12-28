-- Undermine Real Reminder: boss kills at 60 in Stratholme (a reminder after
-- 30 seconds with no Real; none once one reaches the bags or a loot window
-- shows one; none for the same boss again today), and none at 59, in a
-- low dungeon, for a wipe, or with the reminder off. Then the page labels.
local CUI = rawget(_G, "CludesUI")
if not (CUI and CUI.IS_FOREVER) then
    OUT:write("== not Forever\n")
    return
end
local level, instanceID, reals, lootLink = 60, 329, 0, nil
UnitLevel = function() return level end
GetInstanceInfo = function() return "Stratholme", "party", 1, "Normal", 5, 0, false, instanceID end
rawset(C_Item, "GetItemCount", function(id) return id == 226404 and reals or 0 end)
GetNumLootItems = function() return lootLink and 1 or 0 end
GetLootSlotLink = function() return lootLink end

local said = {}
local print_ = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Kill(tag, encounterID, name, success, after)
    wipe(said)
    HARNESS_FIRE_EVENT("ENCOUNTER_END", encounterID, name, 1, 5, success or 1)
    if after then after() end
    HARNESS_ADVANCE(31)
    OUT:write(("== %s: %s\n"):format(tag, #said > 0 and table.concat(said, " | ") or "no reminder"))
end

local api = CUI._RealReminder
OUT:write("== default on: " .. tostring(api.Get("enabled")) .. "\n")
api.Apply()
Kill("Baron, nothing looted", 101, "Baron Rivendare")
Kill("Baron again today", 101, "Baron Rivendare")
Kill("Ramstein, Real in bags", 102, "Ramstein the Gorger", 1, function()
    reals = 1
    HARNESS_FIRE_EVENT("BAG_UPDATE_DELAYED")
end)
Kill("Timmy, loot window shows a Real", 103, "Timmy the Cruel", 1, function()
    lootLink = "|cffffffff|Hitem:226404::::::::60:::::::|h[Tarnished Undermine Real]|h|r"
    HARNESS_FIRE_EVENT("LOOT_OPENED")
    lootLink = nil
end)
Kill("wipe", 104, "Magistrate Barthilas", 0)
level = 59
Kill("level 59", 105, "Nerub'enkan")
level = 60
instanceID = 36
Kill("The Deadmines", 106, "Edwin VanCleef")
instanceID = 329
api.Cfg().enabled = false
api.Apply()
Kill("reminder off", 107, "Maleki the Pallid")
api.Cfg().enabled = nil
api.Cfg().kills = nil
api.Apply()
CUI.Print = print_

CUI:SelectModule("CludesUIForeverEssentials")
CUI:SelectPage("Dungeons")
local want = { ["UNDERMINE REALS"] = 0, ["Undermine Real Reminder"] = 0, ["Reminder Sound"] = 0 }
local function Walk(f, d)
    if d > 14 then return end
    for _, r in ipairs({ f:GetRegions() }) do
        local t = r.GetText and r:GetText()
        if t and want[t] then want[t] = want[t] + 1 end
    end
    for _, ch in ipairs({ f:GetChildren() }) do Walk(ch, d + 1) end
end
if CUI._scrollFrame then Walk(CUI._scrollFrame, 0) end
local seen = {}
for k, v in pairs(want) do seen[#seen + 1] = k .. "=" .. v end
table.sort(seen)
OUT:write("== page: " .. table.concat(seen, " ") .. "\n")
