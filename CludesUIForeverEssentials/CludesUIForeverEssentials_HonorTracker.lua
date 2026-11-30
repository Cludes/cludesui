if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_HonorTracker.lua  (WoW Forever only)
--  Honor Tracker: each honorable kill line in chat gets "(kill N today)" for
--  that player, since killing the same player again the same day is worth
--  less; /chonor prints today's honorable kills, the honor they showed and
--  the players killed most. Read from the game's own honor chat line, never
--  the combat log. The day's count is kept per character.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("honorTracker", { enabled = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local AddFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
local RemoveFilter = (ChatFrameUtil and ChatFrameUtil.RemoveMessageEventFilter) or ChatFrame_RemoveMessageEventFilter
local EVENT = "CHAT_MSG_COMBAT_HONOR_GAIN"

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

-- The game's honor kill lines as patterns: the victim is the first %s, the
-- honor the last %d.
local patterns
local function Patterns()
    if patterns then return patterns end
    patterns = {}
    for _, name in ipairs({ "COMBATLOG_HONORGAIN", "COMBATLOG_HONORGAIN_NO_RANK" }) do
        local text = _G[name]
        if type(text) == "string" and text:find("%s", 1, true) then
            local pattern = text:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.-)"):gsub("%%d", "(%%d+)")
            patterns[#patterns + 1] = "^" .. pattern .. "$"
        end
    end
    return patterns
end

local function Parse(message)
    for _, pattern in ipairs(Patterns()) do
        local captures = { message:match(pattern) }
        if captures[1] then
            local honor
            for i = #captures, 2, -1 do
                honor = tonumber(captures[i])
                if honor then break end
            end
            return captures[1], honor or 0
        end
    end
end

local function Today()
    local key = date("%Y-%m-%d")
    CludesUIDB.honorTracker = CludesUIDB.honorTracker or {}
    local store = CludesUIDB.honorTracker
    local me = UnitGUID("player") or "?"
    local day = store[me]
    if not day or day.day ~= key then
        day = { day = key, kills = {}, total = 0, honor = 0 }
        store[me] = day
    end
    return day
end

-- Counts a kill once per chat line: every chat frame runs the filter for the
-- same event in the same frame, while a second identical kill comes later.
local lastLine, lastCount, lastAt
local function Note(message)
    local now = GetTime()
    if message == lastLine and now == lastAt then return lastCount end
    lastAt = now
    local victim, honor = Parse(message)
    if not victim then return nil end
    local day = Today()
    day.kills[victim] = (day.kills[victim] or 0) + 1
    day.total = day.total + 1
    day.honor = day.honor + honor
    lastLine, lastCount = message, day.kills[victim]
    return lastCount
end

local function Filter(_, _, message, ...)
    message = Plain(message)
    if type(message) ~= "string" or not Enabled() then return false end
    local count = Note(message)
    if not count then return false end
    return false, message .. " |cffaaaaaa" .. CUI.Lf("(kill %d today)", count) .. "|r", ...
end

local function Show()
    local day = Today()
    if day.total == 0 then
        CUI.Print("|cff4cc9f0" .. CUI.L("Honor Tracker:") .. "|r " .. CUI.L("No honorable kills today yet."))
        return
    end
    local list = {}
    for name, n in pairs(day.kills) do list[#list + 1] = { name = name, n = n } end
    table.sort(list, function(a, b) return a.n > b.n or (a.n == b.n and a.name < b.name) end)
    local most = {}
    for i = 1, math.min(5, #list) do most[#most + 1] = ("%s x%d"):format(list[i].name, list[i].n) end
    CUI.Print("|cff4cc9f0" .. CUI.L("Honor Tracker:") .. "|r "
        .. CUI.Lf("%1$d honorable kills today for about %2$d honor.", day.total, day.honor)
        .. " " .. CUI.L("Most killed:") .. " " .. table.concat(most, ", "))
end

SLASH_CUIHONOR1 = "/chonor"
SlashCmdList.CUIHONOR = Show

local filtering = false
local function Apply()
    if not (AddFilter and RemoveFilter) then return end
    local want = Enabled()
    if want == filtering then return end
    if want then AddFilter(EVENT, Filter) else RemoveFilter(EVENT, Filter) end
    filtering = want
end

CUI._HonorTracker = { Get = Get, Cfg = Cfg, Apply = Apply, Filter = Filter, Show = Show, Parse = Parse }

F.Start(Apply)
