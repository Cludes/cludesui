if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_RealReminder.lua  (WoW Forever only)
--  Undermine Real Reminder: at level 60, a boss killed in an endgame dungeon
--  drops a Tarnished Undermine Real on its first kill of the day. If none
--  reaches your bags (and no loot window shows one) soon after the kill, a
--  warning says to loot the boss. A boss already killed today on this
--  character is skipped. Read from ENCOUNTER_END, loot and bags, never the
--  combat log.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("realReminder", { enabled = true, sound = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local REAL = 226404
local MAX_LEVEL = 60
local WAIT = 30 -- seconds after the kill before the reminder
-- Instances whose bosses drop Reals: Blackrock Depths, Lower and Upper
-- Blackrock Spire, Dire Maul, Scholomance, Stratholme.
local INSTANCES = { [230] = true, [229] = true, [429] = true, [289] = true, [329] = true }

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local watch -- { boss, count, timer } while a kill waits for its Real

-- This character's kills: encounterID -> when the daily reset after it falls.
local function Kills()
    local cfg = Cfg()
    cfg.kills = cfg.kills or {}
    local key = (Plain(UnitName("player")) or "?") .. "-" .. (Plain(GetRealmName()) or "?")
    cfg.kills[key] = cfg.kills[key] or {}
    local kills, now = cfg.kills[key], time()
    for id, until_ in pairs(kills) do
        if until_ <= now then kills[id] = nil end
    end
    return kills
end

local function NextReset()
    local left = C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset and C_DateAndTime.GetSecondsUntilDailyReset()
    if not left and GetQuestResetTime then left = GetQuestResetTime() end
    left = Plain(left)
    if type(left) ~= "number" or left <= 0 then return nil end
    return time() + left
end

local function Count() return C_Item.GetItemCount(REAL) or 0 end

local function Stop()
    if watch and watch.timer then watch.timer:Cancel() end
    watch = nil
end

local function Show(boss)
    local text = CUI.Lf("Loot %s: it drops a Tarnished Undermine Real.", boss)
    if RaidNotice_AddMessage and RaidWarningFrame then
        RaidNotice_AddMessage(RaidWarningFrame, text, { r = 1, g = 0.82, b = 0.2 })
    end
    CUI.Print("|cffffd133" .. text .. "|r")
    if Get("sound") and PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then PlaySound(SOUNDKIT.RAID_WARNING, "Master") end
end

local function Check()
    if not watch then return end
    local boss, before = watch.boss, watch.count
    watch = nil
    if Count() > before then return end
    Show(boss)
end

local function OnKill(encounterID, name, success)
    encounterID, name, success = Plain(encounterID), Plain(name), Plain(success)
    if success ~= 1 or type(encounterID) ~= "number" then return end
    if Plain(UnitLevel("player")) ~= MAX_LEVEL then return end
    local _, kind, _, _, _, _, _, instanceID = GetInstanceInfo()
    if kind ~= "party" or not INSTANCES[Plain(instanceID)] then return end
    local kills = Kills()
    if kills[encounterID] then return end
    local reset = NextReset()
    if reset then kills[encounterID] = reset end
    Stop()
    watch = { boss = type(name) == "string" and name ~= "" and name or CUI.L("the boss"), count = Count() }
    watch.timer = C_Timer.NewTimer(WAIT, Check)
end

-- A loot window holding a Real, or one in the bags: no reminder.
local function OnLoot()
    if not watch then return end
    for slot = 1, (GetNumLootItems and GetNumLootItems() or 0) do
        local link = Plain(GetLootSlotLink(slot))
        if type(link) == "string" and link:find("item:" .. REAL .. ":", 1, true) then
            Stop()
            return
        end
    end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, ...)
    if event == "ENCOUNTER_END" then
        local encounterID, name, _, _, success = ...
        OnKill(encounterID, name, success)
    elseif event == "LOOT_OPENED" then
        OnLoot()
    elseif event == "BAG_UPDATE_DELAYED" then
        if watch and Count() > watch.count then Stop() end
    end
end)

local function Apply()
    events:UnregisterAllEvents()
    if not Enabled() then
        Stop()
        return
    end
    events:RegisterEvent("ENCOUNTER_END")
    events:RegisterEvent("LOOT_OPENED")
    events:RegisterEvent("BAG_UPDATE_DELAYED")
end

CUI._RealReminder = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
