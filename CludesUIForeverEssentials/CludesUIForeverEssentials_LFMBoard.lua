if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_LFMBoard.lua  (WoW Forever only)
--  LFM Board (/cboard): group adverts from the public chat channels ("LFM
--  Deadmines need heal", "LF2M strat") gathered into one list, newest first,
--  with the dungeon each one is for, who posted it and how long ago. My Level
--  keeps it to dungeons around your level; clicking a line whispers the
--  poster. Chat itself is never changed. A poster's newer advert replaces
--  their older one, and adverts older than ten minutes drop off.
--  Watch: right-click an advert to watch its dungeon; a new advert for a
--  watched dungeon plays a sound and puts one line in chat with the poster's
--  name to click (once per poster every five minutes). Nothing is watched
--  until you choose.
--  Each advert shows the roles it asks for (Tank, Heal, DPS), and a data
--  broker, "CludesUI LFM", puts "LFM 6" on any data bar (click opens the
--  board, hover lists the newest adverts). Post LFM picks a dungeon around
--  your level and opens the chat box with "LFM <dungeon>, need tank and
--  heal" for the looking for group channel; you press Enter to send it.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("lfmBoard", { enabled = true, myLevel = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg
local Kit = CUI.Kit

local MAX_AGE = 600
local ALERT_AGAIN = 300
local SHOWN = 14
local LEVEL_SLACK = 3

-- Words players use for each dungeon (lower case, whole words), with the
-- dungeon's journal name (its level range comes from the journal).
local DUNGEONS = {
    { "Ragefire Chasm", { "rfc", "ragefire" } },
    { "The Hall of Thanes", { "thanes" } },
    { "Wailing Caverns", { "wc", "wailing" } },
    { "The Deadmines", { "deadmines", "vc" } },
    { "Ruins of Lordaeron", { "lordaeron" } },
    { "Shadowfang Keep", { "sfk", "shadowfang" } },
    { "Blackfathom Deeps", { "bfd", "blackfathom" } },
    { "The Stockade", { "stocks", "stockade", "stockades" } },
    { "Excavation Site: Wetlands", { "excavation" } },
    { "Gnomeregan", { "gnomer", "gnomeregan" } },
    { "Razorfen Kraul", { "rfk", "kraul" } },
    { "City of Dalaran", { "dalaran" } },
    { "Scarlet Monastery - Graveyard", { "gy", "graveyard" } },
    { "Scarlet Monastery - Library", { "lib", "library" } },
    { "Scarlet Monastery - Armory", { "arm", "armory", "armoury" } },
    { "Scarlet Monastery - Cathedral", { "cath", "cathedral" } },
    { "Razorfen Downs", { "rfd", "downs" } },
    { "The Drowned City", { "drowned" } },
    { "Uldaman", { "ulda", "uldaman", "uld" } },
    { "Krol'dok Stronghold", { "kroldok", "krol'dok" } },
    { "Zul'Farrak", { "zf", "zulfarrak", "zul'farrak" } },
    { "Maraudon", { "mara", "maraudon" } },
    { "Sunken Temple", { "st", "sunken" } },
    { "Alcaz Prison", { "alcaz" } },
    { "Blackrock Depths", { "brd" } },
    { "Lower Blackrock Spire", { "lbrs" } },
    { "Upper Blackrock Spire", { "ubrs" } },
    { "Dire Maul", { "dme", "dmw", "dmn", "tribute", "diremaul" } },
    { "Scholomance", { "scholo", "scholomance" } },
    { "Stratholme", { "strat", "stratholme" } },
    { "Blackmaw Hold", { "blackmaw" } },
    { "Shaper's Terrace", { "shaper", "shapers", "shaper's" } },
    { "Onyxia's Lair", { "ony", "onyxia" } },
    { "The Barrow Deeps", { "barrow" } },
    { "Hyjal Summit", { "hyjal" } },
}
local BY_WORD = {}
for _, d in ipairs(DUNGEONS) do
    for _, word in ipairs(d[2]) do BY_WORD[word] = d[1] end
end

local adverts = {} -- name -> { name, dungeon, text, at, seeking }
local Poster
local Alert

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

-- "lfm", "lf2m", "lfg", "need heal", "looking for": an advert, and whether
-- the poster is a player looking for a group rather than a group.
local function Intent(lower)
    local lfm = lower:find("%f[%w]lf%d*m%f[%W]") or lower:find("%f[%w]need%f[%W]") or lower:find("looking for more")
    local lfg = lower:find("%f[%w]lfg%f[%W]") or lower:find("looking for group")
    local lf = lower:find("%f[%w]lf%f[%W]")
    if lfm or lf then return true, false end
    if lfg then return true, true end
    return false
end

-- The dungeon a message names, or nil. "dm" alone is the Deadmines unless a
-- Dire Maul wing word is there too; "sm" alone is the Scarlet Monastery.
local function DungeonOf(lower)
    local words = {}
    for word in lower:gsub("[^%w']", " "):gmatch("%S+") do words[#words + 1] = word end
    for _, word in ipairs(words) do
        if BY_WORD[word] then return BY_WORD[word] end
    end
    for i, word in ipairs(words) do
        if word == "dm" then
            local nextWord = words[i + 1]
            if nextWord == "east" or nextWord == "west" or nextWord == "north" or lower:find("tribute") then return "Dire Maul" end
            return "The Deadmines"
        end
        if word == "sm" then return "Scarlet Monastery" end
    end
end

local function Levels(name)
    local data = module.Journal and module.Journal.QuestData
    if not data then return nil end
    for _, d in ipairs(data) do
        if d.name == name and d.levels then return d.levels[1], d.levels[2] end
    end
end

-- Watched dungeons: Cfg().watch[dungeon] = true.
local alerted = {} -- name .. dungeon -> time
local function Watched(dungeon)
    local watch = Get("watch")
    return type(watch) == "table" and watch[dungeon] and true or false
end

local function SetWatched(dungeon, on)
    local cfg = Cfg()
    cfg.watch = type(cfg.watch) == "table" and cfg.watch or {}
    cfg.watch[dungeon] = on and true or nil
end

function Alert(ad)
    if not Watched(ad.dungeon) then return end
    local key = ad.name .. "\0" .. ad.dungeon
    local now = time()
    if alerted[key] and now - alerted[key] < ALERT_AGAIN then return end
    alerted[key] = now
    if PlaySound and SOUNDKIT and SOUNDKIT.IG_PLAYER_INVITE then PlaySound(SOUNDKIT.IG_PLAYER_INVITE) end
    local link = ("|Hplayer:%s|h[%s]|h"):format(ad.full, ad.name)
    local what = ad.seeking and CUI.Lf("%1$s wants a group for %2$s.", link, ad.dungeon)
        or CUI.Lf("%1$s is forming a group for %2$s.", link, ad.dungeon)
    CUI.Print("|cff4cc9f0" .. CUI.L("LFM Board:") .. "|r " .. what)
end

-- The roles an advert asks for: "Tank Heal", or nil.
local ROLE_WORDS = {
    { "Tank", { "tank", "tanks", "mt", "ot" } },
    { "Heal", { "heal", "heals", "healer", "healers", "healz" } },
    { "DPS", { "dps", "dd", "damage" } },
}
local function RolesOf(lower)
    local words = {}
    for word in lower:gsub("[^%w]", " "):gmatch("%S+") do words[word] = true end
    local out = {}
    for _, role in ipairs(ROLE_WORDS) do
        for _, word in ipairs(role[2]) do
            if words[word] then
                out[#out + 1] = role[1]
                break
            end
        end
    end
    return #out > 0 and table.concat(out, " ") or nil
end

local UpdateBroker

local function Note(message, author, guid)
    message, author = Plain(message), Plain(author)
    if type(message) ~= "string" or type(author) ~= "string" then return end
    local name = author:gsub("%-.*$", "")
    if name == UnitName("player") then return end
    local lower = message:lower()
    local wanted, seeking = Intent(lower)
    if not wanted then return end
    local dungeon = DungeonOf(lower)
    if not dungeon then return end
    -- The poster's class from the line's sender GUID (for the colour).
    local class
    guid = Plain(guid)
    if type(guid) == "string" and guid ~= "" and GetPlayerInfoByGUID then
        local _, classFile = GetPlayerInfoByGUID(guid)
        class = Plain(classFile)
    end
    adverts[name] = { name = name, full = author, dungeon = dungeon, text = message, at = time(), seeking = seeking, roles = RolesOf(lower), class = class }
    Alert(adverts[name])
end

-- The current adverts, newest first, filtered to your level if asked.
local function List()
    local now, level = time(), UnitLevel("player") or 0
    local out = {}
    for name, ad in pairs(adverts) do
        if now - ad.at > MAX_AGE then
            adverts[name] = nil
        else
            local low, high = Levels(ad.dungeon)
            local fits = not low or (level >= low - LEVEL_SLACK and level <= high + LEVEL_SLACK)
            if fits or not Get("myLevel") then out[#out + 1] = ad end
        end
    end
    table.sort(out, function(a, b) return a.at > b.at end)
    return out
end

-- The poster's name in their class colour, with their level when Chat Zones
-- has seen it: "Tanky (58)".
function Poster(ad)
    local name = ad.name
    local cc = ad.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[ad.class]
    if cc then name = ("|cff%02x%02x%02x%s|r"):format(cc.r * 255, cc.g * 255, cc.b * 255, name) end
    local CZ = CUI._ChatZones
    local seen = CZ and CZ.Recent and CZ.Recent(ad.name)
    if seen and seen.level then name = name .. " (" .. seen.level .. ")" end
    return name
end

local function Ago(seconds)
    if seconds < 60 then return CUI.L("now") end
    return CUI.Lf("%dm", math.floor(seconds / 60))
end

-------------------------------------------------------------------------------
--  Window
-------------------------------------------------------------------------------
local WIN_W = 460
local window
local lines = {}
local Refresh

-------------------------------------------------------------------------------
--  Post LFM: pick a dungeon for your level; the chat box opens on the looking
--  for group channel with "LFM <dungeon>, need tank and heal", for you to send.
-------------------------------------------------------------------------------
-- The dungeons around your level, in the order of the list.
local function DungeonsForMe()
    local level, out = UnitLevel("player") or 0, {}
    for _, d in ipairs(DUNGEONS) do
        local low, high = Levels(d[1])
        if low and level >= low - LEVEL_SLACK and level <= high + LEVEL_SLACK then out[#out + 1] = d[1] end
    end
    return out
end

-- What the group still needs: "need tank and heal" from the roles set, or
-- "need N more" when nobody has a role.
local function NeedText()
    local size = math.max(1, GetNumGroupMembers())
    local roles, anySet = { TANK = 0, HEALER = 0, DAMAGER = 0 }, false
    local units = { "player" }
    for i = 1, GetNumSubgroupMembers() do units[#units + 1] = "party" .. i end
    for _, unit in ipairs(units) do
        local role = UnitExists(unit) and UnitGroupRolesAssigned(unit)
        if roles[role] then
            roles[role] = roles[role] + 1
            anySet = true
        end
    end
    local more = math.max(1, 5 - size)
    if not anySet then return CUI.Lf("need %d more", more) end
    local need = {}
    if roles.TANK == 0 then need[#need + 1] = CUI.L("tank") end
    if roles.HEALER == 0 then need[#need + 1] = CUI.L("heal") end
    local dps = math.max(0, 3 - roles.DAMAGER)
    if dps > 0 then need[#need + 1] = dps == 1 and CUI.L("1 dps") or CUI.Lf("%d dps", dps) end
    if #need == 0 then return CUI.Lf("need %d more", more) end
    if #need == 1 then return CUI.L("need") .. " " .. need[1] end
    return CUI.L("need") .. " " .. table.concat(need, ", ", 1, #need - 1) .. " " .. CUI.L("and") .. " " .. need[#need]
end

local function LfmText(dungeon) return ("LFM %s, %s"):format(dungeon, NeedText()) end

local function Post(dungeon)
    local GQ = CUI._GroupQuests
    local id, name = 1, "General"
    if GQ and GQ.Channel then id, name = GQ.Channel() end
    local open = (ChatFrameUtil and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
    if not open then return end
    open("/" .. id .. " " .. LfmText(dungeon))
    CUI.Print("|cff4cc9f0" .. CUI.L("LFM Board:") .. "|r " .. CUI.Lf("Press Enter to post it in %s (edit it first if you like).", name))
end

local function PostMenu(owner)
    Kit.ContextMenu(owner, function(_, root)
        root:CreateTitle(CUI.L("Post LFM for"))
        local list = DungeonsForMe()
        if #list == 0 then root:CreateTitle(CUI.L("No dungeons around your level.")) end
        for _, dungeon in ipairs(list) do
            root:CreateButton(dungeon, function() Post(dungeon) end)
        end
    end)
end

local function Whisper(name)
    local SendTell = (ChatFrameUtil and ChatFrameUtil.SendTell) or ChatFrame_SendTell
    if SendTell then SendTell(name, DEFAULT_CHAT_FRAME) end
end

local function Line(index)
    local line = lines[index]
    if line then return line end
    line = CreateFrame("Button", nil, window)
    line:SetHeight(Kit.ROW_H)
    line:SetPoint("TOPLEFT", 10, -(Kit.HEADER_H + 34) - (index - 1) * Kit.ROW_H)
    line:SetPoint("RIGHT", -10, 0)
    line.dungeon = line:CreateFontString(nil, "OVERLAY")
    Kit.Font(line.dungeon, Kit.SMALL_SIZE, "essentials")
    line.dungeon:SetPoint("LEFT")
    line.dungeon:SetWidth(120)
    line.dungeon:SetJustifyH("LEFT")
    line.dungeon:SetWordWrap(false)
    line.age = line:CreateFontString(nil, "OVERLAY")
    Kit.Font(line.age, Kit.SMALL_SIZE, "essentials")
    line.age:SetPoint("RIGHT")
    line.text = line:CreateFontString(nil, "OVERLAY")
    Kit.Font(line.text, Kit.SMALL_SIZE, "essentials")
    line.text:SetPoint("LEFT", line.dungeon, "RIGHT", 6, 0)
    line.text:SetPoint("RIGHT", line.age, "LEFT", -6, 0)
    line.text:SetJustifyH("LEFT")
    line.text:SetWordWrap(false)
    local hover = line:CreateTexture(nil, "BACKGROUND")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.06)
    hover:Hide()
    line:SetScript("OnEnter", function(self)
        hover:Show()
        if self.ad then
            local watchHint = Watched(self.ad.dungeon) and CUI.Lf("Right-click to stop watching %s.", self.ad.dungeon)
                or CUI.Lf("Right-click to watch %s: new adverts for it alert you.", self.ad.dungeon)
            CUI.ShowWidgetTooltip(self, self.ad.full .. "\n" .. self.ad.text .. "\n\n" .. CUI.L("Click to whisper.") .. "\n" .. watchHint)
        end
    end)
    line:SetScript("OnLeave", function()
        hover:Hide()
        CUI.HideWidgetTooltip()
    end)
    line:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    line:SetScript("OnClick", function(self, button)
        if not self.ad then return end
        if button == "RightButton" then
            SetWatched(self.ad.dungeon, not Watched(self.ad.dungeon))
            Refresh()
        else
            Whisper(self.ad.full)
        end
    end)
    lines[index] = line
    return line
end

function Refresh()
    if not (window and window:IsShown()) then return end
    local P = Kit.Palette
    local list = List()
    local now = time()
    local count = math.min(#list, SHOWN)
    for i = 1, count do
        local ad = list[i]
        local line = Line(i)
        line.ad = ad
        line.dungeon:SetText(ad.dungeon)
        local ar, ag, ab = Kit.Accent()
        if Watched(ad.dungeon) then
            line.dungeon:SetText("* " .. ad.dungeon)
            line.dungeon:SetTextColor(P.green[1], P.green[2], P.green[3])
        else
            line.dungeon:SetTextColor(ar, ag, ab)
        end
        local roles = ad.roles and not ad.seeking and ("|cff5ec46b[" .. CUI.L(ad.roles) .. "]|r ") or ""
        line.text:SetText(roles .. Poster(ad) .. ": " .. ad.text)
        local colour = ad.seeking and P.muted or P.text
        line.text:SetTextColor(colour[1], colour[2], colour[3])
        line.age:SetText(Ago(now - ad.at))
        line.age:SetTextColor(P.muted[1], P.muted[2], P.muted[3])
        line:Show()
    end
    for i = count + 1, #lines do lines[i]:Hide() end
    window.empty:SetShown(count == 0)
    window.myLevel:SetActive(Get("myLevel"))
    window:SetHeight(Kit.HEADER_H + 44 + math.max(count, 1) * Kit.ROW_H)
end

local ticker
local function Build()
    window = Kit.Window("CludesUILFMBoard", WIN_W, 200, CUI.L("LFM Board"), { key = "essentials", special = false })
    window.myLevel = Kit.Button(window, CUI.L("My Level"), 90, 20, function()
        Cfg().myLevel = not Get("myLevel")
        Refresh()
    end, { key = "essentials", tip = CUI.L("Only dungeons around your level.") })
    window.myLevel:SetPoint("TOPLEFT", 10, -(Kit.HEADER_H + 6))
    window.post = Kit.Button(window, CUI.L("Post LFM"), 90, 20, function(self) PostMenu(self) end,
        { key = "essentials", tip = CUI.L("Pick a dungeon; the chat box opens with an LFM line for the looking for group channel, ready for you to send.") })
    window.post:SetPoint("LEFT", window.myLevel, "RIGHT", 6, 0)
    window.empty = window:CreateFontString(nil, "OVERLAY")
    Kit.Font(window.empty, Kit.SMALL_SIZE, "essentials")
    window.empty:SetPoint("TOPLEFT", 10, -(Kit.HEADER_H + 36))
    window.empty:SetText(CUI.L("No group adverts in the last ten minutes."))
    local muted = Kit.Palette.muted
    window.empty:SetTextColor(muted[1], muted[2], muted[3])
    window:HookScript("OnShow", function()
        Refresh()
        ticker = C_Timer.NewTicker(10, Refresh)
    end)
    window:HookScript("OnHide", function()
        if ticker then ticker:Cancel() end
        ticker = nil
    end)
    window:Hide()
end

local function Toggle()
    if not window then Build() end
    window:SetShown(not window:IsShown())
end

SLASH_CUILFMBOARD1 = "/cboard"
SlashCmdList.CUILFMBOARD = Toggle

-------------------------------------------------------------------------------
--  Data broker "CludesUI LFM"
-------------------------------------------------------------------------------
local broker
function UpdateBroker()
    if broker then broker.text = CUI.Lf("LFM %d", #List()) end
end

local function MakeBroker()
    if broker then return end
    local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
    if not LDB then return end
    broker = LDB:NewDataObject("CludesUI LFM", {
        type = "data source",
        label = CUI.L("LFM"),
        icon = "Interface\\Icons\\INV_Misc_GroupNeedMore",
        text = CUI.Lf("LFM %d", 0),
        OnClick = function() Toggle() end,
        OnTooltipShow = function(tt)
            tt:AddLine(CUI.L("LFM Board"))
            local list = List()
            local now = time()
            for i = 1, math.min(#list, 8) do
                local ad = list[i]
                tt:AddDoubleLine(ad.dungeon .. (ad.roles and not ad.seeking and (" (" .. CUI.L(ad.roles) .. ")") or ""), ad.name .. "  " .. Ago(now - ad.at), 0.9, 0.9, 0.9, 0.64, 0.68, 0.71)
            end
            if #list == 0 then tt:AddLine(CUI.L("No group adverts in the last ten minutes."), 0.64, 0.68, 0.71) end
            tt:AddLine(CUI.L("Click to open the board."), 0.64, 0.68, 0.71)
        end,
    })
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, _, message, author, ...)
    Note(message, author, select(10, ...))
    UpdateBroker()
    if window and window:IsShown() then Refresh() end
end)

local brokerTicker
local function Apply()
    events:UnregisterAllEvents()
    if brokerTicker then brokerTicker:Cancel() end
    brokerTicker = nil
    if not Enabled() then
        wipe(adverts)
        UpdateBroker()
        return
    end
    MakeBroker()
    UpdateBroker()
    brokerTicker = C_Timer.NewTicker(30, UpdateBroker)
    events:RegisterEvent("CHAT_MSG_CHANNEL")
end

CUI._LFMBoard = {
    Get = Get, Cfg = Cfg, Apply = Apply, List = List, Note = Note, Toggle = Toggle,
    DungeonOf = DungeonOf, Window = function() return window end, SetWatched = SetWatched, Watched = Watched,
    RolesOf = RolesOf, Broker = function() return broker end, Poster = function(ad) return Poster(ad) end,
    DungeonsForMe = DungeonsForMe, LfmText = LfmText, Post = Post,
}

F.Start(Apply)
