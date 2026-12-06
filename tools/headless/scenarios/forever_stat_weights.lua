-- Stat Weights (Forever): the upgrade line on an item tooltip. A helmet with
-- 20 Stamina and 20 Intellect over an empty head slot, with every primary
-- stat at 100; then a weight changed and reset; then Stat Weights off.
-- The fake client has no item stats: C_Item and UnitStat are stubbed here.
local CUI = rawget(_G, "CludesUI")
local SW = CUI._StatWeights
if not (SW and CUI.IS_FOREVER) then
    OUT:write("== no Stat Weights on this client\n")
    return
end
local hook
for _, rec in ipairs(TooltipDataProcessor.postCalls) do
    local info = debug.getinfo(rec[2], "S")
    if rec[1] == Enum.TooltipDataType.Item and info.source:find("StatWeights", 1, true) then hook = rec[2] end
end
local function Stub(e)
    e.GetInventoryItemLink = function() return nil end
    e.GetInventoryItemID = function() return nil end
    e.UnitStat = function() return 100, 100 end
end
Stub(_G)
Stub(getfenv(hook))
C_Item.GetItemInfoInstant = function() return 9001, "Armor", "Cloth", "INVTYPE_HEAD" end
C_Item.IsItemDataCachedByID = function() return true end
C_Item.GetItemStats = function() return { ITEM_MOD_STAMINA_SHORT = 20, ITEM_MOD_INTELLECT_SHORT = 20 } end
if C_PlayerInfo then C_PlayerInfo.CanUseItem = function() return true end end

local out = {}
local tip = {
    AddLine = function(_, t) out[#out + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end,
    IsForbidden = function() return false end,
    GetItem = function() return "Helm", nil end,
}
local function Hover(label)
    wipe(out)
    hook(tip, { id = 9001 })
    OUT:write("== " .. label .. ": " .. (out[1] or "(nothing)") .. "\n")
end
SW.Cfg().enabled = true
local spec = SW.ActiveSpec()
OUT:write("== spec " .. tostring(spec ~= nil) .. "\n")
Hover("helmet")
if spec then
    SW.Set(spec, "sta", 5)
    Hover("stamina weight 5")
    SW.Reset(spec)
    Hover("after reset")
end
SW.Cfg().enabled = false
Hover("Stat Weights off")
