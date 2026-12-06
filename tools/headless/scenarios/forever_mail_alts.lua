-- Mail Alts: Alt Item Counts on an item tooltip (another character holds the
-- item in bags, bank and mail).
local CUI = rawget(_G, "CludesUI")
local MA = CUI._MailAlts
if not MA then
    OUT:write("== no Mail Alts on this client\n")
    return
end
MA.Cfg().altCounts = true
MA.Apply()
local realmKey = (GetRealmName() or "?") .. "-" .. (UnitFactionGroup("player") or "")
local alts = MA.Cfg().alts
alts[realmKey] = alts[realmKey] or {}
alts[realmKey]["Tamsin Vale"] = { class = "MAGE", level = 30, bags = { [2589] = 3 }, bank = { [2589] = 1 }, mail = { [2589] = 2 }, full = true }

local lines = {}
local tooltip = {
    AddDoubleLine = function(_, left, right) lines[#lines + 1] = tostring(left) .. " = " .. tostring(right) end,
    AddLine = function(_, text) lines[#lines + 1] = tostring(text) end,
}
for _, entry in ipairs(TooltipDataProcessor.postCalls) do
    pcall(entry[2], tooltip, { id = 2589 })
end
OUT:write("== tooltip:\n")
for _, line in ipairs(lines) do
    if line:find("Total owned") or line:find("Tamsin") then
        OUT:write("  " .. line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "\n")
    end
end
