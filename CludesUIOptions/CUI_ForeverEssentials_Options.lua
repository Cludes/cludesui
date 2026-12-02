if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
-------------------------------------------------------------------------------
--  CUI_ForeverEssentials_Options.lua
--  Registers the Forever Essentials sidebar addon (WoW Forever only) with its
--  tabs:
--    * General -- quality of life features (built by CUI_ForeverEssentials_General_Options.lua)
--    * Questing, Combat, Gear, Trade -- the General page's features by theme
--      (CUI_ForeverEssentials_<Page>_Options.lua); Travel also takes Journeys,
--      boat timers, the Town Map and the layer swap
--    * Dungeons -- "Dungeons & Raids": journal, map, kills, CC Marker Bar, LFG, inspect,
--      instance tracker, raid debuffs (CUI_ForeverEssentials_Dungeons_Options.lua)
--    * Travel -- flight timer (built by CUI_ForeverEssentials_Travel_Options.lua)
--    * Threat -- threat meter (built by CUI_ForeverEssentials_Threat_Options.lua)
--    * Loot   -- loot feed (built by CUI_ForeverEssentials_Loot_Options.lua)
--    * Macros -- macro manager (built by CUI_ForeverEssentials_Macros_Options.lua)
-------------------------------------------------------------------------------
-- Page names are DEEP-LINK IDENTIFIERS: every NavigateToElementSettings tuple
-- and What's New nav carries them as strings and fails SILENTLY on a mismatch.
if not CUI._ModuleNS["CludesUIForeverEssentials"] then return end -- module disabled: no options page

local PAGE_GENERAL = "General"
local PAGE_TRAVEL = "Travel"
local PAGE_THREAT = "Threat"
local PAGE_LOOT = "Loot"
local PAGE_MACROS = "Macros"
local PAGE_TRAINING = "Training"
local PAGE_PVP = "PvP"
local PAGE_DUNGEONS = "Dungeons"
local PAGE_QUESTING = "Questing"
local PAGE_COMBAT = "Combat"
local PAGE_GEAR = "Gear"
local PAGE_TRADE = "Trade"
local PAGE_TRINKETS = "Trinkets"

-- Item quality dropdown values and order from Poor up to last, each in its
-- colour (the General and Loot pages).
_G._CUI_ItemQualityValues = function(last)
    local values, sequence = {}, {}
    for q = Enum.ItemQuality.Poor, last do
        local key, color = tostring(q), ITEM_QUALITY_COLORS[q]
        local labelText = _G["ITEM_QUALITY" .. q .. "_DESC"] or key
        values[key] = color and (color.hex .. labelText .. "|r") or labelText
        sequence[#sequence + 1] = key
    end
    return values, sequence
end

-- Page reuse: a frame this file builds goes through the options frame pool
-- (CludesUI_FramePool.lua, the options addon's first file), which hands a
-- kept page its previous build's frames back reset to new; on any other
-- parent it is the plain CreateFrame. The buildPage below only hands each
-- tab to its own page file.
local CreateFrame = CUI._Pool.CreateFrame

CUI.AtLogin(function()
    CUI:RegisterModule("CludesUIForeverEssentials", {
        title = "Forever Tools",
        description = "Essential tools for WoW Forever.",
        pages = { PAGE_GENERAL, PAGE_DUNGEONS, PAGE_QUESTING, PAGE_COMBAT, PAGE_GEAR, PAGE_TRINKETS, PAGE_TRADE, PAGE_TRAVEL, PAGE_THREAT, PAGE_LOOT, PAGE_MACROS, PAGE_TRAINING, PAGE_PVP },
        tabLabels = { [PAGE_DUNGEONS] = "Dungeons & Raids", [PAGE_TRINKETS] = "Trinket Menu" },
        searchTerms = {
            "flight timer",
            "flight path",
            "threat",
            "threat meter",
            "aggro",
            "loot",
            "loot feed",
            "training",
            "trainer",
            "pvp",
            "spy",
            "kill on sight",
            "enemy players",
            "spells to train",
            "reputation",
            "currency",
            "uprank",
            "spell rank",
            "junk",
            "junk items",
            "macro",
            "macros",
            "macro manager",
            "simplified stats",
            "item stats",
            "stat colors",
            "tooltip stats",
            "world map",
            "map",
            "reveal",
            "unexplored",
            "fog of war",
            "fishing skill",
            "quest reward",
            "quest rewards",
            "sell value",
            "boat",
            "zeppelin",
            "zone exit",
            "dungeon entrance",
            "instance",
            "dungeon",
            "raid",
            "dungeon journal",
            "dungeon map",
            "boss kills",
            "crowd control",
            "cc",
            "sheep",
            "polymorph",
            "sap",
            "shackle",
            "marker",
            "raid marks",
            "looking for group",
            "lfg",
        },
        buildPage = function(page, hostFrame, yOffset)
            if page == PAGE_GENERAL and _G._CUI_BuildForeverGeneralPage then
                return _G._CUI_BuildForeverGeneralPage(page, hostFrame, yOffset)
            end
            if page == PAGE_QUESTING and _G._CUI_BuildForeverQuestingPage then
                return _G._CUI_BuildForeverQuestingPage(page, hostFrame, yOffset)
            end
            if page == PAGE_COMBAT and _G._CUI_BuildForeverCombatPage then
                return _G._CUI_BuildForeverCombatPage(page, hostFrame, yOffset)
            end
            if page == PAGE_GEAR and _G._CUI_BuildForeverGearPage then
                return _G._CUI_BuildForeverGearPage(page, hostFrame, yOffset)
            end
            if page == PAGE_TRADE and _G._CUI_BuildForeverTradePage then
                return _G._CUI_BuildForeverTradePage(page, hostFrame, yOffset)
            end
            if page == PAGE_DUNGEONS and _G._CUI_BuildForeverDungeonsPage then
                return _G._CUI_BuildForeverDungeonsPage(page, hostFrame, yOffset)
            end
            if page == PAGE_TRAVEL and _G._CUI_BuildFlightTimerPage then
                return _G._CUI_BuildFlightTimerPage(page, hostFrame, yOffset)
            end
            if page == PAGE_THREAT and _G._CUI_BuildThreatMeterPage then
                return _G._CUI_BuildThreatMeterPage(page, hostFrame, yOffset)
            end
            if page == PAGE_LOOT and _G._CUI_BuildLootFeedPage then
                return _G._CUI_BuildLootFeedPage(page, hostFrame, yOffset)
            end
            if page == PAGE_MACROS and _G._CUI_BuildForeverMacrosPage then
                return _G._CUI_BuildForeverMacrosPage(page, hostFrame, yOffset)
            end
            if page == PAGE_TRAINING and _G._CUI_BuildForeverTrainingPage then
                return _G._CUI_BuildForeverTrainingPage(page, hostFrame, yOffset)
            end
            if page == PAGE_TRINKETS and _G._CUI_BuildForeverTrinketsPage then
                return _G._CUI_BuildForeverTrinketsPage(page, hostFrame, yOffset)
            end
            if page == PAGE_PVP and _G._CUI_BuildForeverPvPPage then
                return _G._CUI_BuildForeverPvPPage(page, hostFrame, yOffset)
            end
        end,
        -- The Travel, Threat, Loot and Macros headers live in the content header; declaring a
        -- page's builder makes a cached page whose header was dropped rebuild with it.
        getHeaderBuilder = function(page)
            if page == PAGE_TRAVEL then return _G._CUI_TravelHeaderBuilder end
            if page == PAGE_THREAT then return _G._CUI_ThreatHeaderBuilder end
            if page == PAGE_LOOT then return _G._CUI_LootHeaderBuilder end
            if page == PAGE_MACROS and CUI._MacroManager.Enabled() then
                return _G._CUI_MacrosHeaderBuilder
            end
        end,
        resetScope = "account",
        onReset = function()
            if CludesUIDB then
                CludesUIDB.flightTimer = nil
                CludesUIDB.threatMeter = nil
                CludesUIDB.lootFeed = nil
                -- spellUprankChars, the ranks each character has had, is not a setting: it stays, so the
                -- option turned on again swaps only ranks learned since
                CludesUIDB.spellUprank = nil
                CludesUIDB.junkList = nil
                CludesUIDB.junkListExcluded = nil
                CludesUIDB.simplifiedStats = nil
                CludesUIDB.activeForm = nil
                CludesUIDB.classicSpellbook = nil
                CludesUIDB.classicTalents = nil
                CludesUIDB.macroManager = nil
                CludesUIDB.questRewards = nil
                CludesUIDB.zoneLevels = nil
                -- The per-character favorites are the player's picks: only the switch resets.
                if CludesUIDB.petSummon then CludesUIDB.petSummon.enabled = nil end
                -- The CVars a session holds stay recorded, so Apply can give them back.
                local fi = CludesUIDB.fishing
                CludesUIDB.fishing = fi and fi.held and { held = fi.held } or nil
                CludesUIDB.mapTravel = nil
                -- The game's mapFade from before stays, so Apply can give it back.
                local mf = CludesUIDB.worldMapFade
                CludesUIDB.worldMapFade = mf and mf.mapFadeWas ~= nil and { mapFadeWas = mf.mapFadeWas }
                    or nil
                CludesUIDB.gatherSkill = nil
                if CludesUIDB.unlockAnchors then
                    CludesUIDB.unlockAnchors.CUI_FlightTimer = nil
                    CludesUIDB.unlockAnchors.CUI_ThreatMeter = nil
                    CludesUIDB.unlockAnchors.CUI_LootFeed = nil
                    CludesUIDB.unlockAnchors.CUI_JunkList = nil
                    CludesUIDB.unlockAnchors.CUI_ActiveForm = nil
                end
            end
            local FT = CUI._FlightTimer
            if FT then
                FT.Apply()
                FT.ApplyStyle()
                FT.ApplyPosition()
            end
            local TM = CUI._ThreatMeter
            if TM then
                TM.Apply()
                TM.ApplyStyle()
                TM.ApplyPosition()
            end
            local LF = CUI._LootFeed
            if LF then
                LF.Apply()
                LF.ApplyStyle()
                LF.ApplyPosition()
            end
            if CUI._SpellUprank then CUI._SpellUprank.Apply() end
            if CUI._JunkItems then CUI._JunkItems.Apply() end
            if CUI._ActiveForm then CUI._ActiveForm.Apply() end
            if CUI._ClassicSpellbook then CUI._ClassicSpellbook.Apply() end
            if CUI._ClassicTalents then CUI._ClassicTalents.Apply() end
            if CUI._QuestRewards then CUI._QuestRewards.Apply() end
            if CUI._ZoneLevels then CUI._ZoneLevels.Apply() end
            if CUI._PetSummon then CUI._PetSummon.Apply() end
            if CUI._Fishing then CUI._Fishing.Apply() end
            if CUI._MapTravel then CUI._MapTravel.Apply() end
            if CUI._MapFade then CUI._MapFade.Apply() end
            if CUI._GatherSkill then CUI._GatherSkill.Apply() end
            CUI:InvalidatePageCache()
        end,
    })
end)
