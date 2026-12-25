-- Tank Kit: pinning a co-tank moves the frame to them at once, whatever
-- capitals were typed and with or without the realm.
local CUI = rawget(_G, "CludesUI")
local mod = CUI._ModuleNS.CludesUITank
local frame = rawget(_G, "CoTankAuras")
if not (mod and frame) then OUT:write("no tank frame\n") return end
local names = { raid1 = { "Me" }, raid2 = { "Autotank" }, raid3 = { "Otherbear", "Draenor" } }
IsInRaid = function() return true end
GetNumGroupMembers = function() return 3 end
UnitExists = function(u) return u == "player" or names[u] ~= nil end
UnitIsUnit = function(a, b) return a == b or (a == "raid1" and b == "player") end
UnitName = function(u) local n = names[u] if n then return n[1], n[2] end return "Me" end
UnitGroupRolesAssigned = function() return "TANK" end
InCombatLockdown = function() return false end
local function Show(label)
    OUT:write(label, ": ", tostring(frame:GetAttribute("unit")), "\n")
end
local function Pin(text)
    mod.DB().pinnedTank = text
    if mod.Reassign then mod.Reassign() end
    Show("pinned " .. tostring(text))
end
HARNESS_FIRE_EVENT("GROUP_ROSTER_UPDATE")
Show("start")
Pin("otherbear")
Pin("Otherbear-Draenor")
Pin(nil)
