-- Info Bar bar lifecycle: create a bar from a template, rename it, add blocks
-- (the Fill Remaining block follows the last one), delete it again. Lists
-- the bars and the fill block at each step.
local CUI = rawget(_G, "CludesUI")
local mod = CUI._ModuleNS and CUI._ModuleNS.CludesUIDataBars
if not mod then
    OUT:write("== no Info Bar on this client\n")
    return
end
local function Bars()
    local out = {}
    for _, bar in ipairs(mod.BarsInOrder()) do
        out[#out + 1] = ("%s#%s(%d blocks, fill %s)"):format(tostring(bar.name), tostring(bar.id), #(bar.blocks or {}),
            tostring(mod.EnsureFillBlock(bar)))
    end
    return table.concat(out, ", ")
end
OUT:write("== start: " .. Bars() .. "\n")
local bar = mod.CreateBar("empty")
OUT:write("== created: " .. Bars() .. "\n")
mod.RenameBar(bar.id, "Scenario Bar")
mod.AddBlock(bar.id, "clock")
mod.AddBlock(bar.id, "gold")
OUT:write("== renamed, two blocks: " .. Bars() .. "\n")
mod.ApplyBar(bar.id)
OUT:write("== frame " .. tostring(rawget(_G, "CludesUIDataBarsBar" .. bar.id) ~= nil) .. "\n")
mod.DeleteBar(bar.id)
OUT:write("== deleted: " .. Bars() .. "\n")
