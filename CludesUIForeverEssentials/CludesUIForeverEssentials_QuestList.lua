if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_QuestList.lua  (WoW Forever only)
--  Discovery's Quest List and Rares tabs.
--    Quest List   every quest of every zone for your character: how many you
--                 have done per zone, each chain's step you are on, and why a
--                 quest is not open yet (an earlier quest, a profession,
--                 reputation, not offered any more). Search names or givers.
--    Rares        every rare of every zone and which this character killed
--                 (counted from when Discovery is on; Shift-click ticks one
--                 off by hand), with their drops.
--  Quest pins put a ! at each giver with a quest for you, rare pins a star
--  where each rare spawns, and Rare Alerts show a card when a rare is near
--  (left-click it to target the rare). What a giver really offers you is
--  learned from its window, so a quest the data has wrong corrects itself.
--  Data: CludesUIForeverEssentials_QuestData.lua.
-------------------------------------------------------------------------------
local _, module = ...

local DF = module.DiscoveryFeature
if not DF then return end

local F = module.Feature("questList", {
    hideDone = false,
    questPins = true,
    pinGrey = false,
    chainsOnly = false,
    pinSize = 20,
    rarePins = true,
    rarePinsKilled = false,
    rareHideKilled = false,
    rareAlert = true,
    rareAlertKilled = false,
    rareAlertSkull = false,
    rareSound = true,
    rareAlertTime = 20,
}, { point = "CENTER", relPoint = "CENTER", x = 0, y = 260 })
local Get = F.Get
local function On() return DF.Enabled() end

local ACCENT = CUI.Kit.SyncAccent({}) -- refreshed on each draw
local MUTED = { 0.6, 0.65, 0.7 }
local GOLD = { 1, 0.82, 0 }
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t"
local NONE = {}
local function Grey(text) return "|cff9aa6b2" .. text .. "|r" end
local function Secret(val) return issecretvalue ~= nil and issecretvalue(val) end
local function ListFont() return CUI.GetFontPath("essentials") end
local SAME_MAPS = { [2665] = 2521 }
local function MainMap(map) return map and (SAME_MAPS[map] or map) end

local QD, RD
local function LoadQuestData()
    if not QD then
        QD = module.QuestData()
        module.QuestData = nil
    end
    return QD
end
local function LoadRareData()
    if not RD then
        RD = module.RareData()
        module.RareData = nil
    end
    return RD
end

local function CharacterKey() return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?") end
local function CharacterStore(key)
    local conf = F.Cfg()
    conf[key] = conf[key] or {}
    local char = CharacterKey()
    conf[key][char] = conf[key][char] or {}
    return conf[key][char]
end

local Link = module.DiscoveryLink
local ZoneLabel = module.DiscoveryZoneName

-------------------------------------------------------------------------------
--  Quest rules
-------------------------------------------------------------------------------
local Q = {}
do
    local NAME, LEVEL, REQ_LEVEL, SIDE, RACES, CLASSES, MAP, X, Y, GIVER, ITEM =
        1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11
    local ALLIANCE, HORDE = 1, 2
    local RACE_BITS =
        { [1] = 0, [2] = 1, [3] = 2, [4] = 3, [5] = 4, [6] = 5, [7] = 6, [8] = 7, [95] = 32, [96] = 33 }
    local MAX_UNDER, CLASSIC_GREEN_RANGE, MISSES_HELD = 10, 8, 2
    local D
    local mine, zoneOf, chains, chainOf, closers, recipes, needs, teaches
    local ranks, untils, maxLevels, minReps, maxReps, factions
    local opened, reopened = {}, {}
    local done, logged, skills, known, standings = {}, {}, {}, {}, {}
    local byMap
    local zoneChains, zoneSingles, seenChain = {}, {}, {}
    local found, foundIn = {}, {}
    local named = {}
    local givers, spare, giverAt = {}, {}, {}
    local blocking = {}

    local function HasBit(mask, bit) return math.floor(mask / 2 ^ bit) % 2 == 1 end

    local function ForMe(quest, side, raceBit, classBit)
        if quest[SIDE] == ALLIANCE and side ~= ALLIANCE then return false end
        if quest[SIDE] == HORDE and side ~= HORDE then return false end
        if quest[RACES] > 0 and raceBit and not HasBit(quest[RACES], raceBit) then return false end
        if quest[CLASSES] > 0 and classBit and not HasBit(quest[CLASSES], classBit) then return false end
        return true
    end

    local function StepsForMe(steps)
        local own = {}
        for _, step in ipairs(steps) do
            local ids = {}
            for _, questID in ipairs(step) do
                if mine[questID] then ids[#ids + 1] = questID end
            end
            ids.any = step.any
            if #ids > 0 then own[#own + 1] = ids end
        end
        return own
    end

    local function LinkChain(own)
        local first = D.Quests[own[1][1]]
        local chain = { steps = own, name = first[NAME], level = first[LEVEL], id = #chains + 1 }
        chains[#chains + 1] = chain
        for _, ids in ipairs(own) do
            for _, questID in ipairs(ids) do
                chainOf[questID] = chain
            end
        end
    end

    local function RecordCloser(questID, other)
        if not mine[questID] then return end
        local entries = closers[questID]
        if not entries then
            entries = {}
            closers[questID] = entries
        end
        entries[#entries + 1] = other
    end

    local function MapClosers()
        closers, recipes, factions = {}, {}, {}
        needs, teaches, ranks, untils =
            D.Profession or NONE, D.Recipe or NONE, D.SkillRank or NONE, D.Until or NONE
        maxLevels, minReps, maxReps = D.MaxLevel or NONE, D.MinReputation or NONE, D.MaxReputation or NONE
        local groupOf = {}
        for _, set in ipairs(D.Exclusive or NONE) do
            for _, questID in ipairs(set) do
                groupOf[questID] = set
                for _, other in ipairs(set) do
                    if other ~= questID then RecordCloser(questID, other) end
                end
            end
        end
        for questID, target in pairs(D.Breadcrumb or NONE) do
            RecordCloser(questID, target)
            for _, other in ipairs(groupOf[target] or NONE) do
                if other ~= target then RecordCloser(questID, other) end
            end
        end
        for questID, elements in pairs(D.Requires) do
            for _, element in ipairs(elements) do
                if type(element) == "table" then
                    for _, before in ipairs(element) do
                        RecordCloser(before, questID)
                    end
                else
                    RecordCloser(element, questID)
                end
            end
        end
        for questID, others in pairs(D.ClosedBy or NONE) do
            for _, other in ipairs(others) do
                RecordCloser(questID, other)
            end
        end
        for _, spell in pairs(teaches) do
            recipes[spell] = true
        end
        for _, rep in pairs(minReps) do
            factions[rep[1]] = true
        end
        for _, rep in pairs(maxReps) do
            factions[rep[1]] = true
        end
    end

    local function Prepare()
        if mine then return end
        D = LoadQuestData()
        mine, zoneOf, chains, chainOf = {}, {}, {}, {}
        local side = UnitFactionGroup("player") == "Horde" and HORDE or ALLIANCE
        local raceBit = RACE_BITS[select(3, UnitRace("player"))]
        local classID = select(3, UnitClass("player"))
        local classBit = classID and classID - 1
        for questID, quest in pairs(D.Quests) do
            if ForMe(quest, side, raceBit, classBit) then mine[questID] = true end
        end
        for questID in pairs(CharacterStore("mine")) do
            if D.Quests[questID] then mine[questID] = true end
        end
        for _, zone in ipairs(D.Zones) do
            for _, questID in ipairs(zone.quests) do
                zoneOf[questID] = zone
            end
        end
        for _, steps in ipairs(D.Chains) do
            local own = StepsForMe(steps)
            if #own > 1 then LinkChain(own) end
        end
        MapClosers()
    end
    Q.Prepare = Prepare

    local function NoteSkills(...)
        for i = 1, select("#", ...) do
            local index = select(i, ...)
            if index then
                local rank, _, _, _, line = select(3, GetProfessionInfo(index))
                if line then skills[line] = rank end
            end
        end
    end

    local function ReadLearned()
        wipe(skills)
        NoteSkills(GetProfessions())
        wipe(known)
        for spell in pairs(recipes) do
            known[spell] = C_SpellBook.IsSpellKnown(spell)
        end
        wipe(standings)
        for faction in pairs(factions) do
            local info = C_Reputation.GetFactionDataByID(faction)
            standings[faction] = info and info.currentStanding
        end
        wipe(logged)
        for index = 1, C_QuestLog.GetNumQuestLogEntries() do
            local questID = C_QuestLog.GetQuestIDForLogIndex(index)
            if questID then logged[questID] = true end
        end
    end

    local function Outlevelled(questID)
        local level, rep = maxLevels[questID], maxReps[questID]
        if level and UnitLevel("player") > level then return true end
        local standing = rep and standings[rep[1]]
        return standing ~= nil and standing >= rep[2]
    end

    local function LacksReputation(questID)
        local rep = minReps[questID]
        local standing = rep and standings[rep[1]]
        return standing ~= nil and standing < rep[2]
    end

    local function IsClosed(questID)
        local status
        local skill = needs[questID]
        if skill and (skills[skill] or 0) < (ranks[questID] or 1) then
            status = "skill"
        elseif known[teaches[questID]] or done[untils[questID]] or Outlevelled(questID) then
            status = "closed"
        else
            local entries = closers[questID] or NONE
            for index = 1, #entries do
                if done[entries[index]] or logged[entries[index]] then
                    status = "closed"
                    break
                end
            end
        end
        if not status and LacksReputation(questID) then status = "rep" end
        if status and not reopened[questID] then return status end
    end

    local function ZoneTurnIns(questID)
        local zone = zoneOf and zoneOf[questID]
        return zone and CharacterStore("turnIns")[zone.map] or 0
    end

    local function QuestLevel(questID) return D.Quests[questID][LEVEL] end

    local function LevelAndName(entry)
        if type(entry) == "table" then return entry.level, entry.name end
        local quest = D.Quests[entry]
        return quest[LEVEL], quest[NAME]
    end

    local function ByLevel(a, b)
        local la, na = LevelAndName(a)
        local lb, nb = LevelAndName(b)
        if la ~= lb then return la < lb end
        return na < nb
    end

    local function ChainSortKey(questID)
        local chain = chainOf[questID]
        if not chain then return QuestLevel(questID), 0, 0 end
        return chain.level, chain.id, (Q.ChainStep(questID))
    end

    local function ByChainOrder(a, b)
        local la, ca, sa = ChainSortKey(a)
        local lb, cb, sb = ChainSortKey(b)
        if la ~= lb then return la < lb end
        if ca ~= cb then return ca < cb end
        if sa ~= sb then return sa < sb end
        return D.Quests[a][NAME] < D.Quests[b][NAME]
    end

    local function MatchesSearch(quest, text)
        if quest[NAME]:lower():find(text, 1, true) then return true end
        return quest[GIVER] ~= nil and quest[GIVER]:lower():find(text, 1, true) ~= nil
    end

    local function IndexQuests()
        if byMap then return end
        byMap = {}
        for questID, quest in pairs(D.Quests) do
            local map = quest[MAP]
            if map and mine[questID] then
                byMap[map] = byMap[map] or {}
                table.insert(byMap[map], questID)
            end
        end
    end

    local function ReleaseGivers()
        for index = #givers, 1, -1 do
            local entry = givers[index]
            wipe(entry.quests)
            spare[#spare + 1] = entry
            givers[index] = nil
        end
        wipe(giverAt)
    end

    local function GiverAt(quest)
        local key = quest[X] .. ":" .. quest[Y]
        local entry = giverAt[key]
        if entry then return entry end
        entry = table.remove(spare) or { quests = {} }
        entry.x, entry.y, entry.grey, entry.repeatable, entry.dungeon = quest[X], quest[Y], true, true, false
        giverAt[key] = entry
        givers[#givers + 1] = entry
        return entry
    end

    local function ListQuest(questID)
        local chain = chainOf[questID]
        if not chain then
            zoneSingles[#zoneSingles + 1] = questID
            return
        end
        if seenChain[chain] then return end
        seenChain[chain] = true
        zoneChains[#zoneChains + 1] = chain
    end

    local function ShowQuest(questID, chainsOnly)
        return Q.Available(questID) and (chainOf[questID] ~= nil or not chainsOnly or Q.Dungeon(questID))
    end

    local function AttachToGiver(questID, trivial)
        local entry = GiverAt(D.Quests[questID])
        table.insert(entry.quests, questID)
        if not trivial then entry.grey = false end
        if not Q.Repeatable(questID) then entry.repeatable = false end
        if Q.Dungeon(questID) and not Q.Battleground(questID) then entry.dungeon = true end
    end

    function Q.Refresh()
        Prepare()
        opened, reopened = CharacterStore("opened"), CharacterStore("reopened")
        ReadLearned()
        wipe(done)
        local all = C_QuestLog.GetAllCompletedQuestIDs and C_QuestLog.GetAllCompletedQuestIDs()
        if all then
            for index = 1, #all do
                done[all[index]] = true
            end
            return
        end
        for questID in pairs(mine) do
            if C_QuestLog.IsQuestFlaggedCompleted(questID) then done[questID] = true end
        end
    end

    function Q.Done(questID) return done[questID] == true end
    function Q.InLog(questID) return C_QuestLog.GetLogIndexForQuestID(questID) ~= nil end
    function Q.Mine(questID) return mine[questID] == true end
    function Q.Name(questID) return D.Quests[questID][NAME] end
    function Q.Level(questID) return QuestLevel(questID) end

    function Q.SetMine(ids)
        Prepare()
        local storage
        for questID in pairs(ids) do
            if not mine[questID] and D.Quests[questID] then
                storage = storage or CharacterStore("mine")
                storage[questID] = true
            end
        end
        if not storage then return end
        mine, byMap = nil, nil
        Prepare()
    end

    function Q.RequiredLevel(questID)
        local quest = D.Quests[questID]
        return math.max(quest[REQ_LEVEL], quest[LEVEL] - MAX_UNDER)
    end

    function Q.Zone(questID) return zoneOf[questID] end
    function Q.Chain(questID) return chainOf[questID] end
    function Q.Zones()
        Prepare()
        return D.Zones
    end
    function Q.Giver(questID) return D.Quests[questID][GIVER] end
    function Q.Item(questID) return D.Quests[questID][ITEM] end
    function Q.Repeatable(questID) return D.Repeatable ~= nil and D.Repeatable[questID] == true end
    function Q.Dungeon(questID) return D.Dungeon ~= nil and D.Dungeon[questID] == true end
    function Q.Battleground(questID) return D.Battleground ~= nil and D.Battleground[questID] == true end
    function Q.Elsewhere(questID) return D.Elsewhere ~= nil and D.Elsewhere[questID] == true end

    function Q.Spot(questID)
        local quest = D.Quests[questID]
        if quest[MAP] then return quest[MAP], quest[X], quest[Y] end
    end

    function Q.StepDone(step)
        for _, questID in ipairs(step) do
            if done[questID] and step.any then return true end
            if not done[questID] and not step.any then return false end
        end
        return not step.any
    end

    function Q.ChainAt(chain)
        local steps = chain.steps
        for index = #steps, 1, -1 do
            if Q.StepDone(steps[index]) then return index + 1, #steps end
        end
        return 1, #steps
    end

    function Q.NotOffered(questID)
        local entry = CharacterStore("notOffered")[questID]
        if not entry then return false end
        if (entry[3] or 1) >= MISSES_HELD then return true end
        return entry[1] == UnitLevel("player") and entry[2] == ZoneTurnIns(questID)
    end

    function Q.SetOffered(questID, offered)
        local storage = CharacterStore("notOffered")
        local entry, level = storage[questID], UnitLevel("player")
        if offered then
            storage[questID] = nil
        elseif not entry then
            storage[questID] = { level, ZoneTurnIns(questID), 1 }
        else
            if entry[1] ~= level then entry[3] = (entry[3] or 1) + 1 end
            entry[1], entry[2] = level, ZoneTurnIns(questID)
        end
    end

    function Q.CountTurnIn(questID)
        Prepare()
        local zone = zoneOf[questID]
        if not zone then return end
        local turnIns = CharacterStore("turnIns")
        turnIns[zone.map] = (turnIns[zone.map] or 0) + 1
    end

    function Q.State(questID)
        local status = Q.Expected(questID)
        if status == "open" and Q.NotOffered(questID) then return "held" end
        return status
    end

    local function Counted(questID) return mine[questID] or not D.Quests[questID] end

    local function Satisfied(element)
        if type(element) == "number" then return done[element] or not Counted(element) end
        local counted = false
        for _, questID in ipairs(element) do
            if done[questID] then return true end
            if Counted(questID) then counted = true end
        end
        return not counted
    end

    function Q.Opened(questID)
        for _, element in ipairs(D.Requires[questID] or NONE) do
            if not Satisfied(element) then return opened[questID] == true end
        end
        return true
    end

    function Q.SetOpened(questID) CharacterStore("opened")[questID] = true end
    function Q.SetReopened(questID) CharacterStore("reopened")[questID] = true end

    function Q.Blocking(questID)
        wipe(blocking)
        for _, element in ipairs(D.Requires[questID] or NONE) do
            if not Satisfied(element) then
                local first = element
                if type(element) == "table" then
                    for _, other in ipairs(element) do
                        if Counted(other) then
                            first = other
                            break
                        end
                    end
                end
                blocking[#blocking + 1] = first
            end
        end
        return blocking
    end

    function Q.Title(questID)
        local quest = D.Quests[questID]
        return quest and quest[NAME] or C_QuestLog.GetTitleForQuestID(questID)
    end

    function Q.Expected(questID)
        if done[questID] then return "done" end
        if Q.InLog(questID) then return "log" end
        local closed = IsClosed(questID)
        if closed then return closed end
        if not Q.Opened(questID) then return "later" end
        if UnitLevel("player") < Q.RequiredLevel(questID) then return "low" end
        return "open"
    end

    function Q.ZoneProgress(zone)
        local num, sum, low, high = 0, 0, nil, nil
        for _, questID in ipairs(zone.quests) do
            if
                mine[questID]
                and not Q.Repeatable(questID)
                and not Q.Dungeon(questID)
                and not Q.Elsewhere(questID)
                and (done[questID] or not IsClosed(questID) or Q.InLog(questID))
            then
                sum = sum + 1
                if done[questID] then num = num + 1 end
                local level = QuestLevel(questID)
                if level > 0 then
                    low = math.min(low or level, level)
                    high = math.max(high or level, level)
                end
            end
        end
        return num, sum, low, high
    end

    function Q.Progress()
        local num, sum = 0, 0
        for _, zone in ipairs(D.Zones) do
            local zn, zt = Q.ZoneProgress(zone)
            num, sum = num + zn, sum + zt
        end
        return num, sum
    end

    function Q.ZoneLists(zone)
        wipe(zoneChains)
        wipe(zoneSingles)
        wipe(seenChain)
        for _, questID in ipairs(zone.quests) do
            if mine[questID] then ListQuest(questID) end
        end
        table.sort(zoneChains, ByLevel)
        table.sort(zoneSingles, ByLevel)
        return zoneChains, zoneSingles
    end

    function Q.ChainStep(questID)
        local chain = chainOf[questID]
        if not chain then return end
        for index, step in ipairs(chain.steps) do
            for _, other in ipairs(step) do
                if other == questID then return index, #chain.steps end
            end
        end
    end

    function Q.Search(text, limit)
        Prepare()
        wipe(found)
        local num = 0
        for _, zone in ipairs(D.Zones) do
            local entry = foundIn[zone] or { zone = zone, ids = {} }
            foundIn[zone] = entry
            local ids = wipe(entry.ids)
            for _, questID in ipairs(zone.quests) do
                if mine[questID] and MatchesSearch(D.Quests[questID], text) then
                    num = num + 1
                    if num <= limit then ids[#ids + 1] = questID end
                end
            end
            if #ids > 0 then
                table.sort(ids, ByChainOrder)
                found[#found + 1] = entry
            end
        end
        return found, num
    end

    function Q.CurrentZone()
        Prepare()
        local map = MainMap(C_Map.GetBestMapForUnit("player"))
        while map do
            for _, zone in ipairs(D.Zones) do
                if zone.map == map then return zone end
            end
            local details = C_Map.GetMapInfo(map)
            map = details and details.parentMapID ~= 0 and details.parentMapID or nil
        end
    end

    function Q.Link(questID)
        local map, posX, posY = Q.Spot(questID)
        if map then
            Link(Q.Name(questID), map, posX, posY, Q.Giver(questID) and ("(" .. Q.Giver(questID) .. ")"))
        end
    end

    function Q.Trivial(questID)
        local level = QuestLevel(questID)
        if level <= 0 then return false end
        if QuestDifficultyColors and QuestDifficultyColors.trivial then
            return GetQuestDifficultyColor(level) == QuestDifficultyColors.trivial
        end
        local green = GetQuestGreenRange and GetQuestGreenRange() or CLASSIC_GREEN_RANGE
        return level < UnitLevel("player") - green
    end

    function Q.Available(questID) return mine[questID] == true and Q.State(questID) == "open" end

    function Q.GiverQuests(name, mapID)
        if Secret(name) then return NONE end
        Prepare()
        IndexQuests()
        wipe(named)
        for _, questID in ipairs(byMap[mapID] or NONE) do
            if D.Quests[questID][GIVER] == name then named[#named + 1] = questID end
        end
        return named
    end

    function Q.Givers(mapID, grey, chainsOnly)
        Prepare()
        IndexQuests()
        ReleaseGivers()
        for _, questID in ipairs(byMap[MainMap(mapID)] or NONE) do
            if ShowQuest(questID, chainsOnly) then
                local trivial = Q.Trivial(questID)
                if grey or not trivial then AttachToGiver(questID, trivial) end
            end
        end
        return givers
    end
end

-------------------------------------------------------------------------------
--  Givers: learn from the quest givers you speak to what they really offer
-------------------------------------------------------------------------------
local giverEvents = CreateFrame("Frame")
do
    local CLOSED = { closed = true, skill = true, rep = true }
    local offered, titles = {}, {}
    local listed

    local function UnitGUIDIfReadable(unit)
        local guid = UnitGUID(unit)
        if not Secret(guid) then return guid end
    end

    local function NoteUnit(unit)
        if not UnitExists(unit) or UnitIsPlayer(unit) then return end
        local zone = Q.CurrentZone()
        if not zone then return end
        Q.Refresh()
        Q.SetMine(offered)
        local trivial = C_Minimap
            and C_Minimap.IsFilteredOut
            and Enum.MinimapTrackingFilter
            and not C_Minimap.IsFilteredOut(Enum.MinimapTrackingFilter.TrivialQuests)
        for _, questID in ipairs(Q.GiverQuests(UnitName(unit), zone.map)) do
            if offered[questID] and CLOSED[Q.Expected(questID)] then Q.SetReopened(questID) end
            if offered[questID] and Q.Expected(questID) == "later" then Q.SetOpened(questID) end
            if Q.Expected(questID) == "open" and (trivial or not Q.Trivial(questID)) then
                Q.SetOffered(questID, offered[questID] == true)
            end
        end
    end

    giverEvents:SetScript("OnEvent", function(_, evt, ...)
        if evt == "GOSSIP_SHOW" then
            wipe(offered)
            for _, quest in ipairs(C_GossipInfo.GetAvailableQuests() or NONE) do
                if quest.questID then offered[quest.questID] = true end
            end
            listed = UnitGUIDIfReadable("npc")
            NoteUnit("npc")
        elseif evt == "QUEST_GREETING" then
            wipe(offered)
            wipe(titles)
            for index = 1, GetNumAvailableQuests() do
                local questID = GetAvailableQuestInfo and select(5, GetAvailableQuestInfo(index))
                if questID then
                    offered[questID] = true
                else
                    titles[GetAvailableTitle(index) or ""] = true
                end
            end
            if next(titles) then
                local zone = Q.CurrentZone()
                if zone then
                    for _, questID in ipairs(Q.GiverQuests(UnitName("npc"), zone.map)) do
                        if titles[Q.Name(questID)] then offered[questID] = true end
                    end
                end
            end
            listed = UnitGUIDIfReadable("npc")
            NoteUnit("npc")
        elseif evt == "QUEST_DETAIL" then
            local guid = UnitGUIDIfReadable("questnpc")
            if not guid or guid == listed then return end
            wipe(offered)
            offered[GetQuestID()] = true
            NoteUnit("questnpc")
        elseif evt == "QUEST_TURNED_IN" then
            Q.CountTurnIn((...))
        end
    end)
end

-------------------------------------------------------------------------------
--  Rare rules and kills
-------------------------------------------------------------------------------
local R = {}
local killEvents = CreateFrame("Frame")
do
    local NAME, LOW, HIGH, ELITE, REACT_A, REACT_H, MAP, SPOTS, TRAIL = 1, 2, 3, 4, 5, 6, 7, 8, 9
    local LOOT_ID, LOOT_QUALITY, LOOT_CHANCE, LOOT_NAME, LOOT_NEW = 1, 2, 3, 4, 5
    local D
    local mine, byMap
    local listeners = {}
    local entries, found, foundIn, lowered = {}, {}, {}, {}

    local function Prepare()
        if mine then return end
        D = LoadRareData()
        mine = {}
        local react = UnitFactionGroup("player") == "Horde" and REACT_H or REACT_A
        for npc, rare in pairs(D.Rares) do
            if rare[react] ~= 1 then mine[npc] = true end
        end
    end
    R.Prepare = Prepare

    local function RareKills() return CharacterStore("rareKills") end
    local function Drops() return CharacterStore("rareDrops") end
    local function NotifyRare(npc)
        for _, func in ipairs(listeners) do
            func(npc)
        end
    end

    local function ZoneOfMap(map)
        for _, zone in ipairs(D.Zones) do
            if zone.map == map then return zone end
        end
    end

    local function NearestPoint(points, px, py, bx, by, bestD)
        for index = 1, #points, 2 do
            local dx, dy = points[index] / 100 - px, points[index + 1] / 100 - py
            local dist = dx * dx + dy * dy
            if not bestD or dist < bestD then
                bx, by, bestD = points[index], points[index + 1], dist
            end
        end
        return bx, by, bestD
    end

    function R.NpcOf(guid)
        if type(guid) ~= "string" or Secret(guid) then return end
        local kind, _, _, _, _, npcID = strsplit("-", guid)
        if kind == "Creature" or kind == "Vehicle" then return tonumber(npcID) end
    end

    function R.Known(npc)
        Prepare()
        return D.Rares[npc] ~= nil
    end
    function R.Name(npc) return D.Rares[npc][NAME] end
    function R.Elite(npc) return D.Rares[npc][ELITE] == 1 end
    function R.Map(npc) return D.Rares[npc][MAP] end
    function R.Levels(npc)
        local rare = D.Rares[npc]
        return rare[LOW], rare[HIGH]
    end
    function R.LevelText(npc)
        local low, high = R.Levels(npc)
        if low <= 0 then return "??" end
        if low == high then return tostring(low) end
        return ("%d-%d"):format(low, high)
    end
    function R.Mine(npc)
        Prepare()
        return mine[npc] == true
    end
    function R.OnChange(func) listeners[#listeners + 1] = func end
    function R.Killed(npc) return RareKills()[npc] ~= nil end
    function R.Record(npc) return RareKills()[npc] end

    function R.AddKill(npc, guid)
        local all = RareKills()
        local record = all[npc] or { n = 0 }
        record.n = record.n + 1
        record.at = time()
        record.guid = guid
        all[npc] = record
        NotifyRare(npc)
    end

    function R.SetKilled(npc, killed)
        local all = RareKills()
        all[npc] = killed and (all[npc] or { n = 0, at = time() }) or nil
        NotifyRare(npc)
    end

    function R.Dropped(npc, itemID)
        local items = Drops()[npc]
        return items ~= nil and items[itemID] ~= nil
    end

    function R.AddDrop(npc, itemID)
        local all = Drops()
        all[npc] = all[npc] or {}
        if all[npc][itemID] then return end
        all[npc][itemID] = time()
        NotifyRare(npc)
    end

    function R.ZoneProgress(zone)
        Prepare()
        local all = RareKills()
        local num, sum, low, high = 0, 0, nil, nil
        for _, npc in ipairs(zone.rares) do
            if mine[npc] then
                sum = sum + 1
                if all[npc] then num = num + 1 end
                local lo, hi = R.Levels(npc)
                if lo > 0 then
                    low = math.min(low or lo, lo)
                    high = math.max(high or hi, hi)
                end
            end
        end
        return num, sum, low, high
    end

    function R.Progress()
        Prepare()
        local num, sum = 0, 0
        for _, zone in ipairs(D.Zones) do
            local zn, zt = R.ZoneProgress(zone)
            num, sum = num + zn, sum + zt
        end
        return num, sum
    end

    function R.Zones()
        Prepare()
        return D.Zones
    end

    function R.ZoneList(zone)
        Prepare()
        wipe(entries)
        for _, npc in ipairs(zone.rares) do
            if mine[npc] then entries[#entries + 1] = npc end
        end
        return entries
    end

    function R.CurrentZone()
        Prepare()
        local map = MainMap(C_Map.GetBestMapForUnit("player"))
        while map do
            local zone = ZoneOfMap(map)
            if zone then return zone end
            local details = C_Map.GetMapInfo(map)
            map = details and details.parentMapID ~= 0 and details.parentMapID or nil
        end
    end

    function R.Search(text, limit)
        Prepare()
        wipe(found)
        local num = 0
        for _, zone in ipairs(D.Zones) do
            local entry = foundIn[zone] or { zone = zone, ids = {} }
            foundIn[zone] = entry
            local ids = wipe(entry.ids)
            for _, npc in ipairs(zone.rares) do
                local name = lowered[npc]
                if not name then
                    name = D.Rares[npc][NAME]:lower()
                    lowered[npc] = name
                end
                if mine[npc] and name:find(text, 1, true) then
                    num = num + 1
                    if num <= limit then ids[#ids + 1] = npc end
                end
            end
            if #ids > 0 then found[#found + 1] = entry end
        end
        return found, num
    end

    function R.Spot(npc)
        local rare = D.Rares[npc]
        local spots = rare[SPOTS]
        if #spots == 0 then return end
        local place = MainMap(C_Map.GetBestMapForUnit("player")) == rare[MAP]
            and C_Map.GetPlayerMapPosition(rare[MAP], "player")
        if not place or Secret(place) then return rare[MAP], spots[1], spots[2] end
        local px, py = place:GetXY()
        local bx, by, bestD = NearestPoint(spots, px, py, spots[1], spots[2], nil)
        if rare[TRAIL] then
            bx, by = NearestPoint(rare[TRAIL], px, py, bx, by, bestD)
        end
        return rare[MAP], bx, by
    end

    function R.Spots(npc) return D.Rares[npc][SPOTS] end
    function R.Loot(npc) return D.Loot and D.Loot[npc] end

    function R.AddLoot(tooltip, npc)
        local loot = R.Loot(npc)
        if not loot then return end
        tooltip:AddLine(" ")
        tooltip:AddLine(CUI.L("Drops"), unpack(GOLD))
        for _, entry in ipairs(loot) do
            local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[entry[LOOT_QUALITY]]
                or { r = 1, g = 1, b = 1 }
            local iconTex = C_Item.GetItemIconByID(entry[LOOT_ID])
            local name = (iconTex and ("|T%s:14:14|t "):format(iconTex) or "")
                .. entry[LOOT_NAME]
                .. (entry[LOOT_NEW] == 1 and " " .. CUI.Kit.AccentHex() .. "(new in Forever)|r" or "")
                .. (R.Dropped(npc, entry[LOOT_ID]) and " |cff60d080(you got it)|r" or "")
            local chance = entry[LOOT_CHANCE]
            tooltip:AddDoubleLine(
                name,
                chance >= 1 and ("%d%%"):format(math.floor(chance + 0.5)) or ("%.1f%%"):format(chance),
                color.r,
                color.g,
                color.b,
                unpack(MUTED)
            )
        end
        if loot.more then tooltip:AddLine(CUI.Lf("And %d more", loot.more), unpack(MUTED)) end
    end

    function R.OnMap(mapID)
        Prepare()
        if not byMap then
            byMap = {}
            for npc, rare in pairs(D.Rares) do
                if mine[npc] and #rare[SPOTS] > 0 then
                    byMap[rare[MAP]] = byMap[rare[MAP]] or {}
                    table.insert(byMap[rare[MAP]], npc)
                end
            end
        end
        return byMap[MainMap(mapID)] or NONE
    end

    function R.Link(npc)
        local map, posX, posY = R.Spot(npc)
        if map then Link(R.Name(npc), map, posX, posY) end
    end

    -- Kills: a rare you targeted dying while yours, or a corpse you loot.
    local counted = {}
    local watching

    local function CountKill(guid)
        local npc = R.NpcOf(guid)
        if not npc or not R.Known(npc) or counted[guid] then return end
        counted[guid] = true
        local record = R.Record(npc)
        if record and record.guid == guid then return end
        R.AddKill(npc, guid)
    end

    local function StopWatching()
        watching = nil
        killEvents:UnregisterEvent("UNIT_HEALTH")
    end

    killEvents:SetScript("OnEvent", function(_, evt)
        if evt == "PLAYER_TARGET_CHANGED" then
            StopWatching()
            local guid = UnitGUID("target")
            local npc = R.NpcOf(guid)
            if not npc or not R.Known(npc) or counted[guid] then return end
            local dead, denied = UnitIsDead("target"), UnitIsTapDenied("target")
            if Secret(dead) or Secret(denied) then return end
            if dead then
                if not denied then CountKill(guid) end
                return
            end
            watching = guid
            killEvents:RegisterUnitEvent("UNIT_HEALTH", "target")
        elseif evt == "UNIT_HEALTH" then
            local guid = UnitGUID("target")
            if Secret(guid) or guid ~= watching then return end
            local dead, denied = UnitIsDead("target"), UnitIsTapDenied("target")
            if Secret(dead) or Secret(denied) or not dead then return end
            if not denied then CountKill(guid) end
            StopWatching()
        elseif evt == "LOOT_READY" then
            for slot = 1, GetNumLootItems() do
                local itemLink = GetLootSlotLink(slot)
                local itemID = type(itemLink) == "string"
                        and not Secret(itemLink)
                        and tonumber(itemLink:match("item:(%d+)"))
                    or nil
                local sources = { GetLootSourceInfo(slot) }
                for index = 1, #sources, 2 do
                    local guid = sources[index]
                    if not Secret(guid) then
                        CountKill(guid)
                        local npc = R.NpcOf(guid)
                        if itemID and npc and R.Known(npc) then R.AddDrop(npc, itemID) end
                    end
                end
            end
        end
    end)
end

-------------------------------------------------------------------------------
--  Rare Alerts: a card when a rare is near; left-click targets it
-------------------------------------------------------------------------------
local RareAlert = {}
local alertEvents = CreateFrame("Frame")
do
    local REALERT_AFTER = 300
    local RARE = { rare = true, rareelite = true }
    local W, H = 260, 64
    local rareCard, target
    local shownNpc, shownGuid
    local alerted = {}

    local function HideTargetButton()
        if target and target:IsShown() and not InCombatLockdown() then target:Hide() end
    end

    local function HideRareCard()
        if not rareCard then return end
        HideTargetButton()
        rareCard.fade:Stop()
        rareCard:Hide()
        shownNpc, shownGuid = nil, nil
        alertEvents:UnregisterEvent("UNIT_FLAGS")
    end
    RareAlert.Hide = HideRareCard

    local function BuildTargetButton()
        target = CreateFrame("Button", "CludesUIRareAlertTarget", UIParent, "SecureActionButtonTemplate")
        target:SetFrameStrata("DIALOG")
        target:RegisterForClicks("AnyUp", "AnyDown")
        target:SetAttribute("type1", "macro")
        target:SetScript("PostClick", function(_, button, down)
            if button == "RightButton" and not down then HideRareCard() end
        end)
        target:SetScript("OnEnter", function()
            GameTooltip:SetOwner(rareCard, "ANCHOR_TOP")
            GameTooltip:SetText(rareCard.name:GetText() or "Rare", 1, 1, 1)
            GameTooltip:AddLine(CUI.L("Left-click to target it. Right-click to close it."), unpack(ACCENT))
            GameTooltip:Show()
        end)
        target:SetScript("OnLeave", function()
            GameTooltip:Hide()
            HideTargetButton()
        end)
        target:SetScript("OnShow", function(self) self:RegisterEvent("PLAYER_REGEN_DISABLED") end)
        target:SetScript("OnHide", function(self) self:UnregisterEvent("PLAYER_REGEN_DISABLED") end)
        target:SetScript("OnEvent", target.Hide)
        target:Hide()
    end

    -- A secure button of its own over the card (never its child, so the card
    -- can still show and hide in combat), set and shown only out of combat.
    local function CoverCardButton()
        if InCombatLockdown() then return end
        local sighting = rareCard.seen
        local name = not rareCard.preview and sighting and sighting.name and sighting.name:gsub("%c", "") or nil
        local left = rareCard:GetLeft()
        if not (name and left) then return HideTargetButton() end
        if not target then BuildTargetButton() end
        local scale = rareCard:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local macro = Get("rareAlertSkull") and "/cleartarget\n/targetexact %s\n/tm !8" or "/targetexact %s"
        target:SetAttribute("macrotext1", macro:format(name))
        target:ClearAllPoints()
        target:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * scale, rareCard:GetBottom() * scale)
        target:SetSize(rareCard:GetWidth() * scale, rareCard:GetHeight() * scale)
        target:Show()
    end

    local function BuildRareCard()
        rareCard = CreateFrame("Button", "CludesUIRareAlert", UIParent)
        rareCard:SetSize(W, H)
        rareCard:SetFrameStrata("HIGH")
        rareCard:SetClampedToScreen(true)
        CUI.Kit.Panel(rareCard, 0.92)
        rareCard:RegisterForClicks("RightButtonUp")
        rareCard:SetScript("OnClick", function(_, button)
            if button == "RightButton" then HideRareCard() end
        end)
        rareCard:SetScript("OnEnter", function()
            CoverCardButton()
            GameTooltip:SetOwner(rareCard, "ANCHOR_TOP")
            GameTooltip:SetText(rareCard.name:GetText() or "Rare", 1, 1, 1)
            GameTooltip:AddLine(CUI.L("Right-click to close it."), unpack(ACCENT))
            GameTooltip:Show()
        end)
        rareCard:SetScript("OnLeave", function()
            if target and target:IsShown() and target:IsMouseOver() then return end
            GameTooltip:Hide()
            HideTargetButton()
        end)
        rareCard.model = CreateFrame("PlayerModel", nil, rareCard)
        rareCard.model:SetSize(H - 12, H - 12)
        rareCard.model:SetPoint("LEFT", 6, 0)
        rareCard.star = rareCard:CreateTexture(nil, "ARTWORK")
        rareCard.star:SetSize(32, 32)
        rareCard.star:SetPoint("CENTER", rareCard.model, "CENTER")
        rareCard.star:SetAtlas("VignetteKill")
        rareCard.name = rareCard:CreateFontString(nil, "OVERLAY")
        CUI.Kit.Font(rareCard.name, 14, "essentials")
        rareCard.name:SetPoint("TOPLEFT", rareCard.model, "TOPRIGHT", 8, -4)
        rareCard.name:SetPoint("RIGHT", -8, 0)
        rareCard.name:SetJustifyH("LEFT")
        rareCard.name:SetWordWrap(false)
        rareCard.detail = rareCard:CreateFontString(nil, "OVERLAY")
        CUI.Kit.Font(rareCard.detail, 11, "essentials")
        rareCard.detail:SetPoint("TOPLEFT", rareCard.name, "BOTTOMLEFT", 0, -4)
        rareCard.detail:SetPoint("RIGHT", -8, 0)
        rareCard.detail:SetJustifyH("LEFT")
        rareCard.detail:SetTextColor(unpack(MUTED))
        rareCard.fade = rareCard:CreateAnimationGroup()
        local fadeIn = rareCard.fade:CreateAnimation("Alpha")
        fadeIn:SetFromAlpha(0)
        fadeIn:SetToAlpha(1)
        fadeIn:SetDuration(0.3)
        fadeIn:SetOrder(1)
        rareCard.fadeOut = rareCard.fade:CreateAnimation("Alpha")
        rareCard.fadeOut:SetFromAlpha(1)
        rareCard.fadeOut:SetToAlpha(0)
        rareCard.fadeOut:SetDuration(0.3)
        rareCard.fadeOut:SetOrder(2)
        rareCard.fade:SetScript("OnFinished", HideRareCard)
        rareCard:Hide()
    end
    RareAlert.Frame = function(build)
        if build and not rareCard then BuildRareCard() end
        return rareCard
    end

    local function FillRareCard(sighting)
        local level = sighting.level and (sighting.level == -1 and "??" or tostring(sighting.level))
            or (sighting.npc and R.Known(sighting.npc) and R.LevelText(sighting.npc))
            or nil
        rareCard.name:SetText((sighting.name or "Rare") .. (sighting.elite and " |cffffb040Elite|r" or ""))
        local bits = {}
        if level then bits[#bits + 1] = "Level " .. level end
        local record = sighting.npc and R.Known(sighting.npc) and R.Record(sighting.npc)
        if record then
            bits[#bits + 1] = record.n > 1 and CUI.Lf("Killed %d times", record.n) or "Killed before"
        end
        if sighting.tapped then bits[#bits + 1] = "|cffff6060Tapped by someone else|r" end
        if sighting.map then
            bits[#bits + 1] = ("%s %.1f, %.1f"):format(ZoneLabel(sighting.map), sighting.x or 0, sighting.y or 0)
        end
        rareCard.detail:SetText(table.concat(bits, "  "))
    end

    local function ShowRareCard(sighting, quiet)
        if not rareCard then BuildRareCard() end
        if not CUI._unlockActive then F.Place(rareCard) end
        shownNpc, shownGuid = not quiet and sighting.npc or nil, not quiet and sighting.guid or nil
        rareCard.preview = quiet == true
        rareCard.seen = sighting
        rareCard.model:ClearModel()
        local hasModel = false
        if sighting.unit and UnitExists(sighting.unit) then
            rareCard.model:SetUnit(sighting.unit)
            hasModel = true
        elseif sighting.npc then
            rareCard.model:SetCreature(sighting.npc)
            hasModel = true
        end
        rareCard.model:SetShown(hasModel)
        if hasModel then rareCard.model:SetPortraitZoom(1) end
        rareCard.star:SetShown(not hasModel)
        FillRareCard(sighting)
        rareCard.fade:Stop()
        rareCard:SetAlpha(1)
        rareCard:Show()
        if target and target:IsShown() then CoverCardButton() end
        if not quiet then
            alertEvents:RegisterEvent("UNIT_FLAGS")
            rareCard.fadeOut:SetStartDelay(Get("rareAlertTime"))
            rareCard.fade:Play()
            if Get("rareSound") then PlaySoundFile(598196, "Master") end
            if FlashClientIcon then FlashClientIcon() end
        end
    end
    RareAlert.Show = ShowRareCard

    local function AlertDue(key, npc)
        if alerted[key] and GetTime() - alerted[key] < REALERT_AFTER then return false end
        return not (npc and R.Known(npc) and R.Killed(npc) and not Get("rareAlertKilled"))
    end

    local function AlertRare(key, sighting)
        if not AlertDue(key, sighting.npc) then return end
        alerted[key] = GetTime()
        ShowRareCard(sighting)
    end

    local function CheckTapped(unit)
        local denied = UnitIsTapDenied(unit)
        if Secret(denied) or not rareCard then return end
        local sighting = rareCard.seen
        if (sighting.tapped == true) == (denied == true) then return end
        sighting.tapped = denied or nil
        FillRareCard(sighting)
    end

    local function Check(unit)
        if not UnitExists(unit) then return end
        local kind = UnitClassification(unit)
        if Secret(kind) or not RARE[kind] then return end
        local guid = UnitGUID(unit)
        if Secret(guid) or not guid then return end
        local npc = R.NpcOf(guid)
        local dead, hostile = UnitIsDead(unit), UnitCanAttack("player", unit)
        if not npc or Secret(dead) or Secret(hostile) or dead or not hostile then return end
        if npc == shownNpc then
            shownGuid = shownGuid or guid
            if guid == shownGuid then CheckTapped(unit) end
        end
        local name, level = UnitName(unit), UnitLevel(unit)
        if Secret(name) then return end
        if Secret(level) then level = nil end
        if not AlertDue(npc, npc) then return end
        local denied = UnitIsTapDenied(unit)
        AlertRare(npc, {
            name = name,
            level = level,
            npc = npc,
            guid = guid,
            unit = unit,
            elite = kind == "rareelite",
            tapped = not Secret(denied) and denied or nil,
        })
    end

    local function CheckVignette(vignetteGUID)
        local details = C_VignetteInfo.GetVignetteInfo(vignetteGUID)
        if not details or Secret(details.objectGUID) or Secret(details.name) then return end
        local npc = R.NpcOf(details.objectGUID)
        local atlas = type(details.atlasName) == "string"
                and not Secret(details.atlasName)
                and details.atlasName
            or ""
        if not npc or not (R.Known(npc) or atlas:find("Kill")) then return end
        if R.Known(npc) and not R.Mine(npc) then return end
        local known = R.Known(npc)
        local map = C_Map.GetBestMapForUnit("player")
        local place = map
            and C_VignetteInfo.GetVignettePosition
            and C_VignetteInfo.GetVignettePosition(vignetteGUID, map)
        local posX, posY
        if place and not Secret(place) then
            posX, posY = place:GetXY()
        end
        AlertRare(npc, {
            name = details.name or (known and R.Name(npc)) or "Rare",
            npc = npc,
            map = posX and map or nil,
            x = posX and posX * 100,
            y = posY and posY * 100,
        })
    end

    alertEvents:SetScript("OnEvent", function(_, evt, unit, onMinimap)
        -- Unit and nameplate events can hand the token back as a secret
        -- value, which Unit* refuse.
        if (evt == "UNIT_FLAGS" or evt == "NAME_PLATE_UNIT_ADDED") and Secret(unit) then return end
        if evt == "UNIT_FLAGS" then
            if not shownGuid then return end
            local guid = UnitGUID(unit)
            if Secret(guid) or guid ~= shownGuid then return end
            local dead = UnitIsDead(unit)
            if not Secret(dead) and not dead then CheckTapped(unit) end
        elseif evt == "NAME_PLATE_UNIT_ADDED" then
            Check(unit)
        elseif evt == "PLAYER_TARGET_CHANGED" then
            Check("target")
        elseif evt == "UPDATE_MOUSEOVER_UNIT" then
            Check("mouseover")
        elseif evt == "VIGNETTE_MINIMAP_UPDATED" then
            if onMinimap and not Secret(unit) then CheckVignette(unit) end
        end
    end)

    R.OnChange(function(npc)
        if shownNpc and npc == shownNpc and R.Killed(npc) then HideRareCard() end
    end)

    function RareAlert.Apply()
        alertEvents:UnregisterAllEvents()
        if not (On() and Get("rareAlert")) then return HideRareCard() end
        alertEvents:RegisterEvent("NAME_PLATE_UNIT_ADDED")
        alertEvents:RegisterEvent("PLAYER_TARGET_CHANGED")
        alertEvents:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
        if C_VignetteInfo and C_VignetteInfo.GetVignetteInfo then
            alertEvents:RegisterEvent("VIGNETTE_MINIMAP_UPDATED")
        end
        if shownNpc then alertEvents:RegisterEvent("UNIT_FLAGS") end
    end

    function RareAlert.Test()
        local guid = UnitGUID("target")
        if guid and not Secret(guid) and UnitExists("target") then
            ShowRareCard({
                name = UnitName("target"),
                level = UnitLevel("target"),
                npc = R.NpcOf(guid),
                guid = guid,
                unit = "target",
            })
        else
            ShowRareCard({ name = "Mist Howler", level = 22, npc = 10644 })
        end
    end

    function RareAlert.Preview(enabled)
        if enabled then
            ShowRareCard({ name = "Mist Howler", level = 22, npc = 10644 }, true)
        elseif rareCard and rareCard.preview then
            HideRareCard()
        end
    end
end

-------------------------------------------------------------------------------
--  Map pins: a ! at each giver with a quest for you, a star at each rare
-------------------------------------------------------------------------------
local provider, layer, waiter
local added = false
local mapPins, mapPinsUsed = {}, 0

local function MapPinsWanted() return On() and (Get("questPins") or Get("rarePins")) end

local function Anchor(p)
    local canvas = layer:GetParent()
    local wid, hgt = canvas:GetSize()
    local cs = canvas:GetScale()
    p:SetScale(1 / cs)
    p:ClearAllPoints()
    p:SetPoint("CENTER", canvas, "TOPLEFT", p.x * wid * cs, -p.y * hgt * cs)
end

local function ClearMapPins()
    for index = 1, mapPinsUsed do
        mapPins[index]:Hide()
    end
    mapPinsUsed = 0
end

local function CreateMapPin()
    local p = CreateFrame("Button", nil, layer)
    p:RegisterForClicks("LeftButtonUp")
    p.icon = p:CreateTexture(nil, "ARTWORK")
    p.icon:SetAllPoints()
    p:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        self.tip(GameTooltip)
        GameTooltip:AddLine(CUI.L("Click to link its map pin in chat."), unpack(MUTED))
        GameTooltip:Show()
    end)
    p:SetScript("OnLeave", function() GameTooltip:Hide() end)
    p:SetScript("OnClick", function(self)
        if self.onClick then self.onClick() end
    end)
    if not InCombatLockdown() then p:SetPassThroughButtons("RightButton") end
    return p
end

local function AddMapPin(posX, posY, size, fillTip, onClick)
    mapPinsUsed = mapPinsUsed + 1
    local p = mapPins[mapPinsUsed] or CreateMapPin()
    mapPins[mapPinsUsed] = p
    p:SetSize(size, size)
    p.x, p.y = posX / 100, posY / 100
    p.icon:SetVertexColor(1, 1, 1)
    p.icon:SetDesaturated(false)
    p.tip, p.onClick = fillTip, onClick
    Anchor(p)
    p:Show()
    return p
end

local STATE_WORDS = {
    done = "Done",
    log = "In your quest log",
    open = "Open",
    low = "Needs level %d",
    later = "Needs an earlier quest",
    closed = "Not offered any more",
    skill = "Needs a profession",
    rep = "Needs reputation",
    held = "Not offered yet",
}

local function StateLabel(questID, status)
    local words = STATE_WORDS[status] or status
    if status == "low" then words = words:format(Q.RequiredLevel(questID)) end
    return words
end

local function QuestTooltip(questID)
    return function(tooltip)
        local color = GetQuestDifficultyColor(Q.Level(questID))
        tooltip:SetText(Q.Name(questID), color.r, color.g, color.b)
        local bits = { CUI.Lf("Level %d", Q.Level(questID)) }
        if Q.Dungeon(questID) then bits[#bits + 1] = Q.Battleground(questID) and "Battleground" or "Dungeon" end
        if Q.Repeatable(questID) then bits[#bits + 1] = "Repeatable" end
        tooltip:AddLine(table.concat(bits, ", "), unpack(MUTED))
        if Q.Giver(questID) then tooltip:AddLine(Q.Giver(questID), 1, 1, 1) end
        local status = Q.State(questID)
        tooltip:AddLine(StateLabel(questID, status), unpack(status == "open" and GOLD or MUTED))
        if status == "later" then
            for _, before in ipairs(Q.Blocking(questID)) do
                tooltip:AddLine(CUI.Lf("Requires: %s", Q.Title(before) or CUI.Lf("Quest %s", before)), 1, 0.5, 0.5, true)
            end
        end
        local step, steps = Q.ChainStep(questID)
        if step then
            tooltip:AddLine(CUI.Lf("Step %d of %d in %s", step, steps, Q.Chain(questID).name), unpack(ACCENT))
        end
    end
end

local function RareTooltip(npc)
    return function(tooltip)
        tooltip:SetText(R.Name(npc) .. (R.Elite(npc) and " |cffffb040Elite|r" or ""), 1, 1, 1)
        tooltip:AddLine(CUI.Lf("Level %s", R.LevelText(npc)), unpack(MUTED))
        local record = R.Record(npc)
        if record then
            tooltip:AddLine(
                record.n > 1 and CUI.Lf("Killed %d times", record.n) or "Killed",
                0.38,
                0.85,
                0.5
            )
        end
        R.AddLoot(tooltip, npc)
    end
end

local function DrawMapPins()
    CUI.Kit.SyncAccent(ACCENT)
    ClearMapPins()
    if not MapPinsWanted() then return end
    local mapID = WorldMapFrame:GetMapID()
    if not mapID then return end
    local size = Get("pinSize")
    if Get("questPins") then
        Q.Refresh()
        for _, giver in ipairs(Q.Givers(mapID, Get("pinGrey"), Get("chainsOnly"))) do
            local quests = giver.quests
            local p = AddMapPin(giver.x, giver.y, size * 0.8, function(tooltip)
                for index, questID in ipairs(quests) do
                    if index > 1 then tooltip:AddLine(" ") end
                    if index == 1 then
                        QuestTooltip(questID)(tooltip)
                    else
                        local color = GetQuestDifficultyColor(Q.Level(questID))
                        tooltip:AddLine(
                            Q.Name(questID) .. Grey(("  (%d)"):format(Q.Level(questID))),
                            color.r,
                            color.g,
                            color.b
                        )
                    end
                end
            end, function() Q.Link(quests[1]) end)
            local atlas = giver.repeatable and "QuestDaily" or giver.grey and "TrivialQuests" or "QuestNormal"
            if not (C_Texture.GetAtlasInfo(atlas) and p.icon:SetAtlas(atlas)) then
                p.icon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
            end
            if giver.dungeon and not giver.repeatable then p.icon:SetVertexColor(0.4, 1, 0.4) end
        end
    end
    if Get("rarePins") then
        for _, npc in ipairs(R.OnMap(mapID)) do
            if Get("rarePinsKilled") or not R.Killed(npc) then
                local spots = R.Spots(npc)
                local p = AddMapPin(spots[1], spots[2], size, RareTooltip(npc), function() R.Link(npc) end)
                if not (C_Texture.GetAtlasInfo("VignetteKill") and p.icon:SetAtlas("VignetteKill")) then
                    p.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
                end
                p.icon:SetDesaturated(R.Killed(npc))
            end
        end
    end
end

local function RescaleMapPins()
    for index = 1, mapPinsUsed do
        Anchor(mapPins[index])
    end
end

local function ApplyMapPins()
    if not MapPinsWanted() then
        if added then
            WorldMapFrame:RemoveDataProvider(provider)
            added = false
        end
        if layer then ClearMapPins() end
        return
    end
    if not provider then
        if not C_AddOns.IsAddOnLoaded("Blizzard_WorldMap") then
            if not waiter then
                waiter = CreateFrame("Frame")
                waiter:SetScript("OnEvent", function(self, _, name)
                    if name ~= "Blizzard_WorldMap" then return end
                    self:UnregisterEvent("ADDON_LOADED")
                    ApplyMapPins()
                end)
            end
            waiter:RegisterEvent("ADDON_LOADED")
            return
        end
        layer = CreateFrame("Frame", nil, WorldMapFrame.ScrollContainer.Child)
        layer:SetAllPoints()
        layer:SetFrameLevel(
            WorldMapFrame:GetPinFrameLevelsManager():GetValidFrameLevel("PIN_FRAME_LEVEL_AREA_POI")
        )
        provider = CreateFromMixins(MapCanvasDataProviderMixin)
        provider.OnMapChanged = DrawMapPins
        provider.RefreshAllData = DrawMapPins
        provider.RemoveAllData = ClearMapPins
        provider.OnCanvasScaleChanged = RescaleMapPins
    end
    if not added then
        WorldMapFrame:AddDataProvider(provider)
        added = true
    end
    if WorldMapFrame:IsShown() then DrawMapPins() end
end

-------------------------------------------------------------------------------
--  The Quest List and Rares tabs
-------------------------------------------------------------------------------
local questZone, rareZone, questSearch, rareSearch = nil, nil, "", ""
local tools = {}
local SEARCH_LIMIT = 200
local STATE_COLOR = { done = MUTED, log = GOLD, open = { 1, 1, 1 }, low = { 1, 0.5, 0.25 } }

local function ShowZoneMenu(owner, zones, progress, choose)
    CUI.Kit.ContextMenu(owner, function(_, root)
        root:CreateButton("Your zone", function() choose(nil) end)
        root:CreateButton("All zones", function() choose(false) end)
        for _, part in ipairs({ { 0, "Eastern Kingdoms" }, { 1, "Kalimdor" } }) do
            local continent, label = part[1], part[2]
            local sub = root:CreateButton(label)
            for _, zone in ipairs(zones) do
                if zone.continent == continent then
                    local num, sum = progress(zone)
                    sub:CreateButton(("%s  %d/%d"):format(zone.name, num, sum), function() choose(zone) end)
                end
            end
        end
        local other = root:CreateButton("Other")
        for _, zone in ipairs(zones) do
            if zone.continent ~= 0 and zone.continent ~= 1 then
                local num, sum = progress(zone)
                other:CreateButton(("%s  %d/%d"):format(zone.name, num, sum), function() choose(zone) end)
            end
        end
    end)
end

local function Tools(toolbar, key, onZone, onSearch, extra)
    local tbl = tools[key]
    if not tbl then
        tbl = {}
        tbl.zone = CUI.Kit.Button(toolbar, "", 90, 22, nil, { key = "essentials" })
        tbl.zone:SetSize(200, 22)
        tbl.zone:SetPoint("LEFT", toolbar, "LEFT", 0, 0)
        tbl.zone:SetScript("OnClick", function(self) onZone(self) end)
        tbl.search = CUI.Kit.Input(toolbar, 160, 22, "Search", "essentials")
        tbl.search:SetPoint("LEFT", tbl.zone, "RIGHT", 10, 0)
        tbl.search:HookScript("OnTextChanged", function(self, user)
            if user then onSearch(self:GetText()) end
        end)
        tbl.check = CUI.Kit.Check(
            toolbar,
            "",
            function(self) extra.set(self:GetChecked()) end,
            "essentials"
        )
        tbl.check:SetPoint("LEFT", tbl.search, "RIGHT", 12, 0)
        tools[key] = tbl
    end
    tbl.zone:Show()
    tbl.search:Show()
    tbl.check:Show()
    tbl.check:SetLabel(extra.label)
    tbl.check:SetChecked(extra.get())
    return tbl
end

local function MatchLine(count, one, many)
    local line = count == 1 and CUI.Lf("1 %s matches", one) or ("%d %s match"):format(count, many)
    if count > SEARCH_LIMIT then line = line .. CUI.Lf(", showing the first %d", SEARCH_LIMIT) end
    return line
end

local function AddQuestRow(rows, questID, indent)
    local status = Q.State(questID)
    local color = GetQuestDifficultyColor(Q.Level(questID))
    local name = CUI.Lf("|cff%02x%02x%02x[%d]|r %s", 
        color.r * 255,
        color.g * 255,
        color.b * 255,
        Q.Level(questID),
        Q.Name(questID)
    )
    if status == "done" then
        name = CHECK .. " " .. Grey(("[%d] %s"):format(Q.Level(questID), Q.Name(questID)))
    end
    local sub
    if status == "later" then
        local nameList = {}
        for index, before in ipairs(Q.Blocking(questID)) do
            if index > 3 then
                nameList[#nameList + 1] = "..."
                break
            end
            nameList[#nameList + 1] = Q.Title(before) or ("quest " .. before)
        end
        sub = "Requires: " .. table.concat(nameList, ", ")
    elseif Q.Giver(questID) and status ~= "done" then
        sub = Q.Giver(questID)
    end
    rows:Line(name .. (sub and ("\n" .. Grey(sub)) or ""), {
        indent = indent,
        right = status ~= "done" and StateLabel(questID, status) or nil,
        rightColour = STATE_COLOR[status] or MUTED,
        tip = QuestTooltip(questID),
        onClick = function() Q.Link(questID) end,
    })
end

local function DrawZoneQuests(rows, zone)
    local num, sum, low, high = Q.ZoneProgress(zone)
    rows:Line(
        ("%s  %s"):format(
            zone.name,
            Grey(("%d of %d done%s"):format(num, sum, low and CUI.Lf("  levels %d-%d", low, high) or ""))
        ),
        { size = 15, colour = ACCENT }
    )
    local chains, singles = Q.ZoneLists(zone)
    local hide = Get("hideDone")
    if #chains > 0 then
        rows:Gap(4)
        rows:Line(CUI.L("Chains"), { size = 13, colour = GOLD })
        for _, chain in ipairs(chains) do
            local at, steps = Q.ChainAt(chain)
            if not (hide and at > steps) then
                rows:Line(
                    ("%s  %s"):format(
                        chain.name,
                        Grey(at > steps and "done" or CUI.Lf("step %d of %d", at, steps))
                    ),
                    { indent = 4, colour = at > steps and MUTED or { 1, 1, 1 } }
                )
                for index, step in ipairs(chain.steps) do
                    if not (hide and Q.StepDone(step)) and (index >= at - 1 or not hide) then
                        for _, questID in ipairs(step) do
                            AddQuestRow(rows, questID, 18)
                        end
                    end
                end
            end
        end
    end
    local headed = false
    for _, questID in ipairs(singles) do
        local status = Q.State(questID)
        if not (hide and status == "done") then
            if not headed then
                rows:Gap(4)
                rows:Line(CUI.L("Quests"), { size = 13, colour = GOLD })
                headed = true
            end
            AddQuestRow(rows, questID, 4)
        end
    end
end

local function DrawQuestList(rows, toolbar)
    CUI.Kit.SyncAccent(ACCENT)
    Q.Refresh()
    local tbl = Tools(toolbar, "quests", function(self)
        ShowZoneMenu(self, Q.Zones(), Q.ZoneProgress, function(zone)
            questZone = zone
            module.DiscoveryRedraw()
        end)
    end, function(text)
        questSearch = text
        module.DiscoveryRedraw()
    end, {
        label = "Hide Done",
        get = function() return Get("hideDone") end,
        set = function(val)
            F.Cfg().hideDone = val and true or false
            module.DiscoveryRedraw()
        end,
    })
    local num, sum = Q.Progress()
    local search = questSearch:lower()
    if #search >= 2 then
        tbl.zone:SetText(CUI.L("Search results"))
        local found, count = Q.Search(search, SEARCH_LIMIT)
        rows:Line(MatchLine(count, "quest", "quests"), { colour = MUTED })
        for _, entry in ipairs(found) do
            rows:Gap(4)
            rows:Line(entry.zone.name, { size = 13, colour = GOLD })
            for _, questID in ipairs(entry.ids) do
                AddQuestRow(rows, questID, 4)
            end
        end
        return
    end
    if questZone == false then
        tbl.zone:SetText(CUI.L("All zones"))
        rows:Line(
            CUI.Lf("Quest List  %s", Grey(("%d of %d done"):format(num, sum))),
            { size = 16, colour = ACCENT }
        )
        for _, zone in ipairs(Q.Zones()) do
            local zn, zt, low, high = Q.ZoneProgress(zone)
            if zt > 0 then
                rows:Line(zone.name, {
                    right = ("%d / %d%s"):format(zn, zt, low and ("   %d-%d"):format(low, high) or ""),
                    rightColour = zn == zt and { 0.38, 0.85, 0.5 } or MUTED,
                    onClick = function()
                        questZone = zone
                        module.DiscoveryRedraw()
                    end,
                })
            end
        end
        return
    end
    local zone = questZone or Q.CurrentZone()
    if not zone then
        tbl.zone:SetText(CUI.L("Pick a zone"))
        rows:Line(CUI.L("This place has no quests in the list. Pick a zone above."), { colour = MUTED })
        return
    end
    tbl.zone:SetText(zone.name)
    DrawZoneQuests(rows, zone)
end

local function AddRareRow(rows, npc)
    local killed = R.Killed(npc)
    local name = (killed and (CHECK .. " ") or "")
        .. R.Name(npc)
        .. (R.Elite(npc) and " |cffffb040Elite|r" or "")
    rows:Line(killed and Grey(name) or name, {
        indent = 4,
        right = "Level " .. R.LevelText(npc),
        tip = RareTooltip(npc),
        onClick = function()
            if IsShiftKeyDown() then
                local record = R.Record(npc)
                if not record then
                    R.SetKilled(npc, true)
                elseif record.n == 0 then
                    R.SetKilled(npc, false)
                end
                module.DiscoveryRedraw()
            else
                R.Link(npc)
            end
        end,
    })
end

local function DrawRareList(rows, toolbar)
    CUI.Kit.SyncAccent(ACCENT)
    local tbl = Tools(toolbar, "rares", function(self)
        ShowZoneMenu(self, R.Zones(), R.ZoneProgress, function(zone)
            rareZone = zone
            module.DiscoveryRedraw()
        end)
    end, function(text)
        rareSearch = text
        module.DiscoveryRedraw()
    end, {
        label = "Hide Killed",
        get = function() return Get("rareHideKilled") end,
        set = function(val)
            F.Cfg().rareHideKilled = val and true or false
            module.DiscoveryRedraw()
        end,
    })
    local search = rareSearch:lower()
    local hide = Get("rareHideKilled")
    if #search >= 2 then
        tbl.zone:SetText(CUI.L("Search results"))
        local found, count = R.Search(search, SEARCH_LIMIT)
        rows:Line(MatchLine(count, "rare", "rares"), { colour = MUTED })
        for _, entry in ipairs(found) do
            rows:Gap(4)
            rows:Line(entry.zone.name, { size = 13, colour = GOLD })
            for _, npc in ipairs(entry.ids) do
                AddRareRow(rows, npc)
            end
        end
        return
    end
    local num, sum = R.Progress()
    if rareZone == false then
        tbl.zone:SetText(CUI.L("All zones"))
        rows:Line(
            CUI.Lf("Rares  %s", Grey(("%d of %d killed"):format(num, sum))),
            { size = 16, colour = ACCENT }
        )
        for _, zone in ipairs(R.Zones()) do
            local zn, zt, low, high = R.ZoneProgress(zone)
            if zt > 0 then
                rows:Line(zone.name, {
                    right = ("%d / %d%s"):format(zn, zt, low and ("   %d-%d"):format(low, high) or ""),
                    rightColour = zn == zt and { 0.38, 0.85, 0.5 } or MUTED,
                    onClick = function()
                        rareZone = zone
                        module.DiscoveryRedraw()
                    end,
                })
            end
        end
        return
    end
    local zone = rareZone or R.CurrentZone()
    if not zone then
        tbl.zone:SetText(CUI.L("Pick a zone"))
        rows:Line(CUI.L("This place has no rares in the list. Pick a zone above."), { colour = MUTED })
        return
    end
    tbl.zone:SetText(zone.name)
    local zn, zt = R.ZoneProgress(zone)
    rows:Line(
        ("%s  %s"):format(zone.name, Grey(("%d of %d killed"):format(zn, zt))),
        { size = 15, colour = ACCENT }
    )
    rows:Line(
        "Kills count from when Discovery is on. Shift-click a rare you killed before to tick it off.",
        { colour = MUTED }
    )
    rows:Gap(4)
    for _, npc in ipairs(R.ZoneList(zone)) do
        if not (hide and R.Killed(npc)) then AddRareRow(rows, npc) end
    end
end

module.DiscoveryAddTab({ key = "quests", label = "Quest List", order = 40, draw = DrawQuestList })
module.DiscoveryAddTab({ key = "rares", label = "Rares", order = 50, draw = DrawRareList })

R.OnChange(function() module.DiscoveryRedraw() end)

-------------------------------------------------------------------------------
--  Events and apply
-------------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
eventFrame:SetScript("OnEvent", function()
    if added and WorldMapFrame:IsShown() then DrawMapPins() end
    module.DiscoveryRedraw()
end)

function module.QuestListApply()
    giverEvents:UnregisterAllEvents()
    killEvents:UnregisterAllEvents()
    eventFrame:UnregisterAllEvents()
    if On() then
        for _, event in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_TURNED_IN" }) do
            giverEvents:RegisterEvent(event)
        end
        killEvents:RegisterEvent("PLAYER_TARGET_CHANGED")
        killEvents:RegisterEvent("LOOT_READY")
        for _, event in ipairs({
            "QUEST_ACCEPTED",
            "QUEST_TURNED_IN",
            "QUEST_REMOVED",
            "PLAYER_LEVEL_UP",
            "SKILL_LINES_CHANGED",
        }) do
            pcall(eventFrame.RegisterEvent, eventFrame, event)
        end
    end
    ApplyMapPins()
    RareAlert.Apply()
end

CUI._QuestList = {
    Get = Get,
    Cfg = F.Cfg,
    -- A quest's level from the quest data (nil when it is not in it).
    QuestLevel = function(questID)
        local quest = questID and LoadQuestData().Quests[questID]
        return quest and quest[2] or nil
    end,
    -- The quests that close this one once done (one of a pick-one set, or
    -- listed as closing it): it can no longer be taken after any of them.
    Closers = function(questID)
        local D = LoadQuestData()
        local out = {}
        for _, other in ipairs(D.ClosedBy and D.ClosedBy[questID] or {}) do
            out[#out + 1] = other
        end
        for _, set in ipairs(D.Exclusive or {}) do
            for _, id in ipairs(set) do
                if id == questID then
                    for _, other in ipairs(set) do
                        if other ~= questID then out[#out + 1] = other end
                    end
                    break
                end
            end
        end
        return out
    end,
    Apply = function() module.QuestListApply() end,
    TestAlert = RareAlert.Test,
}

F.Start(function() end, {
    key = "CUI_RareAlert",
    label = "Rare Alert",
    order = 757,
    shown = function() return On() and Get("rareAlert") end,
    frame = function(build)
        local rareCard = RareAlert.Frame(build)
        if build and CUI._unlockActive then RareAlert.Preview(true) end
        return rareCard
    end,
    size = function() return 260, 64 end,
    noAnchorTarget = true,
    noSizeMatchTarget = true,
})
