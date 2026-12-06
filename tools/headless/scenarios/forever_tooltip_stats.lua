-- Simplified Stats and Mana Efficiency on tooltips (Forever).
-- Simplified Stats: a fake GameTooltip with an "Equip: spell power" line, a
-- set bonus and a short Stamina line, shortened, merged and colored.
-- Mana Efficiency: Flash Heal (2061) at level 30 with 100 healing power,
-- long and short styles. The fake client has no item stat globals: the
-- English ones are set here.
local CUI = rawget(_G, "CludesUI")
if not (CUI and CUI.IS_FOREVER and CUI._SimplifiedStats) then
    OUT:write("== not Forever\n")
    return
end
local function Hook(kind, file)
    for _, rec in ipairs(TooltipDataProcessor.postCalls) do
        local info = debug.getinfo(rec[2], "S")
        if rec[1] == kind and info.source:find(file, 1, true) then return rec[2] end
    end
end
local function Plain(t) return (t:gsub("|c%x%x%x%x%x%x%x%x", "<"):gsub("|r", ">")) end

ITEM_SPELL_TRIGGER_ONEQUIP = "Equip:"
TOOLTIP_ITEM_STAT_SPELL_POWER_INCREASE = "Equip: Increases damage and healing done by magical spells and effects by up to %1$d."
TOOLTIP_ITEM_STAT_ATTACK_POWER_INCREASE = "Equip: +%1$d Attack Power."
ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "Spell Damage"
ITEM_MOD_SPELL_HEALING_DONE_SHORT = "Spell Healing"
ITEM_MOD_SPELL_POWER_SHORT = "Spell Power"
ITEM_MOD_ATTACK_POWER_SHORT = "Attack Power"
ITEM_MOD_STAMINA_SHORT = "Stamina"
ITEM_MOD_STAMINA = "%c%d Stamina"
ITEM_SET_BONUS = "Set: %s"

local lines = {}
for i = 1, 5 do
    local fs = { text = nil }
    function fs:GetText() return self.text end
    function fs:SetText(t) self.text = t end
    lines[i] = fs
    _G["GameTooltipTextLeft" .. i] = fs
end
local fakeTip = {
    GetName = function() return "GameTooltip" end,
    NumLines = function() return 5 end,
    Show = function() end,
}
local source = {
    "Robe of Tests",
    "Equip: Increases damage and healing done by magical spells and effects by up to 12.",
    "Set: +40 Attack Power.",
    "+10 Stamina",
    "Durability 50 / 50",
}
local stats = Hook(Enum.TooltipDataType.Item, "SimplifiedStats")
local cfg = CUI._SimplifiedStats.Cfg()
local function Run(label, shorten, colors, merge)
    cfg.shorten, cfg.colors, cfg.merge = shorten, colors, merge
    for i, t in ipairs(source) do
        lines[i].text = t
    end
    stats(fakeTip)
    OUT:write("== stats " .. label .. "\n")
    for i = 2, 5 do
        OUT:write("   " .. Plain(lines[i].text):gsub("\n", " / ") .. "\n")
    end
end
Run("shorten", true, false, false)
Run("shorten + merge", true, false, true)
Run("shorten + merge + colors", true, true, true)
Run("colors only", false, true, false)

local mana = Hook(Enum.TooltipDataType.Spell, "SpellEfficiency")
local env = getfenv(mana)
local added = {}
local spellTip = {
    IsForbidden = function() return false end,
    AddLine = function(_, t) added[#added + 1] = t end,
    NumLines = function() return #added end,
    GetName = function() return "GameTooltip" end,
}
env.GameTooltip = spellTip
C_Spell.GetSpellPowerCost = function() return { { type = Enum.PowerType.Mana, cost = 125 } } end
C_Spell.GetSpellInfo = function() return { castTime = 1500 } end
GetSpellBonusHealing = function() return 100 end
GetSpellBonusDamage = function() return 100 end
UnitLevel = function() return 30 end
local eff = CUI._SpellEfficiency.Cfg()
eff.enabled = true
for _, style in ipairs({ "long", "short" }) do
    eff.style = style
    wipe(added)
    mana(spellTip, { id = 2061 })
    OUT:write("== mana " .. style .. ": " .. table.concat(added, " ## ") .. "\n")
end
eff.perManaSecond = true
wipe(added)
mana(spellTip, { id = 2061 })
OUT:write("== mana all three: " .. table.concat(added, " ## ") .. "\n")
