if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_AltRested.lua  (WoW Forever only)
--  Alt Rested XP: /calts lists your other characters with the rested XP they
--  have built up since you logged them out, as a share of their level, and
--  when they will be fully rested. Each character's level, XP, rested XP and
--  whether it was resting are saved as you log out (and as they change); the
--  rest is worked out: 5% of a level per 8 hours at an inn or in a city, a
--  quarter of that elsewhere, up to a level and a half.
--  Account data outside the settings: CludesUIDB.altRested[guid].
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("altRested", { enabled = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local EIGHT_HOURS = 8 * 3600
local RATE_RESTING, RATE_OUTSIDE, CAP = 0.05, 0.0125, 1.5

local function Store()
    local all = CludesUIDB.altRested
    if type(all) ~= "table" then
        all = {}
        CludesUIDB.altRested = all
    end
    return all
end

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

-- The level cap (0 when the game does not say).
local function LevelCap()
    local most = (GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion()) or 0
    if most <= 0 and GetMaxPlayerLevel then most = GetMaxPlayerLevel() or 0 end
    return most
end

-- Saves this character's state (none at the level cap: no XP to rest for; the
-- XP bar's size can still read above 0 there).
local function Save()
    local guid, max = Plain(UnitGUID("player")), Plain(UnitXPMax("player"))
    if not guid then return end
    local cap = LevelCap()
    if not (max and max > 0) or (cap > 0 and (UnitLevel("player") or 0) >= cap) then
        Store()[guid] = nil
        return
    end
    local _, class = UnitClass("player")
    Store()[guid] = {
        name = UnitName("player"),
        realm = GetRealmName(),
        class = class,
        level = UnitLevel("player"),
        max = max,
        rested = GetXPExhaustion() or 0,
        resting = IsResting() and true or false,
        at = time(),
    }
end

-- An alt's rested XP now (estimated) and the seconds until it is full.
local function Estimate(alt, now)
    local cap = alt.max * CAP
    local perSecond = (alt.resting and RATE_RESTING or RATE_OUTSIDE) * alt.max / EIGHT_HOURS
    local rested = math.min(cap, (alt.rested or 0) + math.max(0, now - (alt.at or now)) * perSecond)
    local left = rested >= cap and 0 or (cap - rested) / perSecond
    return rested, left
end

local function Duration(seconds)
    local hours = math.floor(seconds / 3600 + 0.5)
    if hours >= 48 then return ("%d days"):format(math.floor(hours / 24 + 0.5)) end
    if hours >= 1 then return ("%dh"):format(hours) end
    return ("%dm"):format(math.max(1, math.floor(seconds / 60 + 0.5)))
end

-- Lines for every other character, most rested first.
local function Lines(now)
    now = now or time()
    local me = Plain(UnitGUID("player"))
    local list = {}
    for guid, alt in pairs(Store()) do
        if
            guid ~= me and type(alt) == "table" and alt.max and alt.max > 0
            and not (LevelCap() > 0 and (alt.level or 0) >= LevelCap())
        then
            local rested, left = Estimate(alt, now)
            list[#list + 1] = { alt = alt, share = rested / alt.max, left = left }
        end
    end
    table.sort(list, function(a, b) return a.share > b.share end)
    local lines = {}
    for _, entry in ipairs(list) do
        local alt = entry.alt
        local cc = alt.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[alt.class]
        local name = cc and ("|cff%02x%02x%02x%s|r"):format(cc.r * 255, cc.g * 255, cc.b * 255, alt.name or "?") or (alt.name or "?")
        local state = entry.left <= 0 and CUI.L("fully rested")
            or CUI.Lf("full in %s", Duration(entry.left)) .. (alt.resting and "" or (" " .. CUI.L("(not at an inn)")))
        lines[#lines + 1] = CUI.Lf("%s %d: %d%% of a level rested, %s", name, alt.level or 0, math.floor(entry.share * 100 + 0.5), state)
    end
    return lines
end

local PREFIX = "|cff4cc9f0" .. CUI.L("Alt Rested XP:") .. "|r "

local function Show()
    local lines = Lines()
    if #lines == 0 then
        CUI.Print(PREFIX .. CUI.L("Log in to your other characters once so they can be counted."))
        return
    end
    CUI.Print("|cff4cc9f0" .. CUI.L("Alt Rested XP (estimated):") .. "|r")
    for _, line in ipairs(lines) do
        CUI.Print("   " .. line)
    end
    CUI.Print("   |cff999999" .. CUI.L("Deleted a character? /calts forget <name> takes it off the list.") .. "|r")
end

-- "/calts forget <name>": drops a deleted (or renamed) character. Names are
-- matched without regard to case; the same name on two realms drops both.
local function Forget(name)
    local typed = name and strtrim(name) or ""
    name = typed:lower()
    if name == "" then
        CUI.Print(PREFIX .. CUI.L("Type a name after /calts forget."))
        return
    end
    local me = Plain(UnitGUID("player"))
    local dropped
    for guid, alt in pairs(Store()) do
        if guid ~= me and type(alt) == "table" and type(alt.name) == "string" and alt.name:lower() == name then
            Store()[guid] = nil
            dropped = alt.name
        end
    end
    if dropped then
        CUI.Print(PREFIX .. CUI.Lf("%s is off the list.", dropped))
    else
        CUI.Print(PREFIX .. CUI.Lf("No other character named %s is on the list.", typed))
    end
end

SLASH_CUIALTRESTED1 = "/calts"
SlashCmdList.CUIALTRESTED = function(msg)
    local word, rest = strtrim(msg or ""):match("^(%S*)%s*(.-)$")
    if word and word:lower() == "forget" then return Forget(rest) end
    Show()
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", Save)

local function Apply()
    events:UnregisterAllEvents()
    if not Enabled() then return end
    for _, ev in ipairs({ "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD", "PLAYER_UPDATE_RESTING", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION" }) do
        events:RegisterEvent(ev)
    end
end

CUI._AltRested = { Get = Get, Cfg = Cfg, Apply = Apply, Show = Show, Forget = Forget, Lines = Lines, Save = Save, Estimate = Estimate }

F.Start(Apply)
