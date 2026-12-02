if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_ToolsMenu.lua  (WoW Forever only)
--  Forever Tools menu: Shift-click the CludesUI minimap button (or its entry
--  in the addon list) for every Forever Tools window by name, grouped, so
--  none needs its slash command remembered. Each entry runs that window's
--  own command, and only commands that are loaded are listed.
-------------------------------------------------------------------------------
local GROUPS = {
    { "This Week", {
        { "CUIWEEKLY", "Weekly Checklist" },
        { "CUIRAIDCHECK", "Raid Check" },
        { "CUIROLLS", "Roll Tracker" },
        { "CUILOOTLOG", "Loot Log" },
        { "CUIHONOR", "Honor Today" },
    } },
    { "Dungeons", {
        { "CUIDUNGEONMAP", "Dungeon Map" },
        { "CUILFG", "Looking For Group" },
        { "CUILFMBOARD", "LFM Board" },
        { "CUIRESET", "Reset Dungeons" },
        { "CUIJOURNAL", "Dungeon Journal" },
        { "CUIGROUPINSPECT", "Group Inspect" },
    } },
    { "Levelling", {
        { "CUIZONES", "Where to Level" },
        { "CUIDISCOVERY", "Discovery" },
        { "CUIALTRESTED", "Alt Rested XP" },
        { "CUIQUESTSHARE", "Share Quests" },
        { "CUIGROUPQUESTS", "Group Quest LFM" },
    } },
    { "Professions", {
        { "CUIPROF", "Professions" },
        { "CUIPROFCD", "Profession Cooldowns" },
        { "CUIDISENCHANT", "Disenchant" },
    } },
    { "Character", {
        { "CUIBIS", "Best in Slot" },
        { "FOREVERTRINKETMENU", "Trinket Menu", "options" },
        { "CUITALENTBUILDS", "Talent Builds" },
        { "CUIWEAPONSKILLS", "Weapon Skills" },
        { "CUIHISTORY", "Player History" },
    } },
    { "PvP", {
        { "CUIPVP", "PvP" },
        { "CUIBGHISTORY", "Battleground History" },
    } },
}

local function Run(key, arg)
    local handler = SlashCmdList[key]
    if handler then handler(arg or "") end
end

-- The menu's groups and entries for loaded commands only: { title, { {key, label} } }.
local function Entries()
    local out = {}
    for _, group in ipairs(GROUPS) do
        local items = {}
        for _, entry in ipairs(group[2]) do
            if SlashCmdList[entry[1]] then items[#items + 1] = entry end
        end
        if #items > 0 then out[#out + 1] = { group[1], items } end
    end
    return out
end

local function Show(owner)
    CUI.Kit.ContextMenu(owner, function(_, root)
        root:CreateTitle(CUI.L("Forever Tools"))
        for _, group in ipairs(Entries()) do
            local sub = root:CreateButton(CUI.L(group[1]))
            for _, entry in ipairs(group[2]) do
                sub:CreateButton(CUI.L(entry[2]), function() Run(entry[1], entry[3]) end)
            end
        end
    end)
end

CUI.ForeverToolsMenu = Show
CUI._ToolsMenu = { Entries = Entries, Show = Show, Run = Run }
