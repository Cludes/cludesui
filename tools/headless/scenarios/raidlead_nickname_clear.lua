-- Raid Lead nicknames: clearing yours is sent out, so others drop it; a player
-- who never set one sends nothing.
local CUI = rawget(_G, "CludesUI")
local mod = CUI._ModuleNS.CludesUIRaidLead
if not (mod and mod.SetMyNickname) then OUT:write("no raid lead\n") return end
local sent = {}
mod.SendNickname = function(nick, channel) sent[#sent + 1] = (channel or "group") .. "='" .. nick .. "'" end
IsInGuild = function() return true end
IsInGroup = function() return true end
local function Show(label)
    OUT:write(label, ": ", table.concat(sent, " "), "\n")
    wipe(sent)
end
CludesUIDB.cuiNickname = nil
HARNESS_FIRE_EVENT("GROUP_JOINED")
HARNESS_ADVANCE(100)
Show("never set, join")
mod.SetMyNickname("Bear")
Show("set")
mod.SetMyNickname("")
Show("cleared")
