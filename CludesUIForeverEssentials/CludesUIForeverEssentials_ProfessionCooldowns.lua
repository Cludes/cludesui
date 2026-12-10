if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_ProfessionCooldowns.lua  (WoW Forever only)
--  Profession Cooldowns: any spell you cast with a cooldown of more than six
--  hours (transmutes, Mooncloth and the like; the Hearthstone and class
--  cooldowns are shorter) is remembered per character with when it is ready
--  again. /ccd lists them for all your characters; logging in says which
--  are ready now, on any character, and while you play a chat line says so
--  once when one becomes ready. Nothing is listed by hand, so new ones are
--  picked up as you use them.
--  Account data outside the settings: CludesUIDB.professionCooldowns[guid].
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("professionCooldowns", { enabled = true, remindAtLogin = true, remindWhenReady = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local LONG = 6 * 3600 -- shorter cooldowns are not profession ones

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local function Store()
    local all = CludesUIDB.professionCooldowns
    if type(all) ~= "table" then
        all = {}
        CludesUIDB.professionCooldowns = all
    end
    return all
end

local function Mine()
    local guid = Plain(UnitGUID("player"))
    if not guid then return nil end
    local all = Store()
    local _, class = UnitClass("player")
    local entry = all[guid] or { spells = {} }
    entry.name, entry.class = UnitName("player"), class
    all[guid] = entry
    return entry
end

-- A spell's ready time (clock time) when it is on a long cooldown, else nil.
local function ReadyAt(spellID)
    local cd = C_Spell.GetSpellCooldown(spellID)
    local start, duration = cd and Plain(cd.startTime), cd and Plain(cd.duration)
    if not (start and duration and duration > LONG) then return nil end
    return time() + (start + duration - GetTime())
end

-- After a cast: a long cooldown is remembered with its ready time. Spells
-- that share it (every transmute shares one) are dropped, so an older
-- transmute is not listed as ready while the new one runs.
local function Note(spellID)
    local readyAt = ReadyAt(spellID)
    if not readyAt then return end
    local mine = Mine()
    if not mine then return end
    local shared = {}
    for otherID in pairs(mine.spells) do
        local otherReady = otherID ~= spellID and ReadyAt(otherID)
        if otherReady and math.abs(otherReady - readyAt) < 5 then shared[#shared + 1] = otherID end
    end
    for _, otherID in ipairs(shared) do
        mine.spells[otherID] = nil
    end
    mine.spells[spellID] = { name = C_Spell.GetSpellName(spellID) or ("#" .. spellID), readyAt = readyAt }
end

-- At login: this character's remembered cooldowns re-read from the game, so a
-- stored time that is off (a shared cooldown used by another spell, a
-- server reset) is corrected before anything is said.
local function Refresh()
    local mine = Mine()
    if not mine then return end
    local ids = {}
    for spellID in pairs(mine.spells) do
        ids[#ids + 1] = spellID
    end
    for _, spellID in ipairs(ids) do
        local spell = mine.spells[spellID]
        local readyAt = spell and ReadyAt(spellID)
        if readyAt then spell.readyAt = readyAt end
    end
end

local function Left(seconds)
    if seconds <= 0 then return CUI.L("ready") end
    local hours = math.floor(seconds / 3600)
    if hours >= 24 then return ("%dd %dh"):format(math.floor(hours / 24), hours % 24) end
    if hours >= 1 then return ("%dh %dm"):format(hours, math.floor(seconds % 3600 / 60)) end
    return ("%dm"):format(math.max(1, math.floor(seconds / 60 + 0.5)))
end

local function ClassName(entry)
    local cc = entry.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[entry.class]
    return cc and ("|cff%02x%02x%02x%s|r"):format(cc.r * 255, cc.g * 255, cc.b * 255, entry.name or "?") or (entry.name or "?")
end

-- Every remembered cooldown: { who, spell, left }, ready ones first.
local function All(now)
    now = now or time()
    local list = {}
    for _, entry in pairs(Store()) do
        if type(entry) == "table" and type(entry.spells) == "table" then
            for _, spell in pairs(entry.spells) do
                list[#list + 1] = { who = ClassName(entry), spell = spell.name, left = (spell.readyAt or now) - now }
            end
        end
    end
    table.sort(list, function(a, b) return a.left < b.left end)
    return list
end

local function Show()
    Refresh()
    local list = All()
    if #list == 0 then
        CUI.Print("|cff4cc9f0" .. CUI.L("Profession Cooldowns:") .. "|r " .. CUI.L("None yet. They are picked up when you use them (a transmute, Mooncloth and the like)."))
        return
    end
    CUI.Print("|cff4cc9f0" .. CUI.L("Profession Cooldowns:") .. "|r")
    for _, row in ipairs(list) do
        local when = row.left <= 0 and ("|cff60d080" .. CUI.L("ready") .. "|r") or Left(row.left)
        CUI.Print(("   %s: %s, %s"):format(row.who, row.spell, when))
    end
end

-- At login: the ones ready now, on any character.
local function Remind()
    local ready = {}
    for _, row in ipairs(All()) do
        if row.left <= 0 then ready[#ready + 1] = ("%s (%s)"):format(row.spell, row.who) end
    end
    if #ready > 0 then
        CUI.Print("|cff4cc9f0" .. CUI.L("Profession Cooldowns:") .. "|r " .. CUI.L("Ready:") .. " " .. table.concat(ready, ", ") .. ".")
    end
end

-- While you play: a cooldown seen still running this session says so once
-- when it becomes ready (checked every minute).
local waiting = {} -- guid .. spellID -> true while it was seen running
local function CheckReady()
    if not Get("remindWhenReady") then return end
    local now = time()
    for guid, entry in pairs(Store()) do
        if type(entry) == "table" and type(entry.spells) == "table" then
            for spellID, spell in pairs(entry.spells) do
                local key = tostring(guid) .. ":" .. tostring(spellID)
                if (spell.readyAt or now) > now then
                    waiting[key] = true
                elseif waiting[key] then
                    waiting[key] = nil
                    CUI.Print("|cff4cc9f0" .. CUI.L("Profession Cooldowns:") .. "|r "
                        .. CUI.Lf("%1$s is ready on %2$s.", spell.name or "?", ClassName(entry)))
                end
            end
        end
    end
end

SLASH_CUIPROFCD1 = "/ccd"
SlashCmdList.CUIPROFCD = Show

local events = CreateFrame("Frame")
local reminded = false
events:SetScript("OnEvent", function(_, event, unit, _, spellID)
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        spellID = Plain(spellID)
        -- The cooldown is set a moment after the cast.
        if spellID then C_Timer.After(1, function() Note(spellID) end) end
        return
    end
    -- PLAYER_ENTERING_WORLD: once a session.
    if not reminded then
        reminded = true
        C_Timer.After(5, function()
            Refresh()
            if Get("remindAtLogin") then Remind() end
        end)
    end
end)

local ticker
local function Apply()
    events:UnregisterAllEvents()
    if ticker then ticker:Cancel() end
    ticker = nil
    if not Enabled() then return end
    events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    CheckReady()
    ticker = C_Timer.NewTicker(60, CheckReady)
end

CUI._ProfessionCooldowns = { Get = Get, Cfg = Cfg, Apply = Apply, Show = Show, All = All, Note = Note, Refresh = Refresh, Remind = Remind, CheckReady = CheckReady }

F.Start(Apply)
