if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_LevelShot.lua  (WoW Forever only)
--  Level-Up Screenshot (off by default): a moment after each new level, once
--  the level-up glow and banner are on screen, the game takes a screenshot
--  (saved in the Screenshots folder, as the Print Screen key does).
--  Boss Kill Screenshot (off by default): the same the first time this
--  character kills each dungeon or raid boss. The bosses already taken are
--  remembered per character (by GUID), outside the settings:
--    CludesUIDB.levelShotKills[guid][encounterID] = true
-------------------------------------------------------------------------------
local THIS_ADDON, module = ...

local F = module.Feature("levelShot", { enabled = false, bossKills = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local DELAY = 1.5 -- seconds after the level-up: the glow and banner are showing
local BOSS_DELAY = 1 -- seconds after the kill: the boss is down, the group still around

local function Say(text)
    CUI.Print("|cff4cc9f0" .. CUI.L("Screenshots:") .. "|r " .. CUI.SentenceCase(CUI.L(text)))
end

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local function Shoot(delay, still)
    C_Timer.After(delay, function()
        if still() and Screenshot then Screenshot() end
    end)
end

-- This character's bosses already taken.
local function Taken()
    local guid = Plain(UnitGUID("player"))
    if not guid then return nil end
    local all = CludesUIDB.levelShotKills
    if type(all) ~= "table" then
        all = {}
        CludesUIDB.levelShotKills = all
    end
    all[guid] = all[guid] or {}
    return all[guid]
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, encounterID, _, _, _, success)
    if event == "PLAYER_LEVEL_UP" then
        if Enabled() then Shoot(DELAY, Enabled) end
        return
    end
    -- ENCOUNTER_END: a kill (success 1) of a boss this character has no picture of yet.
    encounterID, success = Plain(encounterID), Plain(success)
    if not (Get("bossKills") and encounterID and success == 1) then return end
    local taken = Taken()
    if not taken or taken[encounterID] then return end
    taken[encounterID] = true
    Shoot(BOSS_DELAY, function() return Get("bossKills") end)
end)

local Apply

-- If the game will not let addons take screenshots, both switch off and say so once.
local blockWatch = CreateFrame("Frame")
blockWatch:SetScript("OnEvent", function(_, _, addon, func)
    if addon ~= THIS_ADDON or type(func) ~= "string" or not func:find("Screenshot", 1, true) then return end
    Cfg().enabled = false
    Cfg().bossKills = false
    Apply()
    Say(CUI.L("The game does not let addons take screenshots, so Level-Up Screenshot and Boss Kill Screenshot have been turned off."))
end)

function Apply()
    events:UnregisterAllEvents()
    blockWatch:UnregisterAllEvents()
    if Enabled() then events:RegisterEvent("PLAYER_LEVEL_UP") end
    if Get("bossKills") then events:RegisterEvent("ENCOUNTER_END") end
    if Enabled() or Get("bossKills") then
        blockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
        blockWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
    end
end

CUI._LevelShot = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
