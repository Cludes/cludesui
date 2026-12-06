-- Gathering Skill in Tooltips (Forever): a Copper Vein's tooltip gains
-- "(1)" after "Requires Mining", colored by your skill. First with Mining in
-- the first profession slot, then with that slot empty and Mining in the
-- second (GetProfessions returns nil, index): the skill must still be found.
local CUI = rawget(_G, "CludesUI")
local GS = CUI._GatherSkill
if not (GS and CUI.IS_FOREVER) then
    OUT:write("== no Gathering Skill on this client\n")
    return
end
local hook
GS.Cfg().enabled = true
GS.Apply()
for _, rec in ipairs(TooltipDataProcessor.postCalls) do
    local info = debug.getinfo(rec[2], "S")
    if rec[1] == Enum.TooltipDataType.Object and info.source:find("GatherSkill", 1, true) then hook = rec[2] end
end
if not hook then
    OUT:write("== no object hook\n")
    return
end
C_Spell.GetSpellName = function(id) return id == 2575 and "Mining" or "Herbalism" end
local slots
GetProfessions = function() return unpack(slots, 1, 5) end
GetProfessionInfo = function() return "Mining", 136248, 30, 300, 0, 0, 186 end
local line = { text = "Requires Mining", color = nil }
function line:GetText() return self.text end
function line:SetText(t) self.text = t end
function line:SetTextColor(r, g, b) self.color = ("%.2f %.2f %.2f"):format(r, g, b) end
_G.GameTooltipTextLeft2 = line
local tip = rawget(_G, "GameTooltip")
tip.NumLines = function() return 2 end
local function Hover(label, professionSlots)
    slots = professionSlots
    line.text, line.color = "Requires Mining", nil
    hook(tip, { lines = { { leftText = "Copper Vein" } } })
    OUT:write(("== %s: %s, color %s\n"):format(label, line.text, tostring(line.color)))
end
Hover("Mining in slot 1", { 3, nil, nil, nil, nil, n = 5 })
Hover("slot 1 empty, Mining in slot 2", { nil, 3, nil, nil, nil, n = 5 })
Hover("no professions", { nil, nil, nil, nil, nil, n = 5 })
