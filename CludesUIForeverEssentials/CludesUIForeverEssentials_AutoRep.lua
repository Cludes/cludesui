if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_AutoRep.lua  (WoW Forever only)
--  Auto Watch Reputation: gaining reputation with a faction makes it the one
--  your reputation bar follows, so the bar always shows what you are working
--  on (a dungeon's faction, a zone's quest givers). Losses are ignored, so
--  killing the other side never steals the bar.
-------------------------------------------------------------------------------
local THIS_ADDON, module = ...

local F = module.Feature("autoRep", { enabled = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

-- "Reputation with %s increased by %d." as a pattern capturing the faction.
local patterns
local function Patterns()
    if patterns then return patterns end
    patterns = {}
    for _, name in ipairs({ "FACTION_STANDING_INCREASED", "FACTION_STANDING_INCREASED_GENERIC" }) do
        local text = _G[name]
        if type(text) == "string" and text:find("%s", 1, true) then
            local pattern = text:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
                :gsub("%%s", "(.+)"):gsub("%%d", "%%d+")
            patterns[#patterns + 1] = "^" .. pattern .. "$"
        end
    end
    return patterns
end

local function FactionOf(message)
    for _, pattern in ipairs(Patterns()) do
        local name = message:match(pattern)
        if name then return name end
    end
end

-- The faction's row in the reputation list: index, id, and whether it is
-- already watched.
local function Find(name)
    if C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex then
        for i = 1, C_Reputation.GetNumFactions() do
            local data = C_Reputation.GetFactionDataByIndex(i)
            if data and data.name == name and not data.isHeader then return i, data.factionID, data.isWatched end
        end
    elseif GetNumFactions and GetFactionInfo then
        for i = 1, GetNumFactions() do
            local factionName, _, _, _, _, _, _, _, isHeader, _, _, isWatched, _, factionID = GetFactionInfo(i)
            if factionName == name and not isHeader then return i, factionID, isWatched end
        end
    end
end

local function Watch(name)
    local index, id, watched = Find(name)
    if not index or watched then return false end
    if C_Reputation and C_Reputation.SetWatchedFactionByIndex then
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
    CUI.Print("|cff4cc9f0" .. CUI.L("Auto Watch Reputation:") .. "|r " .. CUI.L("the game does not let addons change the watched faction, so it is switched off."))
end)

function Apply()
    events:UnregisterAllEvents()
    blockWatch:UnregisterAllEvents()
    if not Enabled() then return end
    events:RegisterEvent("CHAT_MSG_COMBAT_FACTION_CHANGE")
    blockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
    blockWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
end

CUI._AutoRep = { Get = Get, Cfg = Cfg, Apply = Apply, FactionOf = FactionOf }

F.Start(Apply)
