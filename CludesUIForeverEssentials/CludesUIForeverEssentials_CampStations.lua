if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_CampStations.lua  (WoW Forever only)
--  Camp Station Alert (off by default): when another player places a camp
--  workstation (a Sewing Machine, Loom, Anvil, Alchemy Laboratory and the
--  rest of the profession tables), chat names who and what, and a map ping
--  sounds (optional), so you can walk over and craft at it.
--
--  It watches successful casts of those camp spells. The game reports casts
--  only for players it is tracking: your party or raid, your target, focus
--  and mouseover, and anyone with a nameplate showing (friendly nameplates on
--  to catch strangers). No combat log.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("campStations", { enabled = false, sound = true, own = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

-- The camp spells that place a profession workstation, with English names
-- for when the game has not loaded the spell yet (the shown name comes from
-- the game, in the client's language).
local STATIONS = {
    [1263005] = "Fermenter",
    [1263078] = "Alchemy Laboratory",
    [1263041] = "Anvil",
    [1263073] = "Master Forge",
    [1263067] = "Iron Oven",
    [1263056] = "Arcane Salvager",
    [1263082] = "Arcane Forge",
    [1263034] = "Repair Bot",
    [1263083] = "Anarchist's Workbench",
    [1262996] = "Toxin Study",
    [1263001] = "Plague Doctor's Laboratory",
    [1263031] = "Tanning Rack",
    [1263079] = "Sewing Machine",
    [1263071] = "Molten Foundry",
    [1262982] = "Trapper's Workbench",
    [1263032] = "Spinning Wheel",
    [1263080] = "Loom",
}

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

-- One cast arrives once per unit token the game tracks it under (party1,
-- target, a nameplate...): each cast is said once.
local said = {}

local function Say(name, spellID)
    local station = (C_Spell and C_Spell.GetSpellName and Plain(C_Spell.GetSpellName(spellID))) or STATIONS[spellID]
    CUI.Print("|cff4cc9f0" .. CUI.L("Camp:") .. "|r " .. CUI.Lf("%s placed a camp station: %s.", name, station))
    if Get("sound") and PlaySound and SOUNDKIT and SOUNDKIT.MAP_PING then PlaySound(SOUNDKIT.MAP_PING, "Master") end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, _, unit, castGUID, spellID)
    spellID = Plain(spellID)
    if not (spellID and STATIONS[spellID]) then return end
    if not Plain(unit) then return end
    local isMe = UnitIsUnit(unit, "player")
    if isMe and not Get("own") then return end
    if not isMe and not (UnitIsPlayer(unit) and UnitIsFriend("player", unit)) then return end
    local key = Plain(castGUID)
    if key then
        if said[key] then return end
        said[key] = true
        C_Timer.After(5, function() said[key] = nil end)
    end
    local name = Plain(UnitName(unit))
    if not name then return end
    Say(name, spellID)
end)

local function Apply()
    events:UnregisterAllEvents()
    wipe(said)
    if not Enabled() then return end
    events:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
end

CUI._CampStations = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
