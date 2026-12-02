if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_DungeonProgress.lua  (WoW Forever only)
--  Dungeon Progress Note (off by default): after each boss kill in a dungeon
--  or raid, a chat line says how many of its bosses are down: "3 of 6 bosses
--  down in The Deadmines." A dungeon with wings (Dire Maul) counts the wing
--  of the boss just killed. Bosses come from the Dungeon Journal's data; a
--  fight shared by two bosses counts once. Kills are kept for the instance
--  you are in this session (by its ID), so a new instance starts again.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("dungeonProgress", { enabled = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local J = module.Journal
local byEncounter -- encounterID -> { dungeon, wing }
local killed, inInstance = {}, nil -- encounterIDs down; the instance they belong to

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local function Index()
    byEncounter = {}
    for _, dungeon in ipairs(J and J.dungeons or {}) do
        for _, wing in ipairs(dungeon.wings or {}) do
            for _, boss in ipairs(wing.bosses or {}) do
                for _, id in ipairs(boss.encounters or {}) do
                    byEncounter[id] = byEncounter[id] or { dungeon = dungeon, wing = wing }
                end
            end
        end
    end
end

-- The distinct fights in a wing.
local function Fights(wing)
    local list, seen = {}, {}
    for _, boss in ipairs(wing.bosses or {}) do
        for _, id in ipairs(boss.encounters or {}) do
            if not seen[id] then
                seen[id] = true
                list[#list + 1] = id
            end
        end
    end
    return list
end

local function Say(text)
    CUI.Print("|cff4cc9f0" .. CUI.L("Dungeon Progress:") .. "|r " .. CUI.SentenceCase(text))
end

local function OnKill(encounterID)
    if not byEncounter then Index() end
    local where = byEncounter[encounterID]
    if not where then return end
    killed[encounterID] = true
    local fights = Fights(where.wing)
    local down = 0
    for _, id in ipairs(fights) do
        if killed[id] then down = down + 1 end
    end
    local name = where.dungeon.name or "?"
    if where.wing.name and #(where.dungeon.wings or {}) > 1 then name = name .. " " .. where.wing.name end
    if down >= #fights then
        Say(CUI.Lf("All %1$d bosses are down in %2$s.", #fights, name))
    else
        Say(CUI.Lf("%1$d of %2$d bosses down in %3$s.", down, #fights, name))
    end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, encounterID, _, _, _, success)
    if event == "PLAYER_ENTERING_WORLD" then
        local inside = IsInInstance()
        local id = inside and Plain(select(8, GetInstanceInfo())) or nil
        -- A different instance starts the count again; going out and back keeps it.
        if id and id ~= inInstance then
            wipe(killed)
            inInstance = id
        end
        return
    end
    encounterID, success = Plain(encounterID), Plain(success)
    if encounterID and success == 1 then OnKill(encounterID) end
end)

local function Apply()
    events:UnregisterAllEvents()
    if not Enabled() then return end
    events:RegisterEvent("ENCOUNTER_END")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
end

CUI._DungeonProgress = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
