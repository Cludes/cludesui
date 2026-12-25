if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_Journal.lua  (WoW Forever only)
--  Dungeon Journal: every WoW Forever dungeon and raid, its bosses in kill
--  order (rares, chests and trash too), what each drops and how often, a tip
--  for each boss, and the dungeon's quests with what you have done.
--    /cjournal          opens it, on the dungeon you are in, else one for your
--                       level.
--    An item            hover for its tooltip, Shift-click to link it,
--                       Alt+Shift-click to add it to your BiS list. Your BiS
--                       items have a star; ones you own say so.
--    A quest            ticked when handed in, marked while in your log; only
--                       your side's quests are listed.
--    The map            each floor's art with a pin per boss (hover for it)
--                       and the entrance.
--  The data (bosses, loot, chances, tips, quests) is in JournalData.lua;
--  this file is the window around it.
--    The map key        inside a dungeon with a map, your world map key opens
--                       the Journal on it (Map Key, below; on by default).
-------------------------------------------------------------------------------
local THIS_ADDON, module = ...

local J = { dungeons = {}, byKey = {} }
module.Journal = J

J.factions = {}

--- Called by JournalData.lua for each faction (reputation and PvP).
function J.AddFaction(key, faction)
    faction.key, faction.faction = key, true
    J.factions[#J.factions + 1] = faction
end

--- Called by JournalData.lua for each dungeon.
function J.AddDungeon(key, dungeon)
    dungeon.key = key
    J.dungeons[#J.dungeons + 1] = dungeon
    J.byKey[key] = dungeon
end

local QUEST_ID, QUEST_NAME, QUEST_LEVEL, QUEST_SIDE, QUEST_SHARE, QUEST_WHERE = 1, 2, 3, 4, 5, 6
local NOTYET_NAME, NOTYET_ICON = 7, 6


-- Quest lists and levels, matched to dungeons by instance map or name.
local prepared
local function Prepare()
    if prepared then return end
    prepared = true
    local byMap, byName = {}, {}
    for _, q in ipairs(J.QuestData or {}) do
        if q.map then byMap[q.map] = q end
        byName[q.name] = q
    end
    for _, dungeon in ipairs(J.dungeons) do
        dungeon.questInfo = (dungeon.instance and byMap[dungeon.instance]) or byName[dungeon.name]
        dungeon.levels = dungeon.questInfo and dungeon.questInfo.levels
    end
    table.sort(J.dungeons, function(a, b)
        local la, lb = a.levels and a.levels[1] or 99, b.levels and b.levels[1] or 99
        if la ~= lb then return la < lb end
        return a.name < b.name
    end)
end
J.Prepare = Prepare

local function LevelText(dungeon)
    local lv = dungeon.levels
    if not lv then return "" end
    local range = lv[1] == lv[2] and tostring(lv[1]) or (lv[1] .. "-" .. lv[2])
    local mine = UnitLevel("player")
    local at = mine < lv[1] and lv[1] or (mine > lv[2] and lv[2] or mine)
    local color = GetQuestDifficultyColor and GetQuestDifficultyColor(at)
    if color then
        return ("|cff%02x%02x%02x%s|r"):format(color.r * 255, color.g * 255, color.b * 255, range)
    end
    return range
end

--- The dungeon you are in, else the first one for your level.
local function Suggested()
    Prepare()
    local inside, kind = IsInInstance()
    if inside and (kind == "party" or kind == "raid") then
        local name, _, _, _, _, _, _, id = GetInstanceInfo()
        for _, dungeon in ipairs(J.dungeons) do
            if dungeon.instance == id or dungeon.name == name then return dungeon end
        end
    end
    local level = UnitLevel("player")
    for _, dungeon in ipairs(J.dungeons) do
        if dungeon.levels and level >= dungeon.levels[1] and level <= dungeon.levels[2] then
            return dungeon
        end
    end
    return J.dungeons[1]
end

-------------------------------------------------------------------------------
--  Window
-------------------------------------------------------------------------------
local W, H, LIST_W = 820, 560, 220
local win, list, scroll, content
local listButtons, pool, used = {}, {}, 0
local current
local Show

-- Route: the entrance's map pin link in chat. Clicking it places the pin
-- (CludesUI never places the pin itself: taint), and Journeys plans the way
-- there and points each step. The button shows only while Journeys is on.
local function JourneysOn() return CUI._Journeys ~= nil and CUI._Journeys.Get("enabled") == true end
local function CanRoute(dungeon)
    local door = dungeon and not dungeon.faction and dungeon.entrance
    return door ~= nil and C_Map.CanSetUserWaypointOnMap(door.map) == true
end
local function RouteTo(dungeon)
    local prefix = "|cff4cc9f0" .. CUI.L("Dungeon Journal:") .. "|r "
    if not CanRoute(dungeon) then
        CUI.Print(prefix .. CUI.L("No entrance is recorded for this dungeon."))
        return
    end
    local door = dungeon.entrance
    local mapInfo = C_Map.GetMapInfo(door.map)
    local link = ("|cffffff00|Hworldmap:%d:%d:%d|h[%s]|h|r"):format(
        door.map, math.floor(door.x * 100 + 0.5), math.floor(door.y * 100 + 0.5), MAP_PIN_HYPERLINK)
    CUI.Print(prefix .. CUI.Lf("%1$s %2$s entrance, %3$s %4$s. Click the link to place the pin, and Journeys plans the way there.",
        link, dungeon.name, mapInfo and mapInfo.name or "?", ("%.1f, %.1f"):format(door.x, door.y)))
end

local function Text(parent, size, color)
    local fontString = parent:CreateFontString(nil, "OVERLAY")
    CUI.Kit.Font(fontString, size, "essentials")
    fontString:SetJustifyH("LEFT")
    if color then fontString:SetTextColor(unpack(color)) end
    return fontString
end

local function Build()
    if win then return end
    win = CreateFrame("Frame", "CludesUIJournal", UIParent)
    win:SetSize(W, H)
    win:SetPoint("CENTER", 0, 30)
    CUI.Kit.Panel(win, 0.96)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win:SetFrameStrata("HIGH")
    win:SetClampedToScreen(true)
    CUI.Kit.Header(win, CUI.L("Dungeon Journal"), function() win:Hide() end, { key = "essentials" })
    win.route = CUI.Kit.Button(win, CUI.L("Route"), 60, 18, function() RouteTo(current) end, {
        key = "essentials",
        tip = CUI.L("Links the entrance's map pin in chat. Click the link to place the pin, and Journeys plans the way there."),
    })
    win.route:SetPoint("TOPRIGHT", -28, -4)

    -- Dungeon list
    list = (CUI.Kit.Scroll(win))
    list:SetPoint("TOPLEFT", 8, -32)
    list:SetSize(LIST_W - 24, H - 42)
    local lc = CreateFrame("Frame", nil, list)
    lc:SetSize(LIST_W - 24, 10)
    list:SetScrollChild(lc)
    list.child = lc

    -- Detail
    scroll = (CUI.Kit.Scroll(win))
    scroll:SetPoint("TOPLEFT", LIST_W + 4, -32)
    scroll:SetSize(W - LIST_W - 36, H - 42)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(W - LIST_W - 36, 10)
    scroll:SetScrollChild(content)

    win:Hide()
    tinsert(UISpecialFrames, "CludesUIJournal")
end

local function FillList()
    Prepare()
    local y = 0
    -- Dungeons, then a Reputation heading and the factions (sorted by name).
    local entries = {}
    for _, entry in ipairs(J.dungeons) do
        entries[#entries + 1] = entry
    end
    if #J.factions > 0 then
        table.sort(J.factions, function(a, b) return a.name < b.name end)
        entries[#entries + 1] = { heading = "Reputation" }
        for _, faction in ipairs(J.factions) do
            entries[#entries + 1] = faction
        end
    end
    for i, entry in ipairs(entries) do
        local button = listButtons[i]
        if not button then
            button = CreateFrame("Button", nil, list.child)
            button:SetSize(LIST_W - 30, 20)
            button.text = Text(button, 12)
            button.text:SetPoint("LEFT", 4, 0)
            button.text:SetWidth(LIST_W - 70)
            button.text:SetWordWrap(false)
            button.lv = Text(button, 11)
            button.lv:SetPoint("RIGHT", -2, 0)
            button.sel = button:CreateTexture(nil, "BACKGROUND")
            button.sel:SetAllPoints()
            local ar, ag, ab = CUI.Kit.Accent()
            button.sel:SetColorTexture(ar, ag, ab, 0.18)
            local highlight = button:CreateTexture(nil, "HIGHLIGHT")
            highlight:SetAllPoints()
            highlight:SetColorTexture(1, 1, 1, 0.06)
            button:SetScript("OnClick", function(self) Show(self.dungeon) end)
            listButtons[i] = button
        end
        button.dungeon = not entry.heading and entry or nil
        button:EnableMouse(not entry.heading)
        if entry.heading then
            button.text:SetText(CUI.Kit.AccentHex() .. entry.heading .. "|r")
            button.lv:SetText("")
        elseif entry.faction then
            button.text:SetText(entry.name .. (entry.tab == "pvp" and " |cff9aa6b2(PvP)|r" or ""))
            button.lv:SetText("")
        else
            button.text:SetText(
                (entry.raid and "|cffffb040" or "")
                    .. entry.name
                    .. (entry.raid and "|r" or "")
                    .. (entry.closed and " |cff9aa6b2(closed)|r" or "")
            )
            button.lv:SetText(LevelText(entry))
        end
        button:SetPoint("TOPLEFT", 0, -y)
        button.sel:SetShown(entry == current)
        button:Show()
        y = y + 20
    end
    list.child:SetHeight(y)
end

-- Pooled row frames for the detail pane.
local function Acquire()
    used = used + 1
    local row = pool[used]
    if not row then
        row = CreateFrame("Button", nil, content)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(18, 18)
        row.icon:SetPoint("LEFT", 14, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.text = Text(row, 12)
        row.text:SetWordWrap(true)
        row:RegisterForClicks("AnyUp")
        row:SetScript("OnEnter", function(self)
            if not self.itemID then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.itemID)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:SetScript("OnClick", function(self)
            if not self.itemID then return end
            if IsAltKeyDown() and IsShiftKeyDown() then
                if module.ToggleBis then module.ToggleBis(self.itemID) end
                Show(current)
            elseif IsModifiedClick("CHATLINK") then
                local link = select(2, C_Item.GetItemInfo(self.itemID))
                if link then ChatEdit_InsertLink(link) end
            end
        end)
        pool[used] = row
    end
    row.itemID = nil
    row:ClearAllPoints()
    row.icon:Hide()
    row.text:ClearAllPoints()
    row:Show()
    return row
end

local y
local function Line(text, size, indent, color)
    local row = Acquire()
    CUI.Kit.Font(row.text, size or 12, "essentials")
    row.text:SetTextColor(unpack(color or { 1, 1, 1 }))
    row.text:SetPoint("TOPLEFT", row, "TOPLEFT", indent or 0, 0)
    row.text:SetWidth(content:GetWidth() - (indent or 0) - 8)
    row.text:SetText(text)
    local h = math.max(16, row.text:GetStringHeight() + 4)
    row:SetSize(content:GetWidth(), h)
    row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
    y = y + h
    return row
end

local function ItemLine(id, chance)
    local row = Acquire()
    row.itemID = id
    local name, link, quality = C_Item.GetItemInfo(id)
    local notYet = J.NotYet and J.NotYet[id]
    if not name and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
    local iconTex = C_Item.GetItemIconByID(id) or (notYet and notYet[NOTYET_ICON])
    row.icon:SetTexture(iconTex)
    row.icon:Show()
    local label = link
        or (notYet and ("|cff9aa6b2" .. notYet[NOTYET_NAME] .. " (not in the game yet)|r"))
        or ("item " .. id)
    local extra = {}
    if chance and chance > 0 then
        extra[#extra + 1] = ("|cff9aa6b2%d%%|r"):format(chance)
    elseif chance then
        extra[#extra + 1] = "|cff9aa6b2rare|r"
    end
    if module.BisSlotOf and module.BisSlotOf(id) then
        extra[#extra + 1] = (module.Owned and module.Owned(id)) and "|cffff9933*|r |cff60d080BiS, yours|r"
            or "|cffff9933* BiS|r"
    end
    CUI.Kit.Font(row.text, 12, "essentials")
    row.text:SetTextColor(1, 1, 1)
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.text:SetWidth(content:GetWidth() - 50)
    row.text:SetText(label .. "  " .. table.concat(extra, "  "))
    row:SetSize(content:GetWidth(), 20)
    row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
    y = y + 20
end

-------------------------------------------------------------------------------
--  Dungeon map: the dungeon's art per floor, a pin per boss (numbered in kill
--  order; R, O, Q, C for rares, optional and quest bosses and chests) and the
--  entrance. Hover a pin for its boss. Several floors: < and > step through
--  those that hold a boss or the entrance, in the order you walk them.
-------------------------------------------------------------------------------
local MAP_PIN, MAP_ENTRANCE = 26, 26
local ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local TAG_SHORT = { rare = "R", optional = "O", quest = "Q", chest = "C" }
local TAG_WORDS = { rare = "Rare", optional = "Optional", quest = "Quest boss", chest = "Chest" }
local mapView

local function BossTag(boss)
    return boss.rare and "rare"
        or boss.optional and "optional"
        or boss.quest and "quest"
        or boss.chest and "chest"
        or nil
end

local function BossKey(boss) return boss.npc or (boss.chest and -boss.chest) or nil end

local function Walked(map, n)
    for i, floor in ipairs(map.order or {}) do
        if floor == n then return i end
    end
    return n
end

local function FloorName(map, n) return map.names and map.names[n] or CUI.Lf("Floor %d", Walked(map, n)) end

local function Round(frame, texture)
    local mask = frame:CreateMaskTexture()
    mask:SetAllPoints(texture)
    mask:SetTexture(ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    texture:AddMaskTexture(mask)
end

local function PinEnter(pin)
    local boss = pin.boss
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    GameTooltip:SetText((pin.number and (pin.number .. ". ") or "") .. boss.name, 1, 1, 1)
    local tag = BossTag(boss)
    if tag then GameTooltip:AddLine(TAG_WORDS[tag], 0.6, 0.65, 0.7) end
    local tip = boss.npc and J.Tips and J.Tips[boss.npc]
    local ar, ag, ab = CUI.Kit.Accent()
    if tip then GameTooltip:AddLine(tip, ar, ag, ab, true) end
    if module.BossKills then module.BossKills.AddToTooltip(GameTooltip, boss) end
    GameTooltip:Show()
end

local function NewMapPin(canvas)
    local pin = CreateFrame("Frame", nil, canvas)
    pin:SetSize(MAP_PIN, MAP_PIN)
    pin:SetMouseMotionEnabled(true)
    pin.ring = pin:CreateTexture(nil, "BORDER")
    pin.ring:SetPoint("CENTER")
    pin.ring:SetSize(MAP_PIN + 4, MAP_PIN + 4)
    Round(pin, pin.ring)
    pin.plate = pin:CreateTexture(nil, "ARTWORK")
    pin.plate:SetAllPoints()
    pin.plate:SetColorTexture(0.06, 0.07, 0.09, 1)
    Round(pin, pin.plate)
    pin.text = pin:CreateFontString(nil, "OVERLAY")
    CUI.Kit.Font(pin.text, 13, "essentials")
    pin.text:SetPoint("CENTER")
    pin:SetScript("OnEnter", PinEnter)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return pin
end

local function MapBuild()
    if mapView then return mapView end
    local v = { pins = {}, floors = {} }
    local width = W - LIST_W - 44
    v.w, v.h = width, math.floor(width * 2 / 3)
    v.bar = CreateFrame("Frame", nil, content)
    v.bar:SetSize(width, 22)
    local function Step(by)
        local at = 1
        for i, floor in ipairs(v.floors) do
            if floor == v.floor then at = i end
        end
        v.floor = v.floors[(at - 1 + by) % #v.floors + 1]
        v:Draw()
    end
    v.down = CUI.Kit.Button(v.bar, "", 90, 22, nil, { key = "essentials" })
    v.down:SetSize(24, 20)
    v.down:SetPoint("LEFT", 0, 0)
    v.down:SetText("<")
    v.down:SetScript("OnClick", function() Step(-1) end)
    v.name = Text(v.bar, 12)
    v.name:SetPoint("LEFT", v.down, "RIGHT", 8, 0)
    v.up = CUI.Kit.Button(v.bar, "", 90, 22, nil, { key = "essentials" })
    v.up:SetSize(24, 20)
    v.up:SetPoint("LEFT", v.name, "RIGHT", 8, 0)
    v.up:SetText(">")
    v.up:SetScript("OnClick", function() Step(1) end)
    v.canvas = CreateFrame("Frame", nil, content)
    v.canvas:SetSize(width, v.h)
    v.canvas:SetClipsChildren(true)
    CUI.Kit.Border(v.canvas, 0, 0, 0, 1)
    v.picture = v.canvas:CreateTexture(nil, "BACKGROUND")
    v.picture:SetAllPoints()
    v.door = CreateFrame("Frame", nil, v.canvas)
    v.door:SetSize(MAP_ENTRANCE, MAP_ENTRANCE)
    v.door.icon = v.door:CreateTexture(nil, "ARTWORK")
    v.door.icon:SetAllPoints()
    v.door.icon:SetAtlas("dungeon")
    v.door.text = v.door:CreateFontString(nil, "OVERLAY")
    CUI.Kit.Font(v.door.text, 12, "essentials")
    v.door.text:SetPoint("LEFT", v.door, "RIGHT", 2, 0)
    v.door.text:SetText(CUI.L("Entrance"))

    function v:At(frame, x, y)
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", self.canvas, "TOPLEFT", x * self.w, -y * self.h)
    end

    function v:Draw()
        local map = self.map
        local image = map.images and map.images[self.floor]
        if not image and map.image then image = self.floor > 1 and map.image .. self.floor or map.image end
        self.picture:SetTexture(image, nil, nil, "TRILINEAR")
        self.picture:SetTexCoord(0, 1, 0, map.imageBottom or (683 / 1024))
        for _, pin in ipairs(self.pins) do
            pin:Hide()
        end
        local used = 0
        for _, wing in ipairs(self.dungeon.wings or {}) do
            local number = 0
            for _, boss in ipairs(wing.bosses or {}) do
                local tag = BossTag(boss)
                local numbered = not (tag or boss.trash)
                if numbered then number = number + 1 end
                local key = BossKey(boss)
                local spot = key and map.pins[key]
                if spot and spot[1] == self.floor then
                    used = used + 1
                    local pin = self.pins[used] or NewMapPin(self.canvas)
                    self.pins[used] = pin
                    pin.boss, pin.number = boss, numbered and number or nil
                    pin.text:SetText(pin.number or TAG_SHORT[tag] or "")
                    if numbered then
                        pin.ring:SetColorTexture(CUI.Kit.Accent())
                    else
                        pin.ring:SetColorTexture(0.6, 0.65, 0.7, 1)
                    end
                    self:At(pin, spot[2], spot[3])
                    pin:Show()
                end
            end
        end
        local door = map.entrance
        local here = door and door[1] == self.floor
        self.door:SetShown(here or false)
        if here then self:At(self.door, door[2], door[3]) end
        self.bar:SetShown(#self.floors > 1)
        self.name:SetText(FloorName(map, self.floor))
    end

    function v:Open(dungeon)
        local map = J.Maps[dungeon.key]
        self.dungeon, self.map = dungeon, map
        wipe(self.floors)
        local seen = {}
        local function Offer(spot)
            if type(spot) == "table" and spot[1] <= map.floors and not seen[spot[1]] then
                seen[spot[1]] = true
                self.floors[#self.floors + 1] = spot[1]
            end
        end
        Offer(map.entrance)
        for _, wing in ipairs(dungeon.wings or {}) do
            for _, boss in ipairs(wing.bosses or {}) do
                local key = BossKey(boss)
                Offer(key and map.pins[key])
            end
        end
        table.sort(self.floors, function(a, b) return Walked(map, a) < Walked(map, b) end)
        if #self.floors == 0 then
            for n = 1, map.order and #map.order or map.floors do
                self.floors[n] = map.order and map.order[n] or n
            end
        end
        self.floor = self.floors[1]
    end

    mapView = v
    return v
end

local function MapHide()
    if mapView then
        mapView.bar:Hide()
        mapView.canvas:Hide()
    end
end

-- The map at y in the detail pane; returns the new y.
local function MapShow(dungeon, at)
    if not (J.Maps and J.Maps[dungeon.key]) then
        MapHide()
        return at
    end
    local v = MapBuild()
    if v.dungeon ~= dungeon then v:Open(dungeon) end
    v:Draw()
    if v.bar:IsShown() then
        v.bar:ClearAllPoints()
        v.bar:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -at)
        at = at + 26
    end
    v.canvas:ClearAllPoints()
    v.canvas:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -at)
    v.canvas:Show()
    return at + v.h + 8
end

local SIDE = { Alliance = "A", Horde = "H" }

Show = function(dungeon)
    Build()
    Prepare()
    current = dungeon or current or Suggested()
    win:Show()
    FillList()
    for i = 1, used do
        pool[i]:Hide()
    end
    used, y = 0, 0
    MapHide()
    local shown = current
    win.route:SetShown(JourneysOn() and CanRoute(shown))
    if not shown then return end

    if shown.faction then
        -- Your standing now, when the game will say.
        local standing
        if C_Reputation and C_Reputation.GetFactionDataByID then
            local ok, data = pcall(C_Reputation.GetFactionDataByID, shown.id)
            if ok and type(data) == "table" then standing = data.reaction end
        elseif GetFactionInfoByID then
            standing = select(3, GetFactionInfoByID(shown.id))
        end
        Line(shown.name .. (shown.tab == "pvp" and "  |cffff6060PvP|r" or ""), 16, 0, CUI.Kit.SyncAccent({}))
        local facts = {}
        if shown.zone then facts[#facts + 1] = shown.zone end
        if standing then
            facts[#facts + 1] = "You: " .. (_G["FACTION_STANDING_LABEL" .. standing] or standing)
        end
        Line(table.concat(facts, "   "), 12, 0, { 0.6, 0.65, 0.7 })
        local qm = shown.quartermaster
        if qm then
            local mapInfo = qm.map and C_Map.GetMapInfo(qm.map)
            Line(
                CUI.Lf("Quartermaster: %s%s", 
                    qm.name,
                    mapInfo and (" (" .. mapInfo.name .. " " .. qm.x .. ", " .. qm.y .. ")") or ""
                ),
                12,
                0
            )
        end
        if shown.dungeons and #shown.dungeons > 0 then
            Line("Reputation from: " .. table.concat(shown.dungeons, ", "), 12, 0)
        end
        local mySide = SIDE[UnitFactionGroup("player") or ""]
        if shown.turnins and #shown.turnins > 0 then
            y = y + 4
            Line(CUI.L("Turn-ins"), 14, 0, { 1, 0.82, 0 })
            for _, t in ipairs(shown.turnins) do
                local takes = t.takes and t.takes[1]
                local itemName = takes and (select(1, C_Item.GetItemInfo(takes)) or ("item " .. takes))
                Line(
                    CUI.Lf("%s  |cff9aa6b2+%d rep%s%s|r", 
                        t.name,
                        t.rep or 0,
                        t.level and (", level " .. t.level) or "",
                        takes and (", hand in " .. (t.takes[2] or 1) .. "x " .. itemName) or ""
                    ),
                    12,
                    0
                )
                for _, q in ipairs(t.quests or {}) do
                    if q[2] == "B" or q[2] == mySide then Line(q[3], 11, 14, { 0.55, 0.6, 0.65 }) end
                end
                for _, from in ipairs(t.from or {}) do
                    local mobs = {}
                    for i = 3, #from do
                        mobs[#mobs + 1] = from[i]
                    end
                    Line(
                        ("%s: %s%s"):format(
                            from[1],
                            table.concat(mobs, ", "),
                            (from[2] or 0) > #mobs and " ..." or ""
                        ),
                        11,
                        14,
                        { 0.55, 0.6, 0.65 }
                    )
                end
            end
        end
        for _, tier in ipairs(shown.tiers or {}) do
            y = y + 4
            local label = _G["FACTION_STANDING_LABEL" .. tier.standing] or ("Standing " .. tier.standing)
            local reached = standing and standing >= tier.standing
            Line(label .. (reached and "  |cff60d080reached|r" or ""), 14, 0, { 1, 0.82, 0 })
            for _, id in ipairs(tier.items or {}) do
                ItemLine(id)
            end
        end
        content:SetHeight(y + 10)
        return
    end

    Line(shown.name .. (shown.raid and "  |cffffb040Raid|r" or ""), 16, 0, CUI.Kit.SyncAccent({}))
    local facts = {}
    if shown.levels then facts[#facts + 1] = "Levels " .. LevelText(shown) end
    if shown.zone then facts[#facts + 1] = shown.zone end
    if shown.territory then facts[#facts + 1] = shown.territory end
    if shown.entrance then facts[#facts + 1] = CUI.Lf("Entrance %.1f, %.1f", shown.entrance.x, shown.entrance.y) end
    Line(table.concat(facts, "   "), 12, 0, { 0.6, 0.65, 0.7 })
    if shown.note then Line(shown.note, 12, 0, { 1, 0.8, 0.3 }) end
    y = y + 6
    y = MapShow(shown, y)

    local count = 0
    for _, wing in ipairs(shown.wings or {}) do
        if wing.name then Line(wing.name, 14, 0, { 1, 0.82, 0 }) end
        for _, boss in ipairs(wing.bosses or {}) do
            local tag = boss.rare and " |cffb070ffrare|r"
                or boss.optional and " |cff9aa6b2optional|r"
                or boss.quest and " |cffffd060quest|r"
                or boss.chest and " |cff9aa6b2chest|r"
                or ""
            local numbered = not (boss.rare or boss.optional or boss.quest or boss.chest or boss.trash)
            if numbered then count = count + 1 end
            Line((numbered and (count .. ". ") or "") .. boss.name .. tag, 14, 0, { 1, 1, 1 })
            local tip = boss.npc and J.Tips and J.Tips[boss.npc]
            if tip then Line(tip, 12, 14, { 0.6, 0.65, 0.7 }) end
            local kills = module.BossKills and module.BossKills.Summary(boss)
            if kills then Line(kills, 12, 14, { 0.4, 0.9, 0.5 }) end
            for i, id in ipairs(boss.loot or {}) do
                ItemLine(id, boss.chance and boss.chance[i])
            end
            y = y + 6
        end
    end

    local quests = shown.questInfo and shown.questInfo.quests
    if quests and #quests > 0 then
        y = y + 4
        Line(CUI.L("Quests"), 14, 0, { 1, 0.82, 0 })
        local mySide = SIDE[UnitFactionGroup("player") or ""]
        for _, q in ipairs(quests) do
            local side = q[QUEST_SIDE]
            if side == "B" or side == mySide then
                local id = q[QUEST_ID]
                local state = ""
                if C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) then
                    state = "|cff60d080done|r  "
                elseif C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id) then
                    state = "|cffffd060in your log|r  "
                end
                local pre = q[QUEST_SHARE] == "pre" and " |cff9aa6b2(needs earlier quests)|r" or ""
                Line(CUI.Lf("%s|cff9aa6b2%d|r  %s%s", state, q[QUEST_LEVEL] or 0, q[QUEST_NAME], pre), 12, 0)
                if q[QUEST_WHERE] then Line(q[QUEST_WHERE], 11, 14, { 0.55, 0.6, 0.65 }) end
            end
        end
    end
    content:SetHeight(y + 10)
end

function module.ShowJournal(dungeon)
    if win and win:IsShown() and not dungeon then
        win:Hide()
        return
    end
    Show(dungeon)
end

-- Item names arrive after the window asks for them: repaint once they settle.
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
local queued
eventFrame:SetScript("OnEvent", function()
    if not (win and win:IsShown()) or queued then return end
    queued = true
    C_Timer.After(0.3, function()
        queued = nil
        if win:IsShown() then Show(current) end
    end)
end)

-------------------------------------------------------------------------------
--  Drop Source on Tooltips (off by default): an item's tooltip says which
--  boss, chest or trash drops it, and in which dungeon or raid, from the
--  Journal's loot lists.
-------------------------------------------------------------------------------
local DS = module.Feature("dropSource", { enabled = false })
local MOST_SOURCES = 3

-- item ID -> { line, ... }, built the first time a tooltip asks.
local drops
local function Drops()
    if drops then return drops end
    drops = {}
    Prepare()
    for _, dungeon in ipairs(J.dungeons) do
        for _, wing in ipairs(dungeon.wings or {}) do
            for _, boss in ipairs(wing.bosses or {}) do
                for i, id in ipairs(boss.loot or {}) do
                    local chance = boss.chance and boss.chance[i] or 0
                    local line
                    if boss.trash then
                        line = CUI.Lf("Drops from trash in %s", dungeon.name)
                    else
                        line = CUI.Lf("Drops from %1$s, %2$s", boss.name, dungeon.name)
                    end
                    if chance > 0 then line = line .. (" (%d%%)"):format(chance) end
                    local list = drops[id]
                    if not list then
                        list = {}
                        drops[id] = list
                    end
                    if list[#list] ~= line then list[#list + 1] = line end
                end
            end
        end
    end
    return drops
end

-- The lines for an item: the first few sources, then how many more.
local function DropLines(itemID)
    local list = Drops()[itemID]
    if not list then return nil end
    local lines = {}
    for i = 1, math.min(#list, MOST_SOURCES) do lines[i] = list[i] end
    if #list > MOST_SOURCES then lines[#lines + 1] = CUI.Lf("and %d more places", #list - MOST_SOURCES) end
    return lines
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        if not DS.Get("enabled") or not data then return end
        local id = data.id
        if type(id) ~= "number" or (issecretvalue and issecretvalue(id)) then return end
        for _, line in ipairs(DropLines(id) or {}) do tooltip:AddLine(line, 0.6, 0.8, 1) end
    end)
end

CUI._DropSource = { Get = DS.Get, Cfg = DS.Cfg, Lines = DropLines }

CUI._Journal = {
    Show = function() module.ShowJournal() end,
    -- Opens on one dungeon, by its JournalData key.
    Open = function(key) Show(J.byKey[key]) end,
}

SLASH_CUIJOURNAL1 = "/cjournal"
SlashCmdList.CUIJOURNAL = function() module.ShowJournal() end

-------------------------------------------------------------------------------
--  Map Key (on by default): inside a dungeon the Journal has a map for, your
--  world map key (M) opens the Journal on that dungeon, its map with every
--  boss marked, and closes it again; everywhere else the key opens the world
--  map as usual (the game has no dungeon maps of its own). Bindings change
--  only out of combat, so the switch waits for combat to end.
-------------------------------------------------------------------------------
local MK = module.Feature("journalMapKey", { enabled = true })
local KEY_BUTTON = "CludesUIJournalMapKey"
local keyButton, keyBound = nil, false
local keyEvents = CreateFrame("Frame")

-- The Journal dungeon you are in, when the Journal has its map.
local function InsideWithMap()
    local inside, kind = IsInInstance()
    if not (inside and (kind == "party" or kind == "raid")) then return nil end
    local name, _, _, _, _, _, _, id = GetInstanceInfo()
    for _, dungeon in ipairs(J.dungeons) do
        if dungeon.instance == id or dungeon.name == name then
            return (J.Maps and J.Maps[dungeon.key]) and dungeon or nil
        end
    end
end

local function UpdateKey()
    local want = (MK.Enabled() and InsideWithMap() ~= nil) or false
    if want == keyBound then
        keyEvents:UnregisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    if InCombatLockdown() then
        keyEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    keyEvents:UnregisterEvent("PLAYER_REGEN_ENABLED")
    if not keyButton then
        keyButton = CreateFrame("Button", KEY_BUTTON, UIParent)
        keyButton:SetScript("OnClick", function()
            if win and win:IsShown() then
                win:Hide()
                return
            end
            local dungeon = InsideWithMap()
            if dungeon then
                Show(dungeon)
            elseif ToggleWorldMap then
                ToggleWorldMap()
            end
        end)
    end
    ClearOverrideBindings(keyButton)
    if want then
        for _, key in ipairs({ GetBindingKey("TOGGLEWORLDMAP") }) do
            SetOverrideBindingClick(keyButton, false, key, KEY_BUTTON)
        end
    end
    keyBound = want
end
keyEvents:SetScript("OnEvent", UpdateKey)

-- Should the game ever refuse the key swap, the Map Key turns itself off
-- and says so once.
local keyBlockWatch = CreateFrame("Frame")
keyBlockWatch:SetScript("OnEvent", function(_, _, addon, func)
    if addon ~= THIS_ADDON or type(func) ~= "string" or not func:find("OverrideBinding", 1, true) then return end
    MK.Cfg().enabled = false
    keyBlockWatch:UnregisterAllEvents()
    CUI.Print("|cff4cc9f0" .. CUI.L("Dungeon Journal:") .. "|r " .. CUI.L("The game did not let the world map key open the Journal in dungeons, so that has been turned off."))
end)

local function ApplyMapKey()
    keyEvents:UnregisterAllEvents()
    keyBlockWatch:UnregisterAllEvents()
    if MK.Enabled() then
        keyEvents:RegisterEvent("PLAYER_ENTERING_WORLD")
        keyEvents:RegisterEvent("ZONE_CHANGED_NEW_AREA")
        keyBlockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
        keyBlockWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
    end
    UpdateKey()
end

CUI._Journal.MapKey = {
    Get = MK.Get,
    Cfg = MK.Cfg,
    Apply = ApplyMapKey,
    Bound = function() return keyBound end,
}

MK.Start(ApplyMapKey)
