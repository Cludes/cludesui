if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_GroupJoin.lua  (WoW Forever only)
--  Group Join Note (off by default): when someone joins your party, a chat
--  line gives what the game's own line leaves out, their level and class:
--  "Group: Bob, a level 23 Warrior, joined." Parties only (a raid filling up
--  would flood chat). The people already there when you log in or join a
--  group are not named.
--  Group Level-Up Note (levels, off by default): when a party member gains a
--  level, a chat line says so: "Group: Bob reached level 24."
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("groupJoin", { enabled = false, levels = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local DELAY = 1 -- seconds: a new member's level and class load just after the roster changes

local seen, ready = {}, false -- GUIDs in the party; false until the first roster is read
local levels = {} -- GUID -> the level last seen, for Group Level-Up Note

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local function Say(text)
    CUI.Print("|cff4cc9f0" .. CUI.L("Group:") .. "|r " .. CUI.SentenceCase(text))
end

-- The party's members now: { [guid] = unit }.
local function Members()
    local list = {}
    if IsInRaid() then return list end
    for i = 1, 4 do
        local unit = "party" .. i
        local guid = Plain(UnitGUID(unit))
        if guid then list[guid] = unit end
    end
    return list
end

local function Announce(guid)
    -- Units shift when someone leaves, so find the member by GUID again.
    local unit = Members()[guid]
    if not unit then return end
    local name = Plain(UnitName(unit))
    if type(name) ~= "string" then return end
    local level = Plain(UnitLevel(unit))
    local className, class = UnitClass(unit)
    className, class = Plain(className), Plain(class)
    local color = class and C_ClassColor and C_ClassColor.GetClassColor(class)
    local shown = color and color:WrapTextInColorCode(name) or name
    if type(level) == "number" and level > 0 and className then
        Say(CUI.Lf("%1$s, a level %2$d %3$s, joined.", shown, level, className))
    else
        Say(CUI.Lf("%s joined.", shown))
    end
end

local function Update()
    local now = Members()
    -- From no party to one: you joined theirs (only learn who is there),
    -- unless you lead it (they joined yours).
    local joinedTheirs = next(seen) == nil and not UnitIsGroupLeader("player")
    if ready and not IsInRaid() and not joinedTheirs then
        for guid in pairs(now) do
            if not seen[guid] then
                C_Timer.After(DELAY, function()
                    if Enabled() then Announce(guid) end
                end)
            end
        end
    end
    wipe(seen)
    for guid, unit in pairs(now) do
        seen[guid] = true
        local level = Plain(UnitLevel(unit))
        if type(level) == "number" and level > 0 and not levels[guid] then levels[guid] = level end
    end
    for guid in pairs(levels) do
        if not now[guid] then levels[guid] = nil end
    end
    ready = true -- the roster is known from now on (a reload or login reads it first)
end

-- A party member's level went up: say so once per new level.
local function LevelUp(unit)
    unit = Plain(unit)
    if type(unit) ~= "string" or not unit:match("^party%d$") then return end
    local guid = Plain(UnitGUID(unit))
    local level = Plain(UnitLevel(unit))
    if not guid or type(level) ~= "number" or level <= 0 then return end
    local was = levels[guid]
    levels[guid] = level
    if not (was and level > was) then return end
    local name = Plain(UnitName(unit))
    if type(name) ~= "string" then return end
    local _, class = UnitClass(unit)
    class = Plain(class)
    local color = class and C_ClassColor and C_ClassColor.GetClassColor(class)
    Say(CUI.Lf("%1$s reached level %2$d.", color and color:WrapTextInColorCode(name) or name, level))
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, unit)
    if event == "UNIT_LEVEL" then
        if Get("levels") then LevelUp(unit) end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then ready = false end
    Update()
end)

local function Apply()
    events:UnregisterAllEvents()
    wipe(seen)
    wipe(levels)
    ready = false
    if not (Enabled() or Get("levels")) then return end
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    if Get("levels") then events:RegisterEvent("UNIT_LEVEL") end
    Update()
end

CUI._GroupJoin = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
