if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_BossAlerts.lua  (WoW Forever only)
--  Boss Alerts: inside a raid it knows, a boss's own emotes and yells turn
--  into a big warning in the middle of the screen with a sound, saying what
--  to do. Read from the boss's chat lines, never the combat log. Lines are
--  matched by key phrases, so a reworded line on Forever still matches.
--    Onyxia's Lair   Deep Breath (get off her line), she takes off (kill
--                    whelps, stay off her line), she lands (fear is coming)
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("bossAlerts", { enabled = true, sound = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local AGAIN = 5 -- seconds before the same alert can show again

-- Per raid: { phrases to find (lower case, any one), the warning }.
local RAIDS = {
    ["Onyxia's Lair"] = {
        { { "deep breath" }, "Deep Breath! Get off her line, to her sides." },
        { { "from above", "incinerate you all" }, "She takes off: kill the whelps and stay off her line." },
        { { "another lesson" }, "She lands: fear is coming, so fear ward the tank." },
    },
}

local shownAt = {}

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

-- The warning for a boss line in this raid, or nil.
local function AlertFor(raid, message)
    local list = RAIDS[raid]
    if not list or type(message) ~= "string" then return nil end
    local lower = message:lower()
    for _, entry in ipairs(list) do
        for _, phrase in ipairs(entry[1]) do
            if lower:find(phrase, 1, true) then return CUI.L(entry[2]) end
        end
    end
end

local function Show(text)
    local now = GetTime()
    if shownAt[text] and now - shownAt[text] < AGAIN then return end
    shownAt[text] = now
    if RaidNotice_AddMessage and RaidWarningFrame then
        RaidNotice_AddMessage(RaidWarningFrame, text, { r = 1, g = 0.45, b = 0.2 })
    else
        CUI.Print("|cffff7333" .. text .. "|r")
    end
    if Get("sound") and PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then PlaySound(SOUNDKIT.RAID_WARNING, "Master") end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, _, message)
    message = Plain(message)
    if not message then return end
    local raid = GetInstanceInfo()
    local text = AlertFor(raid, message)
    if text then Show(text) end
end)

local function Apply()
    events:UnregisterAllEvents()
    if not Enabled() then return end
    for _, ev in ipairs({ "CHAT_MSG_MONSTER_EMOTE", "CHAT_MSG_RAID_BOSS_EMOTE", "CHAT_MSG_MONSTER_YELL" }) do
        events:RegisterEvent(ev)
    end
end

CUI._BossAlerts = { Get = Get, Cfg = Cfg, Apply = Apply, AlertFor = AlertFor }

F.Start(Apply)
