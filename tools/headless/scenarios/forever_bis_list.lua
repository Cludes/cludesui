-- Best in Slot (CludesUIForeverEssentials_BiS.lua, Forever): a first-ever
-- import works (no list saved yet), and a third ring takes the first ring
-- slot with chat naming the ring it replaced.
local CUI = rawget(_G, "CludesUI")
local BI = CUI._BiS
local mod = CUI._ModuleNS and CUI._ModuleNS.CludesUIForeverEssentials
if not (BI and mod and mod.ImportBis) then
    OUT:write("== no BiS on this client\n")
    return
end
local said = {}
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local _, class = UnitClass("player")
CludesUIDB.bis = nil
local ok, err = pcall(mod.ImportBis, "CUIBIS1:" .. class .. ":1=16866,11=18821,12=17063")
OUT:write(("== first import: ok %s %s | %s\n"):format(tostring(ok), ok and "" or tostring(err), table.concat(said, " / ")))
wipe(said)
local NAMES = { [18821] = "Quick Strike Ring", [17063] = "Band of Accuria", [19384] = "Master Dragonslayer's Ring" }
C_Item.GetItemInfo = function(id) return NAMES[id], "[" .. tostring(NAMES[id]) .. "]" end
C_Item.GetItemInfoInstant = function(id) return id, nil, nil, "INVTYPE_FINGER" end
mod.ToggleBis(19384)
OUT:write("== third ring: " .. table.concat(said, " / ") .. "\n")
