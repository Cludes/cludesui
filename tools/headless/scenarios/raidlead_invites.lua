-- Raid Lead invites: a long roster's waiting names are not sent to a later
-- group, and an assistant who leaves and returns is promoted again.
local CUI = rawget(_G, "CludesUI")
local mod = CUI._ModuleNS.CludesUIRaidLead
if not (mod and mod.InviteSettings) then OUT:write("no raid lead\n") return end
local group = { "Me" }
local invited, promotedNames, inRaid = {}, {}, false
IsInGroup = function() return #group > 1 end
IsInRaid = function() return inRaid end
GetNumGroupMembers = function() return #group > 1 and #group or 0 end
UnitIsGroupLeader = function(u) return u == "player" end
UnitIsGroupAssistant = function() return false end
UnitName = function(u)
    if u == "player" then return group[1] end
    local i = tonumber(u:match("%d+"))
    if u:find("raid") then return group[i] end
    return group[i + 1]
end
C_PartyInfo.InviteUnit = function(n) invited[#invited + 1] = n end
C_PartyInfo.ConvertToRaid = function() inRaid = true end
C_PartyInfo.PromoteToAssistant = function(n) promotedNames[#promotedNames + 1] = n end
local cfg = mod.InviteSettings()
cfg.list = "A B C D E F"
local function Show(label)
    OUT:write(label, ": invited ", table.concat(invited, " "), " | promoted ", table.concat(promotedNames, " "), "\n")
    wipe(invited)
    wipe(promotedNames)
end
local function Roster() HARNESS_FIRE_EVENT("GROUP_ROSTER_UPDATE") HARNESS_ADVANCE(2) end
mod.InviteList()
Show("invite six, solo")
HARNESS_ADVANCE(600)
group = { "Me", "Stranger" }
Roster()
Show("a group ten minutes later")
cfg.autoPromote, cfg.promote = true, "A"
inRaid, group = true, { "Me", "A" }
Roster()
Show("assistant joins")
group = { "Me", "Stranger" }
Roster()
group = { "Me", "Stranger", "A" }
Roster()
Show("assistant left and came back")
