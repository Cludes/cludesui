if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_AutoRep.lua  (WoW Forever only)
--  Auto Watch Reputation (off by default: it puts the reputation bar up):
--  gaining reputation with a faction makes it the one
--  your reputation bar follows, so the bar always shows what you are working
--  on (a dungeon's faction, a zone's quest givers). Losses are ignored, so
--  killing the other side never steals the bar.
--  Reputation to Next Standing (its own switch, toNext): the game's
--  "Reputation with X increased by N." line gains how much is left to the
--  next standing and about how many more gains like that it takes.
-------------------------------------------------------------------------------
local THIS_ADDON, module = ...

local F = module.Feature("autoRep", { enabled = false, toNext = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local AddFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
local RemoveFilter = (ChatFrameUtil and ChatFrameUtil.RemoveMessageEventFilter) or ChatFrame_RemoveMessageEventFilter
local EVENT = "CHAT_MSG_COMBAT_FACTION_CHANGE"
local EXALTED = 8

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

-- "Reputation with %s increased by %d." as a pattern capturing the faction
-- and the amount.
local patterns
local function Patterns()
    if patterns then return patterns end
    patterns = {}
    for _, name in ipairs({ "FACTION_STANDING_INCREASED", "FACTION_STANDING_INCREASED_GENERIC" }) do
        local text = _G[name]
        if type(text) == "string" and text:find("%s", 1, true) then
            local pattern = text:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
                :gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
            patterns[#patterns + 1] = "^" .. pattern .. "$"
        end
    end
    return patterns
end

local function FactionOf(message)
    for _, pattern in ipairs(Patterns()) do
        local name, amount = message:match(pattern)
        if name then return name, tonumber(amount) end
    end
end

-- The faction's row in the reputation list: index, id, whether it is
-- already watched, and its standing (reaction 1-8, value, next threshold).
local function FindListed(name)
    for i = 1, C_Reputation.GetNumFactions() do
        local data = C_Reputation.GetFactionDataByIndex(i)
        if data and data.name == name and not data.isHeader then
            return i, data.factionID, data.isWatched, data.reaction, data.currentStanding, data.nextReactionThreshold
        end
    end
end

-- The game lists only the factions under open headers. A faction under a
-- closed one is found by opening the closed headers, reading, and closing
-- them again (last first, so the indexes still match): the reputation panel
-- looks as it did. The index returned is only good while they are open, so
-- the faction is watched by its ID.
local function FindUnderClosedHeaders(name)
    local expand, collapse = C_Reputation.ExpandFactionHeader, C_Reputation.CollapseFactionHeader
    if not (expand and collapse) then return nil end
    local opened = {}
    local i = 1
    while i <= C_Reputation.GetNumFactions() do
        local data = C_Reputation.GetFactionDataByIndex(i)
        if data and data.isHeader and data.isCollapsed then
            expand(i)
            opened[#opened + 1] = data.factionID
        end
        i = i + 1
    end
    if #opened == 0 then return nil end
    local _, id, watched, reaction, value, nextAt = FindListed(name)
    local wasOpened = {}
    for _, header in ipairs(opened) do wasOpened[header] = true end
    for index = C_Reputation.GetNumFactions(), 1, -1 do
        local data = C_Reputation.GetFactionDataByIndex(index)
        if data and data.isHeader and wasOpened[data.factionID] then collapse(index) end
    end
    if id then return 0, id, watched, reaction, value, nextAt end
end

local function Find(name)
    if C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex then
        local index, id, watched, reaction, value, nextAt = FindListed(name)
        if index then return index, id, watched, reaction, value, nextAt end
        return FindUnderClosedHeaders(name)
    elseif GetNumFactions and GetFactionInfo then
        for i = 1, GetNumFactions() do
            local factionName, _, standing, _, barMax, barValue, _, _, isHeader, _, _, isWatched, _, factionID = GetFactionInfo(i)
            if factionName == name and not isHeader then return i, factionID, isWatched, standing, barValue, barMax end
        end
    end
end

local function Watch(name)
    local index, id, watched = Find(name)
    if not index or watched then return false end
    if index == 0 and C_Reputation and C_Reputation.SetWatchedFactionByID and id then
        C_Reputation.SetWatchedFactionByID(id) -- found under a closed header
    elseif index == 0 then
        return false
    elseif C_Reputation and C_Reputation.SetWatchedFactionByIndex then
        C_Reputation.SetWatchedFactionByIndex(index)
    elseif C_Reputation and C_Reputation.SetWatchedFactionByID and id then
        C_Reputation.SetWatchedFactionByID(id)
    elseif SetWatchedFactionIndex then
        SetWatchedFactionIndex(index)
    else
        return false
    end
    return true
end

-- " (1,250 to Honored, about 17 more)" for a gain, or nil.
local function ToNext(name, amount)
    local index, _, _, reaction, value, nextAt = Find(name)
    reaction, value, nextAt = Plain(reaction), Plain(value), Plain(nextAt)
    if not (index and reaction and value and nextAt) or reaction >= EXALTED then return nil end
    local left = nextAt - value
    local label = _G["FACTION_STANDING_LABEL" .. (reaction + 1)]
    if left <= 0 or type(label) ~= "string" then return nil end
    local shown = BreakUpLargeNumbers and BreakUpLargeNumbers(left) or tostring(left)
    local text = CUI.Lf("%1$s to %2$s", shown, label)
    if amount and amount > 0 then text = text .. ", " .. CUI.Lf("about %d more like this", math.ceil(left / amount)) end
    return " (" .. text .. ")"
end

local function Filter(_, _, message, ...)
    message = Plain(message)
    if type(message) ~= "string" or not Get("toNext") then return false end
    local name, amount = FactionOf(message)
    local extra = name and ToNext(name, amount)
    if not extra then return false end
    return false, message .. "|cffaaaaaa" .. extra .. "|r", ...
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, _, message)
    message = Plain(message)
    if type(message) ~= "string" then return end
    local name = FactionOf(message)
    if name then Watch(name) end
end)

local Apply

-- If the game will not let addons change the watched faction, the feature
-- turns itself off and says so once.
local blockWatch = CreateFrame("Frame")
blockWatch:SetScript("OnEvent", function(_, _, addon, func)
    if addon ~= THIS_ADDON or type(func) ~= "string" or not func:find("Watched", 1, true) then return end
    Cfg().enabled = false
    Apply()
    CUI.Print("|cff4cc9f0" .. CUI.L("Auto Watch Reputation:") .. "|r " .. CUI.L("The game does not let addons change the watched faction, so it has been turned off."))
end)

local filtering = false
function Apply()
    events:UnregisterAllEvents()
    blockWatch:UnregisterAllEvents()
    local wantFilter = Get("toNext") and true or false
    if AddFilter and RemoveFilter and wantFilter ~= filtering then
        if wantFilter then AddFilter(EVENT, Filter) else RemoveFilter(EVENT, Filter) end
        filtering = wantFilter
    end
    if not Enabled() then return end
    events:RegisterEvent(EVENT)
    blockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
    blockWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
end

CUI._AutoRep = { Get = Get, Cfg = Cfg, Apply = Apply, FactionOf = FactionOf, Filter = Filter }

F.Start(Apply)
