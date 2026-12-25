-- Drop Source on Tooltips (CludesUIForeverEssentials_Journal.lua, Forever):
-- off by default; on, a boss's item names the boss, dungeon and chance, a
-- trash drop says trash, an item the Journal does not list adds nothing; the
-- options row is built on the Dungeons page.
local CUI = rawget(_G, "CludesUI")
local DS = CUI._DropSource
if not DS then
    OUT:write("== no Drop Source on Tooltips on this client\n")
    return
end
local function Show(label, id)
    OUT:write("== " .. label .. ": " .. table.concat(DS.Lines(id) or { "nothing" }, " / ") .. "\n")
end
Show("boss item", 6908)
Show("unknown item", 1)
Show("trash item", 287036)
local added = 0
for _, id in ipairs({ 6908, 6907, 11121, 888, 3078 }) do
    if DS.Lines(id) then added = added + 1 end
end
OUT:write("== Blackfathom items with a source: " .. added .. "\n")
OUT:write("== on by default " .. tostring(DS.Get("enabled")) .. "\n")
CUI:SelectModule("CludesUIForeverEssentials")
CUI:SelectPage("Dungeons")
local found = false
local function Walk(f, d)
    if d > 14 or found then return end
    for _, r in ipairs({ f:GetRegions() }) do
        if r.GetText and r:GetText() == "Drop Source on Tooltips" then found = true end
    end
    for _, ch in ipairs({ f:GetChildren() }) do Walk(ch, d + 1) end
end
Walk(CUI._scrollFrame, 0)
OUT:write("== options row: " .. tostring(found) .. "\n")
