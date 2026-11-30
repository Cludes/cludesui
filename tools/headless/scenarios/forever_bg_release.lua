-- Release in Battlegrounds (CludesUIForeverEssentials_BGRelease.lua,
-- Forever): off, dying in a battleground releases nothing; on, it releases;
-- in the open world, no; with a soulstone, no; a blocked RepopMe switches
-- the feature off.
local CUI = rawget(_G, "CludesUI")
local BR = CUI._BGRelease
if not BR then
    OUT:write("== no Release in Battlegrounds on this client\n")
    return
end
local kind, stone = "pvp", false
local released = 0
IsInInstance = function() return kind ~= "none", kind end
UnitIsDead = function(u) return u == "player" end
HasSoulstone = function() return stone end
C_DeathInfo = C_DeathInfo or {}
C_DeathInfo.GetSelfResurrectOptions = function() return stone and { { name = "Use Soulstone" } } or {} end
RepopMe = function() released = released + 1 end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Die(label)
    HARNESS_FIRE_EVENT("PLAYER_DEAD")
    for _ = 1, 10 do HARNESS_ADVANCE(0.1) end
    OUT:write(("== %s: released %d\n"):format(label, released))
    released = 0
end
CludesUIDB.bgRelease = nil
BR.Apply()
Die("off (default), in a battleground")
BR.Cfg().enabled = true
BR.Apply()
Die("on, in a battleground")
kind = "none"
Die("on, in the open world")
kind, stone = "pvp", true
Die("on, with a soulstone")
stone = false
HARNESS_FIRE_EVENT("ADDON_ACTION_BLOCKED", "CludesUIForeverEssentials", "RepopMe()")
OUT:write("== after a block: setting " .. tostring(BR.Get("enabled")) .. " | " .. table.concat(said, " / ") .. string.char(10))
Die("after the block")
CUI.Print = oldPrint
