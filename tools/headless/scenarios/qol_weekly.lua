-- Weekly Overview (CludesUIQoL_Weekly.lua, retail): off, /cweek only says how
-- to turn it on; on, this character is written down and listed with a second
-- one whose week has ended (reward waiting, keystone and lockout gone); a
-- low level one is left out unless Only Max Level is off; right-click forgets.
local CUI = rawget(_G, "CludesUI")
local Week = CUI._Weekly
if not Week then
    OUT:write("no Weekly Overview on this client\n")
    return
end
local said = {}
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
Enum.WeeklyRewardChestThresholdType = { Raid = 3, Activities = 1, World = 6 }
C_WeeklyRewards = {
    GetActivities = function()
        return {
            { type = 3, index = 2, progress = 3, threshold = 4, level = 0 },
            { type = 3, index = 1, progress = 3, threshold = 2, level = 0 },
            { type = 1, index = 1, progress = 4, threshold = 1, level = 10 },
            { type = 1, index = 2, progress = 4, threshold = 4, level = 10 },
        }
    end,
    HasAvailableRewards = function() return false end,
}
C_MythicPlus = { GetOwnedKeystoneChallengeMapID = function() return 1 end, GetOwnedKeystoneLevel = function() return 12 end }
C_ChallengeMode = { GetMapUIInfo = function() return "Skyreach" end }
C_CurrencyInfo.GetCurrencyInfo = function(id) return { quantity = id == 3445 and 45 or 0 } end
C_DateAndTime.GetSecondsUntilWeeklyReset = function() return 3600 end
GetNumSavedInstances = function() return 2 end
GetSavedInstanceInfo = function(i)
    if i == 1 then return "The Voidspire", 1, 3600, 16, true, false, 0, true, 20, "Mythic", 6, 4 end
    return "Old Raid", 2, 0, 14, false, false, 0, true, 30, "Normal", 8, 8
end
RequestRaidInfo = function() end
GetAverageItemLevel = function() return 700, 698.5 end
GetMoney = function() return 123456789 end
GetMaxLevelForPlayerExpansion = function() return 80 end
UnitLevel = function() return 80 end

local function Plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Dump(label)
    local window = _G.CludesUIWeeklyOverview
    OUT:write(label .. ": shown " .. tostring(window ~= nil and window:IsShown()) .. "\n")
    if not (window and window:IsShown()) then return end
    for _, child in ipairs({ window:GetChildren() }) do
        if child.cells and child:IsShown() then
            local out = {}
            for _, key in ipairs({ "name", "ilvl", "keystone", "vault", "lockouts", "gold" }) do
                out[#out + 1] = Plain(child.cells[key]:GetText())
            end
            OUT:write("  row " .. table.concat(out, " | ") .. "\n")
        end
    end
end
local function Row(name)
    for _, child in ipairs({ _G.CludesUIWeeklyOverview:GetChildren() }) do
        if child.cells and child:IsShown() and child.cells.name:GetText() == name then return child end
    end
end

Week.Toggle()
OUT:write("off chat: " .. table.concat(said, " / ") .. "\n")
Dump("off")
local chars = {
    ["Player-1-OLD"] = {
        name = "Brannoc", realm = "Testrealm", class = "WARRIOR", level = 80, ilvl = 710, gold = 50000,
        weekEnd = time() - 10, keystone = { name = "Skyreach", level = 9 },
        vault = { raid = { { progress = 2, threshold = 2 } }, dungeon = {}, world = {} },
        lockouts = { { name = "The Voidspire", difficulty = "Heroic", done = 2, total = 6, expires = time() - 10 } },
    },
    ["Player-1-LOW"] = { name = "Pip", class = "MAGE", level = 12, ilvl = 20 },
}
CludesUIDB.weekly = { enabled = true, chars = chars }
Week.Apply()
Week.Toggle()
Dump("on")
local mine = Row(UnitName("player"))
local tip
CUI.ShowWidgetTooltip = function(_, text) tip = Plain(text) end
mine["\0scripts"].OnEnter(mine)
OUT:write("tooltip: " .. tip:gsub("\n", " / ") .. "\n")
Week.Cfg().maxOnly = false
Week.Refresh()
Dump("all levels")
local old = Row("Brannoc")
old["\0scripts"].OnClick(old, "RightButton")
Dump("forgot Brannoc")
Week.Toggle()
Dump("toggled closed")

CUI:SelectModule("CludesUIQoL")
CUI:SelectPage("QoL")
CUI:InvalidatePageCache()
CUI:RefreshPage(true)
SNAP("qol page", CUI._scrollFrame)
