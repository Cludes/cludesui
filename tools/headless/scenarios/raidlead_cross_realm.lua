-- Raid Lead with players from another realm: their ready check report and
-- version answer count, they are not invited again, and they can be promoted.
local CUI = rawget(_G, "CludesUI")
local mod = CUI and CUI._ModuleNS and CUI._ModuleNS.CludesUIRaidLead
if not (mod and mod.ShowReadyWindow) then OUT:write("== no raid lead\n") return end

-- Ann (own realm), Bob of Silvermoon, and a second Ann from Silvermoon.
local group = { { "Ann" }, { "Bob", "Silvermoon" }, { "Ann", "Silvermoon" } }
local function Full(m) return m[2] and (m[1] .. "-" .. m[2]) or m[1] end
GetNormalizedRealmName = function() return "Myrealm" end
Ambiguate = function(name) return (name:gsub("%-Myrealm$", "")) end
GetNumGroupMembers = function() return #group end
IsInRaid = function() return true end
IsInGroup = function(category) return category ~= LE_PARTY_CATEGORY_INSTANCE end
local realUnitName = UnitName
UnitName = function(unit)
    local idx = type(unit) == "string" and tonumber(unit:match("^raid(%d+)$"))
    if idx then return group[idx][1], group[idx][2] end
    if unit == "player" then return "Ann" end
    return realUnitName(unit)
end
-- As the game: a name finds a player of another realm only with the realm.
local function ByName(name)
    for _, m in ipairs(group) do
        if Full(m) == name then return true end
    end
    return false
end
UnitInParty, UnitInRaid = ByName, ByName
UnitIsUnit = function(a, b) return a == b or (a == "Ann" and b == "player") end
UnitIsGroupLeader = function(unit) return unit == "player" or unit == "Ann" end
UnitIsGroupAssistant = function() return false end
local lines, invited, promoted = {}, {}, {}
CUI.Print = function(m) lines[#lines + 1] = (m:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
C_PartyInfo.InviteUnit = function(n) invited[#invited + 1] = n end
C_PartyInfo.PromoteToAssistant = function(n) promoted[#promoted + 1] = n end

mod.ShowReadyWindow()
for _, sender in ipairs({ "Bob-Silvermoon", "Ann-Silvermoon" }) do
    HARNESS_FIRE_EVENT("CHAT_MSG_ADDON", "CUIRL", "R|100|620|||", "RAID", sender)
end
local win = _G.CludesUIRaidLeadReadyCheck
local rows = {}
for _, region in ipairs({ win:GetRegions() }) do
    if region.GetObjectType and region:GetObjectType() == "FontString" and region ~= win.title and region:IsShown() then
        local text = (region:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        rows[#rows + 1] = text:gsub("  Item Level.*", "")
    end
end
table.sort(rows)
OUT:write("== ready check rows: " .. table.concat(rows, " ; ") .. "\n")

mod.VersionCheck()
HARNESS_FIRE_EVENT("CHAT_MSG_ADDON", "CUIRL", "V|1.7.1", "RAID", "Bob-Silvermoon")
wipe(lines)
HARNESS_ADVANCE(6)
for _, l in ipairs(lines) do OUT:write("== " .. l .. "\n") end

local cfg = mod.InviteSettings()
cfg.list, cfg.promote = "Ann, Bob-Silvermoon, Cid-Silvermoon", "bob-silvermoon"
wipe(lines)
mod.InviteList()
OUT:write("== invited: " .. table.concat(invited, ", ") .. "\n")
mod.PromoteList()
OUT:write("== promoted: " .. table.concat(promoted, ", ") .. "\n")
