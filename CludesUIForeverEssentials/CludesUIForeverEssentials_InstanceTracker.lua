if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_InstanceTracker.lua  (WoW Forever only)
--  Instance Tracker: how many new dungeons and raids the account has entered
--  in the last hour against the game's cap (10 an hour on Forever, a
--  setting in case that changes), when the next one frees up, and a timer
--  for the run you are in. Leaving an instance prints a summary: time,
--  bosses killed, deaths, experience (with the share of a level and the pace
--  per hour), gold gained and items looted. The last runs are kept per
--  character.
--
--  Re-entering the same copy (after a wipe, say) is not a new instance. The
--  copy is read from a creature's GUID inside (its zone UID field), so the
--  count is taken back as soon as you target or mouse over anything that
--  shows the copy is one you were already in this hour. A reload or login
--  inside an instance never counts.
-------------------------------------------------------------------------------
local _, module = ...

local DEFAULTS = { enabled = false, cap = 10, hud = true, summary = true, pastRuns = true }
local F = module.Feature(
    "instanceTracker",
    DEFAULTS,
    { point = "TOPRIGHT", relPoint = "TOPRIGHT", x = -220, y = -220 }
)
local Get, Enabled = F.Get, F.Enabled

local HOUR = 3600
local KEEP_RUNS = 20

local function Say(textValue) CUI.Print("|cff4cc9f0Instances:|r " .. CUI.SentenceCase(textValue)) end
local function Font() return CUI.GetFontPath("essentials") end
local function Secret(val) return issecretvalue and issecretvalue(val) end

-- Account store: entries = { {t, map, copy}, ... } for the last hour;
-- runs[guid] = { {name, start, seconds, deaths, xp, items, bosses, money}, ... } newest first.
local function Store()
    local cfg = F.Cfg()
    cfg.entries = cfg.entries or {}
    cfg.runs = cfg.runs or {}
    return cfg
end

local function Prune()
    local nowTime, keep = time(), {}
    for _, entry in ipairs(Store().entries) do
        if nowTime - entry.t < HOUR then keep[#keep + 1] = entry end
    end
    Store().entries = keep
    return keep
end

--- Count this hour and seconds until the oldest one frees (nil when none).
function module.InstanceCount()
    local list = Prune()
    local oldest
    for _, entry in ipairs(list) do
        if not oldest or entry.t < oldest then oldest = entry.t end
    end
    return #list, oldest and (oldest + HOUR - time()) or nil
end

local visit -- { map, name, start, entry, deaths, xp, items, copy }
local lastXP, lastMax

local function InGroupInstance()
    local inside, kind = IsInInstance()
    return inside and (kind == "party" or kind == "raid")
end

-- The copy (zone UID) a creature GUID names: Creature-0-server-instance-zoneUID-id-spawn.
local function CopyFrom(unitToken)
    local unitGuid = UnitGUID(unitToken)
    if not unitGuid or Secret(unitGuid) then return nil end
    local kind, _, _, _, zoneUID = strsplit("-", unitGuid)
    if kind == "Creature" or kind == "Vehicle" or kind == "GameObject" then
        return zoneUID ~= "0" and zoneUID or nil
    end
end

local copyEvents = CreateFrame("Frame")
local function ReadCopy(unitToken)
    if not visit or visit.copy then return end
    local copy = CopyFrom(unitToken)
    if not copy then return end
    visit.copy = copy
    copyEvents:UnregisterAllEvents()
    local record = visit.entry
    if record then record.copy = copy end
    -- The same copy earlier this hour: this visit is not a new instance.
    for index, entry in ipairs(Store().entries) do
        if entry ~= record and entry.map == visit.map and entry.copy == copy then
            for jdx, posX in ipairs(Store().entries) do
                if posX == record then
                    table.remove(Store().entries, jdx)
                    break
                end
            end
            visit.entry = nil
            return
        end
    end
end
copyEvents:SetScript("OnEvent", function(_, evt, unitToken)
    if evt == "UPDATE_MOUSEOVER_UNIT" then
        ReadCopy("mouseover")
    elseif evt == "PLAYER_TARGET_CHANGED" then
        ReadCopy("target")
    elseif evt == "NAME_PLATE_UNIT_ADDED" then
        -- A secret token (the game hides the unit): Unit* refuse it.
        if not Secret(unitToken) then ReadCopy(unitToken) end
    end
end)

-- Your past runs of an instance: "best 31m, average 38m over 4 runs", or nil.
-- Only real runs count: a boss killed and at least five minutes inside.
local PastRuns
local function StartVisit(reload)
    local name, _, _, _, _, _, _, mapID = GetInstanceInfo()
    if visit and visit.map == mapID then return end -- still the same visit
    if not reload and Get("pastRuns") then
        local past = PastRuns(name)
        if past then Say(past) end
    end
    visit = { map = mapID, name = name, start = time(), deaths = 0, xp = 0, items = 0, bosses = 0, money = GetMoney(), loot = {} }
    lastXP, lastMax = UnitXP("player"), UnitXPMax("player")
    if not reload then
        local record = { t = time(), map = mapID }
        table.insert(Store().entries, record)
        visit.entry = record
        local num = module.InstanceCount()
        local cap = Get("cap")
        if num >= cap then
            Say(
                ("|cffff6040%d of %d instances this hour.|r You may be locked out of new ones."):format(
                    num,
                    cap
                )
            )
        elseif num >= cap - 2 then
            Say(("%d of %d instances this hour."):format(num, cap))
        end
    end
    for _, event in ipairs({ "UPDATE_MOUSEOVER_UNIT", "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED" }) do
        copyEvents:RegisterEvent(event)
    end
end

local function Plural(n, word) return ("%d %s%s"):format(n, word, n == 1 and "" or "s") end

function PastRuns(name)
    local best, total, count = nil, 0, 0
    for _, run in ipairs(Store().runs[UnitGUID("player")] or {}) do
        if run.name == name and (run.bosses or 0) > 0 and (run.seconds or 0) >= 300 then
            count = count + 1
            total = total + run.seconds
            if not best or run.seconds < best then best = run.seconds end
        end
    end
    if count == 0 then return nil end
    local function M(s) return ("%dm"):format(math.floor(s / 60 + 0.5)) end
    if count == 1 then return ("Your last run of %s took %s."):format(name, M(best)) end
    return ("Your best run of %s took %s, and %s on average over %d runs."):format(name, M(best), M(total / count), count)
end
-- Item link colours worth naming in a run's summary: rare, epic, legendary.
local NOTABLE = { ["0070dd"] = true, ["a335ee"] = true, ["ff8000"] = true }
local MAX_LOOT = 6

local function Thousands(n) return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n) end

-- "Deadmines: 24:10, 6 bosses, 1 death, 8,240 XP (61% of a level, 20,457 an
-- hour), 3g 12s, 14 items. Loot: [Cruel Barb], [Smite's Mighty Hammer]" (the
-- parts with nothing to say are left out).
function module.RunSummaryText(name, seconds, run)
    local parts = { SecondsToClock and SecondsToClock(seconds) or (math.floor(seconds / 60) .. "m") }
    if (run.bosses or 0) > 0 then parts[#parts + 1] = run.bosses == 1 and "1 boss" or (run.bosses .. " bosses") end
    parts[#parts + 1] = Plural(run.deaths or 0, "death")
    local xp = run.xp or 0
    if xp > 0 then
        local extra = {}
        local levelSize = UnitXPMax("player")
        if levelSize and levelSize > 0 then extra[#extra + 1] = ("%d%% of a level"):format(math.floor(xp * 100 / levelSize + 0.5)) end
        if seconds >= 60 then extra[#extra + 1] = Thousands(math.floor(xp * 3600 / seconds)) .. " an hour" end
        parts[#parts + 1] = Thousands(xp) .. " XP" .. (#extra > 0 and (" (" .. table.concat(extra, ", ") .. ")") or "")
    end
    local gained = run.money and math.max(0, GetMoney() - run.money) or run.gained or 0
    if gained > 0 then
        local Coins = GetCoinTextureString or GetMoneyString
        parts[#parts + 1] = Coins and Coins(gained) or (math.floor(gained / 10000) .. "g")
    end
    local items = Plural(run.items or 0, "item")
    if (run.vendor or 0) > 0 then
        local Coins = GetCoinTextureString or GetMoneyString
        items = items .. " (" .. CUI.L("about") .. " " .. (Coins and Coins(run.vendor) or (math.floor(run.vendor / 10000) .. "g")) .. " " .. CUI.L("to a vendor") .. ")"
    end
    parts[#parts + 1] = items
    local text = (name or "?") .. ": " .. table.concat(parts, ", ")
    if run.loot and #run.loot > 0 then text = text .. ". " .. CUI.L("Loot:") .. " " .. table.concat(run.loot, ", ") end
    return text
end

local function EndVisit()
    if not visit then return end
    local val = visit
    visit = nil
    copyEvents:UnregisterAllEvents()
    local seconds = time() - val.start
    local unitGuid = UnitGUID("player")
    local runs = Store().runs
    runs[unitGuid] = runs[unitGuid] or {}
    table.insert(runs[unitGuid], 1, {
        name = val.name,
        start = val.start,
        seconds = seconds,
        deaths = val.deaths,
        xp = val.xp,
        items = val.items,
        bosses = val.bosses,
        money = math.max(0, GetMoney() - (val.money or GetMoney())),
        loot = val.loot,
        vendor = val.vendor,
    })
    while #runs[unitGuid] > KEEP_RUNS do
        table.remove(runs[unitGuid])
    end
    if Get("summary") then
        local num, frees = module.InstanceCount()
        Say(("%s. %d of %d this hour%s."):format(
            module.RunSummaryText(val.name, seconds, val),
            num,
            Get("cap"),
            frees and (", next frees in " .. math.ceil(frees / 60) .. " min") or ""
        ))
    end
end

--- This character's recent runs, newest first.
function module.InstanceRuns() return Store().runs[UnitGUID("player")] or {} end
function module.InstancePastRuns(name) return PastRuns(name) end

-------------------------------------------------------------------------------
--  HUD
-------------------------------------------------------------------------------
local hud, hudText

local function Build()
    if hud then return hud end
    hud = CreateFrame("Frame", "CludesUIInstanceTracker", UIParent)
    hud:SetSize(170, 30)
    hudText = hud:CreateFontString(nil, "OVERLAY")
    CUI.Kit.Font(hudText, 12, "essentials")
    hudText:SetPoint("TOPLEFT")
    hudText:SetJustifyH("LEFT")
    return hud
end

local function PaintHud()
    if not hud then return end
    local show = Enabled() and Get("hud")
    local num, frees = module.InstanceCount()
    if show and not visit and num == 0 and not CUI._unlockActive then show = false end
    hud:SetShown(show and true or false)
    if not show then return end
    local cap = Get("cap")
    local colour = num >= cap and "|cffff6040"
        or (num >= cap - 2 and "|cffffb040" or CUI.Kit.AccentHex())
    local line = ("%sInstances %d/%d|r"):format(colour, num, cap)
    if frees and num > 0 then line = line .. ("  |cff9aa6b2next in %dm|r"):format(math.ceil(frees / 60)) end
    if visit then
        local s = time() - visit.start
        line = line .. ("\n%s  |cff9aa6b2%d:%02d|r"):format(visit.name or "", math.floor(s / 60), s % 60)
    end
    hudText:SetText(line)
end

-- Coming back to life outside ends a run left open while a ghost.
local function CheckAlive()
    if visit and not InGroupInstance() and not UnitIsDeadOrGhost("player") then EndVisit() end
end

-------------------------------------------------------------------------------
--  Events
-------------------------------------------------------------------------------
-- The start of the game's "You receive loot: %s" lines, read on first use.
local lootSelf, lootSelfMulti
local function LootPrefixes()
    if lootSelf == nil then
        lootSelf = type(LOOT_ITEM_SELF) == "string" and LOOT_ITEM_SELF:match("^(.-)%%s") or false
        lootSelfMulti = type(LOOT_ITEM_SELF_MULTIPLE) == "string" and LOOT_ITEM_SELF_MULTIPLE:match("^(.-)%%s") or false
    end
    return lootSelf, lootSelfMulti
end

local eventFrame = CreateFrame("Frame")
eventFrame:SetScript("OnEvent", function(_, evt, a1, a2, _, _, a5)
    if evt == "PLAYER_ENTERING_WORLD" then
        local reload = a1 or a2 -- isInitialLogin, isReloadingUi
        -- A ghost running back from the graveyard is still on the run.
        if InGroupInstance() then
            StartVisit(reload)
        elseif not UnitIsDeadOrGhost("player") then
            EndVisit()
        end
    elseif evt == "PLAYER_ALIVE" or evt == "PLAYER_UNGHOST" then
        CheckAlive()
    elseif not visit then
        return
    elseif evt == "PLAYER_DEAD" then
        visit.deaths = visit.deaths + 1
    elseif evt == "ENCOUNTER_END" then
        if a5 == 1 and not Secret(a5) then visit.bosses = (visit.bosses or 0) + 1 end
    elseif evt == "PLAYER_XP_UPDATE" then
        local xp, max = UnitXP("player"), UnitXPMax("player")
        if lastXP then
            local skinData = xp - lastXP
            if skinData < 0 then skinData = (lastMax - lastXP) + xp end -- a level-up in between
            if skinData > 0 then visit.xp = visit.xp + skinData end
        end
        lastXP, lastMax = xp, max
    elseif evt == "CHAT_MSG_LOOT" and type(a1) == "string" and not Secret(a1) then
        local single, multi = LootPrefixes()
        local mine = (single and a1:sub(1, #single) == single) or (multi and a1:sub(1, #multi) == multi)
        if mine then
            visit.items = visit.items + 1
            -- Rare and better (blue, purple, orange by the link's own colour,
            -- read before the item is cached): kept for the summary.
            local colour = a1:match("|c%x%x(%x%x%x%x%x%x)|Hitem:")
            local link = a1:match("|c%x+|Hitem:.-|h.-|h|r")
            if colour and link and NOTABLE[colour:lower()] and #visit.loot < MAX_LOOT then
                visit.loot[#visit.loot + 1] = link
            end
            -- What it sells for at a vendor, times the stack ("[Linen Cloth]x3").
            -- An item the game has not cached yet counts nothing.
            if link then
                local price = select(11, C_Item.GetItemInfo(link))
                local count = tonumber(a1:match("|h|r%s*x(%d+)")) or 1
                if type(price) == "number" and price > 0 then visit.vendor = (visit.vendor or 0) + price * count end
            end
        end
    end
    PaintHud()
end)

local ticker
local function Apply()
    if Enabled() then
        Build()
        for _, event in ipairs({
            "PLAYER_ENTERING_WORLD",
            "PLAYER_DEAD",
            "PLAYER_ALIVE",
            "PLAYER_UNGHOST",
            "PLAYER_XP_UPDATE",
            "CHAT_MSG_LOOT",
            "ENCOUNTER_END",
        }) do
            eventFrame:RegisterEvent(event)
        end
        if not ticker then ticker = C_Timer.NewTicker(1, PaintHud) end
        if not CUI._unlockActive then F.Place(hud) end
        if InGroupInstance() and not visit then StartVisit(true) end
    else
        eventFrame:UnregisterAllEvents()
        copyEvents:UnregisterAllEvents()
        if ticker then
            ticker:Cancel()
            ticker = nil
        end
        visit = nil
    end
    PaintHud()
end

CUI._InstanceTracker = {
    Get = Get,
    Read = F.Read,
    Cfg = F.Cfg,
    Apply = Apply,
    Count = module.InstanceCount,
    Runs = module.InstanceRuns,
    PastRuns = module.InstancePastRuns,
}

F.Start(Apply, {
    key = "CUI_InstanceTracker",
    label = "Instance Tracker",
    order = 741,
    frame = function(build)
        if build then
            Build()
            PaintHud()
        end
        return hud
    end,
    size = function() return 170, 30 end,
    noAnchorTarget = true,
    noSizeMatchTarget = true,
})
