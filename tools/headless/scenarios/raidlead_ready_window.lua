-- Raid Lead ready check window (ReadyCheck.lua): reports from four players
-- (all good, low durability with missing enchants and consumables, buffs
-- hidden, a cooldown out), an older four-field report, and a member with no
-- report; logs each row's text in order.
local CUI = rawget(_G, "CludesUI")
local mod = CUI and CUI._ModuleNS and CUI._ModuleNS.CludesUIRaidLead
OUT:write("== raidlead " .. tostring(mod ~= nil and mod.ReceiveReadyReport ~= nil) .. "\n")
if not (mod and mod.ReceiveReadyReport and mod.ShowReadyWindow) then return end

local roster = { "Ann", "Bob", "Cid", "Dee", "Eve", "Fay" }
GetNumGroupMembers = function() return #roster end
IsInRaid = function() return true end
local realUnitName = UnitName
UnitName = function(unit)
    local idx = type(unit) == "string" and tonumber(unit:match("^raid(%d+)$"))
    if idx then return roster[idx] end
    return realUnitName(unit)
end

mod.ShowReadyWindow()
mod.ReceiveReadyReport("Ann", "100|620|||")
mod.ReceiveReadyReport("Bob", "12|598|Feet,Ring|Rallying Cry|Flask,Food")
mod.ReceiveReadyReport("Cid", "90|610|||?")
mod.ReceiveReadyReport("Dee", "80|615|Head|Barrier|")
mod.ReceiveReadyReport("Eve", "70|605|Chest|")

local win = _G.CludesUIRaidLeadReadyCheck
OUT:write("== title " .. tostring(win and win.title and win.title:GetText()) .. "\n")
local rows = {}
for _, region in ipairs({ win:GetRegions() }) do
    if region.GetObjectType and region:GetObjectType() == "FontString" and region ~= win.title and region:IsShown() then
        local _, _, _, _, y = region:GetPoint(1)
        rows[#rows + 1] = { y = y or 0, text = region:GetText() or "" }
    end
end
table.sort(rows, function(a, b) return a.y > b.y end)
for _, row in ipairs(rows) do
    OUT:write("row " .. row.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "\n")
end
OUT:write(("== height %d\n"):format(win:GetHeight()))
