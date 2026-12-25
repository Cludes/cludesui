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
--
--  Run timer: the run's clock starts at the group's first pull (two seconds
--  of group combat, not in the first five seconds after zoning in), and in a
--  dungeon the Journal knows with one wing it stops when the last of its
--  bosses dies: that is the run's clear time. The HUD shows the timer, the
--  bosses killed (of how many), wipes, the gold made so far and your best
--  clear of that dungeon; a faster clear says so. The run in progress
--  survives a /reload.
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
local PULL_HOLD = 2 -- seconds of group combat that make the first pull
local ZONE_GRACE = 5 -- seconds after zoning in when combat does not start the clock
local LIVE_MAX = 4 * HOUR -- a saved run older than this is not picked up again after a reload

local function Say(text) CUI.Print("|cff4cc9f0Instances:|r " .. CUI.SentenceCase(text)) end
local function Secret(run) return issecretvalue and issecretvalue(run) end

-- Account store: entries = { {t, map, copy}, ... } for the last hour;
-- runs[guid] = { {name, start, seconds, deaths, xp, items, bosses, money}, ... } newest first.
local function Store()
    local cfg = F.Cfg()
    cfg.entries = cfg.entries or {}
    cfg.runs = cfg.runs or {}
    return cfg
end

local function Prune()
    local now, keep = time(), {}
    for _, entry in ipairs(Store().entries) do
        if now - entry.t < HOUR then keep[#keep + 1] = entry end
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

local visit -- { map, name, start, entry, deaths, xp, items, copy, pull, kills, wipes, cleared, party }
local lastXP, lastMax

-- The run's clock: from the first pull to the clear (or now); 0 before the pull.
local function Elapsed(run)
    if not (run and run.pull) then return 0 end
    return math.max(0, (run.cleared or time()) - run.pull)
end

-- How many bosses make a clear of the dungeon you are in: its Journal boss
-- list, when it has one wing (the wings of a multi-wing dungeon share one
-- instance, so which wing is being run cannot be told); else nil.
local function BossTotal()
    local DQ = CUI._DungeonQuests
    local dungeon
    if DQ and DQ.Current then dungeon = DQ.Current() end
    local wings = dungeon and dungeon.wings
    if not (wings and #wings == 1 and wings[1].bosses) then return nil end
    local total = #wings[1].bosses
    return total > 0 and total or nil
end

-- In combat: you, or a group member the game shows near you (a friend
-- fighting outside does not start the clock).
local function Fighting(unit)
    if not UnitExists(unit) then return false end
    local on = UnitAffectingCombat(unit)
    if Secret(on) or not on then return false end
    if UnitIsUnit(unit, "player") then return true end
    local near = UnitIsVisible(unit)
    return near and not Secret(near) and true or false
end

local function GroupInCombat()
    if Fighting("player") then return true end
    local prefix, count = "party", GetNumSubgroupMembers()
    if IsInRaid() then prefix, count = "raid", GetNumGroupMembers() end
    for index = 1, count do
        if Fighting(prefix .. index) then return true end
    end
    return false
end

-- The party members seen on this run (names, in the order they were seen).
local function NoteParty(run)
    run.party = run.party or {}
    if IsInRaid() then return end
    for index = 1, 4 do
        local name = UnitExists("party" .. index) and UnitName("party" .. index)
        if name and not Secret(name) and not tContains(run.party, name) then run.party[#run.party + 1] = name end
    end
end

local function InGroupInstance()
    local inside, kind = IsInInstance()
    return inside and (kind == "party" or kind == "raid")
end

-- The copy (zone UID) a creature GUID names: Creature-0-server-instance-zoneUID-id-spawn.
local function CopyFrom(unit)
    local guid = UnitGUID(unit)
    if not guid or Secret(guid) then return nil end
    local kind, _, _, _, zoneUID = strsplit("-", guid)
    if kind == "Creature" or kind == "Vehicle" or kind == "GameObject" then
        return zoneUID ~= "0" and zoneUID or nil
    end
end

local copyEvents = CreateFrame("Frame")
local function ReadCopy(unit)
    if not visit or visit.copy then return end
    local copy = CopyFrom(unit)
    if not copy then return end
    visit.copy = copy
    copyEvents:UnregisterAllEvents()
    local record = visit.entry
    if record then record.copy = copy end
    -- The same copy earlier this hour: this visit is not a new instance.
    for _, entry in ipairs(Store().entries) do
        if entry ~= record and entry.map == visit.map and entry.copy == copy then
            for jdx, other in ipairs(Store().entries) do
                if other == record then
                    table.remove(Store().entries, jdx)
                    break
                end
            end
            visit.entry = nil
            return
        end
    end
end
copyEvents:SetScript("OnEvent", function(_, evt, unit)
    if evt == "UPDATE_MOUSEOVER_UNIT" then
        ReadCopy("mouseover")
    elseif evt == "PLAYER_TARGET_CHANGED" then
        ReadCopy("target")
    elseif evt == "NAME_PLATE_UNIT_ADDED" then
        -- A secret token (the game hides the unit): Unit* refuse it.
        if not Secret(unit) then ReadCopy(unit) end
    end
end)

-- Your past runs of an instance: "best 31m, average 38m over 4 runs", or nil.
-- Only real runs count: a boss killed and at least five minutes inside.
local PastRuns
local function StartVisit(reload)
    local name, _, _, _, _, _, _, mapID = GetInstanceInfo()
    if visit and visit.map == mapID then return end -- still the same visit
    local guid = UnitGUID("player")
    -- A reload inside: carry on with the run saved before it.
    local live = Store().live
    if reload and type(live) == "table" and live.guid == guid and live.map == mapID and time() - (live.start or 0) < LIVE_MAX then
        visit = live
        visit.entry = nil -- the hour's record is already counted
        lastXP, lastMax = UnitXP("player"), UnitXPMax("player")
        return
    end
    if not reload and Get("pastRuns") then
        local past = PastRuns(name)
        if past then Say(past) end
    end
    visit = {
        map = mapID, name = name, start = time(), deaths = 0, xp = 0, items = 0, bosses = 0, money = GetMoney(), loot = {},
        guid = guid, entered = time(), kills = {}, wipes = 0, party = {},
    }
    Store().live = visit
    lastXP, lastMax = UnitXP("player"), UnitXPMax("player")
    if not reload then
        local record = { t = time(), map = mapID }
        table.insert(Store().entries, record)
        visit.entry = record
        local num = module.InstanceCount()
        local cap = Get("cap")
        if num >= cap then
            Say(
                CUI.Lf("|cffff6040%d of %d instances this hour.|r You may be locked out of new ones.", 
                    num,
                    cap
                )
            )
        elseif num >= cap - 2 then
            Say(CUI.Lf("%d of %d instances this hour.", num, cap))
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
    if count == 1 then return CUI.Lf("Your last run of %s took %s.", name, M(best)) end
    return CUI.Lf("Your best run of %s took %s, and %s on average over %d runs.", name, M(best), M(total / count), count)
end

-- Your best clear of an instance (first pull to last boss), or nil. Only
-- runs the run timer marked cleared count: older runs timed the whole visit.
local function BestClear(name)
    local best
    for _, run in ipairs(Store().runs[UnitGUID("player")] or {}) do
        if run.name == name and run.cleared and (run.seconds or 0) > 0 then
            if not best or run.seconds < best then best = run.seconds end
        end
    end
    return best
end

local function Clock(seconds)
    seconds = math.max(0, math.floor(seconds))
    if seconds >= HOUR then
        return ("%d:%02d:%02d"):format(math.floor(seconds / HOUR), math.floor(seconds % HOUR / 60), seconds % 60)
    end
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end
-- Item link colors worth naming in a run's summary: rare, epic, legendary.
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
    if (run.wipes or 0) > 0 then parts[#parts + 1] = Plural(run.wipes, "wipe") end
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
    local run = visit
    visit = nil
    Store().live = nil
    copyEvents:UnregisterAllEvents()
    -- Pulled: the run's own clock (to the clear, or to leaving); never
    -- pulled: the time inside, as before the run timer.
    local seconds = run.pull and Elapsed(run) or (time() - run.start)
    local guid = UnitGUID("player")
    local runs = Store().runs
    runs[guid] = runs[guid] or {}
    table.insert(runs[guid], 1, {
        name = run.name,
        start = run.start,
        seconds = seconds,
        deaths = run.deaths,
        xp = run.xp,
        items = run.items,
        bosses = run.bosses,
        money = math.max(0, GetMoney() - (run.money or GetMoney())),
        loot = run.loot,
        vendor = run.vendor,
        auction = run.auction,
        wipes = run.wipes,
        cleared = run.cleared and true or nil,
        pulled = run.pull ~= nil,
        kills = run.kills,
        party = run.party,
        inside = time() - run.start,
    })
    while #runs[guid] > KEEP_RUNS do
        table.remove(runs[guid])
    end
    if module.RunLogRefresh then module.RunLogRefresh() end -- Dungeon Runs, when open
    if Get("summary") then
        local num, frees = module.InstanceCount()
        Say(CUI.Lf("%s. %d of %d this hour%s.", 
            module.RunSummaryText(run.name, seconds, run),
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
    hud:SetSize(200, 30)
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
    local color = num >= cap and "|cffff6040"
        or (num >= cap - 2 and "|cffffb040" or CUI.Kit.AccentHex())
    local line = CUI.Lf("%sInstances %d/%d|r", color, num, cap)
    if frees and num > 0 then line = line .. CUI.Lf("  |cff9aa6b2next in %dm|r", math.ceil(frees / 60)) end
    if visit then
        -- The run: its clock (waiting until the first pull, green once
        -- cleared), the bosses killed, wipes, gold made and the best clear.
        local muted = "|cff9aa6b2"
        local clock
        if not visit.pull then
            clock = muted .. CUI.L("waiting for the pull") .. "|r"
        elseif visit.cleared then
            clock = "|cff5ec46b" .. Clock(Elapsed(visit)) .. "|r"
        else
            clock = Clock(Elapsed(visit))
        end
        line = line .. "\n" .. (visit.name or "") .. "  " .. clock
        local kills = #(visit.kills or {})
        local total = BossTotal()
        local parts = {}
        if total then
            parts[#parts + 1] = CUI.Lf("Bosses %d/%d", math.min(kills, total), total)
        elseif kills > 0 then
            parts[#parts + 1] = CUI.Lf("Bosses %d", kills)
        end
        if (visit.wipes or 0) > 0 then parts[#parts + 1] = CUI.Lf("Wipes %d", visit.wipes) end
        local gained = math.max(0, GetMoney() - (visit.money or GetMoney()))
        if gained > 0 then
            local Coins = GetCoinTextureString or GetMoneyString
            parts[#parts + 1] = Coins and Coins(gained) or (math.floor(gained / 10000) .. "g")
        end
        local best = BestClear(visit.name)
        if best then parts[#parts + 1] = muted .. CUI.Lf("best %s", Clock(best)) .. "|r" end
        if #parts > 0 then line = line .. "\n" .. table.concat(parts, "  ") end
    end
    hudText:SetText(line)
    hud:SetHeight(math.max(30, hudText:GetStringHeight() + 4))
end

-- Once a second: is this the first pull, and who is in the party.
local function Tick()
    if visit then
        NoteParty(visit)
        if not visit.pull and time() - (visit.entered or visit.start) >= ZONE_GRACE then
            if GroupInCombat() then
                visit.combatSince = visit.combatSince or time()
                if time() - visit.combatSince >= PULL_HOLD then
                    visit.pull, visit.combatSince = visit.combatSince, nil
                end
            else
                visit.combatSince = nil
            end
        end
    end
    PaintHud()
end

-- A boss died (or the group wiped on it): its split, and the clear once the
-- dungeon's last boss is down.
local function BossEnded(name, success)
    if success ~= 1 then
        visit.wipes = (visit.wipes or 0) + 1
        return
    end
    visit.bosses = (visit.bosses or 0) + 1
    visit.kills = visit.kills or {}
    visit.pull = visit.pull or visit.encounterAt or time() -- a boss before any pull was seen
    visit.kills[#visit.kills + 1] = { name = name, t = Elapsed(visit) }
    local total = BossTotal()
    if total and #visit.kills >= total and not visit.cleared then
        visit.cleared = time()
        local took = Elapsed(visit)
        local best = BestClear(visit.name)
        if best and took < best then
            Say(CUI.Lf("New best clear of %1$s: %2$s (was %3$s).", visit.name or "?", Clock(took), Clock(best)))
        else
            Say(CUI.Lf("%1$s cleared in %2$s.", visit.name or "?", Clock(took)))
        end
    end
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
            -- Taken straight into another instance: the run left behind ends.
            if visit and visit.map ~= select(8, GetInstanceInfo()) then EndVisit() end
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
    elseif evt == "ENCOUNTER_START" then
        visit.encounterAt = visit.encounterAt or time()
    elseif evt == "ENCOUNTER_END" then
        if not Secret(a5) and not Secret(a2) then BossEnded(type(a2) == "string" and a2 or "?", a5) end
    elseif evt == "PLAYER_XP_UPDATE" then
        local xp, max = UnitXP("player"), UnitXPMax("player")
        if lastXP then
            local gained = xp - lastXP
            if gained < 0 then gained = (lastMax - lastXP) + xp end -- a level-up in between
            if gained > 0 then visit.xp = visit.xp + gained end
        end
        lastXP, lastMax = xp, max
    elseif evt == "CHAT_MSG_LOOT" and type(a1) == "string" and not Secret(a1) then
        local single, multi = LootPrefixes()
        local mine = (single and a1:sub(1, #single) == single) or (multi and a1:sub(1, #multi) == multi)
        if mine then
            visit.items = visit.items + 1
            -- Rare and better (blue, purple, orange by the link's own color,
            -- read before the item is cached): kept for the summary.
            local link = a1:match("|c[^|]*|Hitem:.-|h.-|h|r")
            local hex = link and link:match("^|c%x%x(%x%x%x%x%x%x)|H")
            local named = link and tonumber(link:match("^|cnIQ(%d+):"))
            local notable = (hex and NOTABLE[hex:lower()]) or (named and named >= 3 and named <= 5)
            if notable and #visit.loot < MAX_LOOT then
                visit.loot[#visit.loot + 1] = link
            end
            -- What it sells for at a vendor, times the stack ("[Linen Cloth]x3").
            -- An item the game has not cached yet counts nothing.
            if link then
                local price = select(11, C_Item.GetItemInfo(link))
                local count = tonumber(a1:match("|h|r%s*x(%d+)")) or 1
                if type(price) == "number" and price > 0 then visit.vendor = (visit.vendor or 0) + price * count end
                -- And what it is worth at the auction house (Auctionator, or The Market's scan).
                local auction = module.AuctionPrice and module.AuctionPrice(link)
                if type(auction) == "number" and auction > 0 then visit.auction = (visit.auction or 0) + auction * count end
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
            "ENCOUNTER_START",
            "ENCOUNTER_END",
        }) do
            eventFrame:RegisterEvent(event)
        end
        if not ticker then ticker = C_Timer.NewTicker(1, Tick) end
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
        F.Cfg().live = nil -- switched off: no run to pick up after a reload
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
    size = function() return 200, 46 end,
    noAnchorTarget = true,
    noSizeMatchTarget = true,
})
