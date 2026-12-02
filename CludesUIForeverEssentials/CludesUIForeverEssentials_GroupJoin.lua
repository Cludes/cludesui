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
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("groupJoin", { enabled = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local DELAY = 1 -- seconds: a new member's level and class load just after the roster changes

local seen, ready = {}, false -- GUIDs in the party; false until the first roster is read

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
    for guid in pairs(now) do seen[guid] = true end
    ready = true -- the roster is known from now on (a reload or login reads it first)
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then ready = false end
    Update()
end)

local function Apply()
    events:UnregisterAllEvents()
    wipe(seen)
    ready = false
    if not Enabled() then return end
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    Update()
end

CUI._GroupJoin = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
