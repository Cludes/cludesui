-- The Loot Feed: a looted item (twice, so the row adds up), money, a
-- reputation gain and a skill up, plus the Gold per Hour Tracker row. Prints
-- each shown row's name, second line and value.
local CUI = rawget(_G, "CludesUI")
if not (CUI and CUI.IS_FOREVER) then
    OUT:write("== not Forever\n")
    return
end
-- The fake client has no chat format strings; these are the game's English ones.
LOOT_ITEM_SELF = "You receive loot: %s."
LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
YOU_LOOT_MONEY = "You loot %s"
GOLD_AMOUNT, SILVER_AMOUNT, COPPER_AMOUNT = "%d Gold", "%d Silver", "%d Copper"
FACTION_STANDING_INCREASED = "Your %s reputation has increased by %d."
SKILL_RANK_UP = "Your skill in %s has increased to %d."
-- Item data for the two looted items (the fake client caches none).
local ITEMS = {
    [2589] = { "Linen Cloth", 1, 5, 134, 13, 7, 0 },
    [2488] = { "Gladius", 2, 12, 135, 61, 2, 2 },
}
local weaponClass = Enum.ItemClass and Enum.ItemClass.Weapon or 2
ITEMS[2488][6] = weaponClass
C_Item.GetItemInfo = function(item)
    local id = tonumber(tostring(item):match("item:(%d+)") or item)
    local d = id and ITEMS[id]
    if not d then return end
    return d[1], "item:" .. id, d[2], d[3], 1, "", "", 1, "", d[4], d[5], d[6], 0, d[7]
end
C_Item.GetDetailedItemLevelInfo = function(item)
    local id = tonumber(tostring(item):match("item:(%d+)"))
    return id and ITEMS[id] and ITEMS[id][3]
end
local api = CUI._LootFeed
api.Cfg().enabled = true
api.Cfg().tracker = true
api.Apply()
api.ApplyStyle()

local function Strip(text)
    return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "#"):gsub("|H.-|h", ""):gsub("|h", ""))
end
local function Fire(evt, key, ...)
    local fmt = _G[key]
    if type(fmt) ~= "string" then
        OUT:write(("== %s: client has no %s\n"):format(evt, key))
        return
    end
    HARNESS_FIRE_EVENT(evt, fmt:format(...))
end

local link = "|cffffffff|Hitem:2589::::::::1:::::::|h[Linen Cloth]|h|r"
local sword = "|cff1eff00|Hitem:2488::::::::1:::::::|h[Gladius]|h|r"
Fire("CHAT_MSG_LOOT", "LOOT_ITEM_SELF_MULTIPLE", link, 2)
Fire("CHAT_MSG_LOOT", "LOOT_ITEM_SELF_MULTIPLE", link, 3)
Fire("CHAT_MSG_LOOT", "LOOT_ITEM_SELF", sword)
Fire("CHAT_MSG_MONEY", "YOU_LOOT_MONEY", GOLD_AMOUNT:format(1) .. ", " .. SILVER_AMOUNT:format(5))
Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "FACTION_STANDING_INCREASED", "Stormwind", 25)
Fire("CHAT_MSG_SKILL", "SKILL_RANK_UP", "Swords", 42)
HARNESS_ADVANCE(0.5)

local function Rows(frame, out)
    for _, child in ipairs({ frame:GetChildren() }) do
        if child:IsShown() and child.name and child.value then
            out[#out + 1] = ("  %s | %s | %s"):format(Strip(child.name:GetText()), Strip(child.sub and child.sub:IsShown() and child.sub:GetText()), Strip(child.value:GetText()))
        end
    end
    return out
end
local anchors = {}
for _, child in ipairs({ UIParent:GetChildren() }) do
    if child:IsShown() then
        local rows = Rows(child, {})
        if #rows > 0 then anchors[#anchors + 1] = rows end
    end
end
for _, rows in ipairs(anchors) do
    OUT:write(("== feed (%d rows)\n"):format(#rows))
    table.sort(rows)
    for _, line in ipairs(rows) do
        OUT:write(line .. "\n")
    end
end
