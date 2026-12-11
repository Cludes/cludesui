if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_BGHistory.lua  (WoW Forever only)
--  Battleground History: when a battleground ends, chat sums up your game
--  (won or lost, how long, killing blows, honorable kills, deaths, honor)
--  and your record in that battleground; /cbg lists your record in each.
--  Read from the scoreboard, never the combat log. Kept per character in
--  CludesUIDB.bgHistory[guid] (the last 50 games and a total per map).
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("bgHistory", { enabled = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local KEEP = 50

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local function Store()
    CludesUIDB.bgHistory = CludesUIDB.bgHistory or {}
    local guid = UnitGUID("player") or "?"
    local mine = CludesUIDB.bgHistory[guid]
    if not mine then
        mine = { games = {}, maps = {} }
        CludesUIDB.bgHistory[guid] = mine
    end
    return mine
end

local startedAt, recorded, mapName = nil, false, nil

-- Your own scoreboard row: killing blows, honorable kills, deaths, honor.
local function MyScore()
    local me = UnitName("player")
    for i = 1, GetNumBattlefieldScores() or 0 do
        if C_PvP and C_PvP.GetScoreInfo then
            local info = C_PvP.GetScoreInfo(i)
            if info and Plain(info.name) and (Plain(info.name):gsub("%-.*$", "")) == me then
                return info.killingBlows or 0, info.honorableKills or 0, info.deaths or 0, info.honorGained or 0
            end
        else
            local name, kb, hk, deaths, honor = GetBattlefieldScore(i)
            if Plain(name) and (Plain(name):gsub("%-.*$", "")) == me then return kb or 0, hk or 0, deaths or 0, honor or 0 end
        end
    end
    return 0, 0, 0, 0
end

local function Record(map)
    local mine = Store()
    return mine.maps[map] or { won = 0, lost = 0 }
end

local function Minutes(seconds)
    return CUI.Lf("%dm", math.max(1, math.floor((seconds or 0) / 60 + 0.5)))
end

local function Finish()
    if recorded or not Enabled() then return end
    local winner = Plain(GetBattlefieldWinner())
    if winner == nil then return end
    recorded = true
    local faction = UnitFactionGroup("player")
    -- 0 Horde, 1 Alliance; anything else is a draw (a game that ran out of
    -- time level), which neither record counts.
    local draw = winner ~= 0 and winner ~= 1
    local won = (winner == 0 and faction == "Horde") or (winner == 1 and faction == "Alliance")
    local kb, hk, deaths, honor = MyScore()
    local map = mapName or GetInstanceInfo() or "?"
    local secs = startedAt and (GetTime() - startedAt) or 0
    local mine = Store()
    local rec = mine.maps[map] or { won = 0, lost = 0 }
    if draw then
        -- counted in neither column
    elseif won then
        rec.won = rec.won + 1
    else
        rec.lost = rec.lost + 1
    end
    mine.maps[map] = rec
    table.insert(mine.games, 1, { map = map, won = won, draw = draw or nil, kb = kb, hk = hk, deaths = deaths, honor = honor, secs = secs, at = time() })
    while #mine.games > KEEP do table.remove(mine.games) end
    local result = draw and ("|cffffd060" .. CUI.L("Draw") .. "|r")
        or won and ("|cff5ec46b" .. CUI.L("Won") .. "|r")
        or ("|cffff6161" .. CUI.L("Lost") .. "|r")
    CUI.Print("|cff4cc9f0" .. map .. ":|r " .. result .. " " .. CUI.Lf("in %s", Minutes(secs)) .. ". "
        .. CUI.Lf("%1$d killing blows, %2$d honorable kills, %3$d deaths, %4$d honor.", kb, hk, deaths, honor)
        .. " " .. CUI.Lf("Your record here: %1$d-%2$d.", rec.won, rec.lost))
end

local function Show()
    local mine = Store()
    local names = {}
    for map in pairs(mine.maps) do names[#names + 1] = map end
    if #names == 0 then
        CUI.Print("|cff4cc9f0" .. CUI.L("Battleground History:") .. "|r " .. CUI.L("No battlegrounds finished yet."))
        return
    end
    table.sort(names)
    CUI.Print("|cff4cc9f0" .. CUI.L("Battleground History:") .. "|r")
    local function Line(label, won, lost)
        local total = won + lost
        CUI.Print("  " .. CUI.Lf("%1$s: %2$d-%3$d (%4$d%% won)", label, won, lost, total > 0 and math.floor(won / total * 100 + 0.5) or 0))
    end
    local allWon, allLost = 0, 0
    for _, map in ipairs(names) do
        local rec = mine.maps[map]
        Line(map, rec.won, rec.lost)
        allWon, allLost = allWon + rec.won, allLost + rec.lost
    end
    -- With more than one battleground, the whole record too.
    if #names > 1 then Line(CUI.L("All battlegrounds"), allWon, allLost) end
    local last = mine.games[1]
    if last then
        CUI.Print("  " .. CUI.Lf("Last game: %1$s, %2$s, %3$d killing blows, %4$d honor.", last.map, last.draw and CUI.L("draw") or last.won and CUI.L("won") or CUI.L("lost"), last.kb, last.honor))
    end
end

SLASH_CUIBGHISTORY1 = "/cbg"
SlashCmdList.CUIBGHISTORY = Show

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then
        local _, kind = IsInInstance()
        if kind == "pvp" then
            startedAt, recorded, mapName = GetTime(), false, GetInstanceInfo()
        else
            startedAt, mapName = nil, nil
        end
    elseif startedAt then
        Finish()
    end
end)

local function Apply()
    events:UnregisterAllEvents()
    if not Enabled() then return end
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("UPDATE_BATTLEFIELD_SCORE")
    events:RegisterEvent("UPDATE_BATTLEFIELD_STATUS")
end

CUI._BGHistory = { Get = Get, Cfg = Cfg, Apply = Apply, Finish = Finish, Show = Show, Record = Record }

F.Start(Apply)
