if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_PlayerHistory.lua  (WoW Forever only)
--  Player History: the players you group with, remembered on this computer:
--  how often you grouped, the dungeons and raids you ran together, the last
--  sessions, and (if you like) your last whispers and group chat with them.
--  Your notes: right-click a player for "Player Note" to give them a tag
--  (Great Tank, Great Healer, Great DPS, Friendly, Avoid) and a note; both
--  show on their tooltip. /chistory lists everyone, searchable.
--  A group counts once it lasts a minute; a reload or relog within five
--  minutes carries the group on. Forgets players unseen for a set number of
--  days (notes are kept), and keeps at most 1000.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("playerHistory", { enabled = false, chats = true, days = 90, tooltip = true })
local Get, Enabled = F.Get, F.Enabled

local PLAYERS_KEPT, SESSIONS_KEPT, CHATS_KEPT = 1000, 10, 10
local SESSION_MIN_SECONDS, RESUME_WITHIN = 60, 300
local CHAT_MAX_LEN, NOTE_MAX_LEN = 200, 120
local SECONDS_PER_DAY = 86400
local NOTE_TAGS = {
    { key = "tank", label = "Great Tank", good = true },
    { key = "healer", label = "Great Healer", good = true },
    { key = "dps", label = "Great DPS", good = true },
    { key = "friendly", label = "Friendly", good = true },
    { key = "avoid", label = "Avoid", good = false },
}
local TAG_BY_KEY = {}
for _, tag in ipairs(NOTE_TAGS) do
    TAG_BY_KEY[tag.key] = tag
end
local CHAT_KIND = {
    CHAT_MSG_WHISPER = "WHISPER",
    CHAT_MSG_WHISPER_INFORM = "WHISPER",
    CHAT_MSG_PARTY = "PARTY",
    CHAT_MSG_PARTY_LEADER = "PARTY",
    CHAT_MSG_RAID = "RAID",
    CHAT_MSG_RAID_LEADER = "RAID",
    CHAT_MSG_RAID_WARNING = "RAID",
    CHAT_MSG_INSTANCE_CHAT = "INSTANCE_CHAT",
    CHAT_MSG_INSTANCE_CHAT_LEADER = "INSTANCE_CHAT",
}

local function Secret(v) return issecretvalue and issecretvalue(v) end
local function Readable(v) return type(v) == "string" and not Secret(v) and v ~= "" end
local function IsPlayerGUID(g)
    return type(g) == "string" and not Secret(g) and #g <= 64 and g:find("^Player%-") ~= nil
end

local function Truncate(text, max)
    if #text <= max then return text end
    local cut = max
    while cut > 0 do
        local b = text:byte(cut + 1)
        if b < 128 or b > 191 then break end
        cut = cut - 1
    end
    return text:sub(1, cut)
end

local function PlainText(text, max)
    if text:find("|", 1, true) then
        text = text:gsub("|H.-|h(.-)|h", "%1")
            :gsub("|T.-|t", "")
            :gsub("|A.-|a", "")
            :gsub("|c%x%x%x%x%x%x%x%x", "")
            :gsub("|cn[^:|]*:", "")
            :gsub("|r", "")
            :gsub("|n", " ")
    end
    if text == "" then return nil end
    return Truncate(text, max)
end

local players, notes, count, playerGUID
local open, seen, instanceKey, instancePlace, instanceKind = {}, {}, nil, nil, nil
local resume, resumeBefore

local function LoadStore()
    if players then return true end
    local cfg = F.Cfg()
    cfg.players = cfg.players or {}
    cfg.notes = cfg.notes or {}
    players, notes = cfg.players, cfg.notes
    local forgetBefore = time() - math.max(7, math.min(365, Get("days"))) * SECONDS_PER_DAY
    count = 0
    for guid, rec in pairs(players) do
        if type(rec) ~= "table" or (rec.lastSeen or 0) < forgetBefore and not notes[guid] then
            players[guid] = nil
        else
            count = count + 1
        end
    end
    if cfg.resume and type(cfg.resume) == "table" then
        resume, resumeBefore = cfg.resume, cfg.resume.at
    end
    cfg.resume = nil
    return true
end

local function PushLimited(list, cap)
    for i = math.min(#list, cap - 1), 1, -1 do
        list[i + 1] = list[i]
    end
    for i = cap + 1, #list do
        list[i] = nil
    end
    local e = {}
    list[1] = e
    return e
end

local function RecordFor(guid, now)
    local rec = players[guid]
    if rec then return rec end
    if count >= PLAYERS_KEPT then
        local oldest, at
        for g, other in pairs(players) do
            if not open[g] and not notes[g] and (not at or other.lastSeen < at) then
                oldest, at = g, other.lastSeen
            end
        end
        if not oldest then return nil end
        players[oldest] = nil
        count = count - 1
    end
    rec = { sessions = {}, chats = {}, firstSeen = now, lastSeen = now, groups = 0, dungeons = 0, raids = 0 }
    if notes[guid] and notes[guid].name then rec.name = notes[guid].name end
    players[guid] = rec
    count = count + 1
    return rec
end

local function NotePlayer(rec, unit)
    local first, second = UnitFullName(unit)
    if Readable(first) and not Secret(second) then
        rec.name = Readable(second) and (first .. " " .. second) or first
    end
    local _, class = UnitClass(unit)
    if Readable(class) then rec.classFile = class end
end

local function EnterInstance(session)
    if session.inst == instanceKey then return end
    session.inst, session.place, session.instance = instanceKey, instancePlace, instanceKind
    if instanceKind == "raid" then
        session.raids = session.raids + 1
    else
        session.dungeons = session.dungeons + 1
    end
end

local function StartSession(guid, unit, now, raid)
    local rec = RecordFor(guid, now)
    if not rec then return end
    NotePlayer(rec, unit)
    rec.lastSeen = now
    local session = { at = now, raid = raid, dungeons = 0, raids = 0, extend = false }
    local saved = resume and resume[guid]
    if resume then resume[guid] = nil end
    if
        type(saved) == "table"
        and resumeBefore
        and now - resumeBefore <= RESUME_WITHIN
        and saved.at
        and saved.at <= now
    then
        session.at, session.raid = saved.at, session.raid or saved.raid
        session.inst, session.place, session.instance = saved.inst, saved.place, saved.instance
        session.dungeons, session.raids = saved.dungeons or 0, saved.raids or 0
        local lastSession = rec.sessions[1]
        session.extend = saved.kept == true and lastSession ~= nil and lastSession.at == saved.at
    end
    open[guid] = session
    if instanceKey then EnterInstance(session) end
end

local function EndSession(guid, now)
    local session, rec = open[guid], players[guid]
    local seconds = now - session.at
    if rec and (session.extend or seconds >= SESSION_MIN_SECONDS) then
        local stored = session.extend and rec.sessions[1]
        if not stored then
            stored = PushLimited(rec.sessions, SESSIONS_KEPT)
            rec.groups = rec.groups + 1
        end
        stored.at, stored.seconds, stored.kind, stored.place, stored.instance =
            session.at, seconds, session.raid and "raid" or "party", session.place, session.instance
        rec.dungeons, rec.raids = rec.dungeons + session.dungeons, rec.raids + session.raids
        rec.lastSeen = now
    end
    open[guid] = nil
end

local function ScanGroup(now)
    wipe(seen)
    local members = GetNumGroupMembers() or 0
    local function MarkSeen(unit, raid)
        local guid = UnitGUID(unit)
        if not IsPlayerGUID(guid) or guid == playerGUID then return end
        seen[guid] = true
        if open[guid] then
            if raid then open[guid].raid = true end
        else
            StartSession(guid, unit, now, raid)
        end
    end
    if IsInRaid() then
        for i = 1, math.min(members, 40) do
            MarkSeen("raid" .. i, true)
        end
    elseif members > 0 then
        for i = 1, 4 do
            MarkSeen("party" .. i, false)
        end
    end
    for guid in pairs(open) do
        if not seen[guid] then EndSession(guid, now) end
    end
end

local function InstanceName()
    local name, kind, _, _, _, _, _, id = GetInstanceInfo()
    if
        Secret(kind)
        or Secret(id)
        or Secret(name)
        or (kind ~= "party" and kind ~= "raid")
        or type(id) ~= "number"
    then
        instanceKey, instancePlace, instanceKind = nil, nil, nil
        return
    end
    instanceKey, instanceKind, instancePlace = id, kind, (type(name) == "string" and name ~= "") and name or nil
    for _, session in pairs(open) do
        EnterInstance(session)
    end
end

local function OnLogout()
    local now, saved = time(), nil
    for guid, session in pairs(open) do
        local kept = session.extend or now - session.at >= SESSION_MIN_SECONDS
        saved = saved or {}
        saved[guid] = {
            at = session.at,
            raid = session.raid,
            inst = session.inst,
            place = session.place,
            instance = session.instance,
            kept = kept,
            dungeons = kept and 0 or session.dungeons,
            raids = kept and 0 or session.raids,
        }
        EndSession(guid, now)
    end
    if saved then
        saved.at = now
        F.Cfg().resume = saved
    end
end

local function LogChatLine(rec, now, mine, channel, text)
    local e = PushLimited(rec.chats, CHATS_KEPT)
    e.at, e.mine, e.channel, e.text = now, mine, channel, text
    rec.lastSeen = now
end

local function OnChatMessage(event, text, sender, _, _, _, _, _, _, _, _, _, guid)
    if type(guid) ~= "string" or Secret(guid) or Secret(text) or Secret(sender) or type(text) ~= "string" then
        return
    end
    local channel = CHAT_KIND[event]
    if channel == "WHISPER" then
        if guid == playerGUID or not IsPlayerGUID(guid) then return end
        local clean = PlainText(text, CHAT_MAX_LEN)
        if not clean then return end
        local rec = RecordFor(guid, time())
        if not rec then return end
        if not rec.name and Readable(sender) then rec.name = Ambiguate(sender, "none") end
        if not rec.classFile then
            local _, class = GetPlayerInfoByGUID(guid)
            if Readable(class) then rec.classFile = class end
        end
        LogChatLine(rec, time(), event == "CHAT_MSG_WHISPER_INFORM", "WHISPER", clean)
    elseif guid == playerGUID then
        if next(open) == nil or IsInRaid() then return end
        local clean = PlainText(text, CHAT_MAX_LEN)
        if not clean then return end
        for other in pairs(open) do
            if players[other] then LogChatLine(players[other], time(), true, channel, clean) end
        end
    elseif open[guid] and players[guid] then
        local clean = PlainText(text, CHAT_MAX_LEN)
        if clean then LogChatLine(players[guid], time(), false, channel, clean) end
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:SetScript("OnEvent", function(_, event, ...)
    if CHAT_KIND[event] then return OnChatMessage(event, ...) end
    if event == "GROUP_ROSTER_UPDATE" then
        ScanGroup(time())
    elseif event == "PLAYER_LOGOUT" then
        OnLogout()
    else
        InstanceName()
        ScanGroup(time())
    end
end)

-------------------------------------------------------------------------------
--  Notes
-------------------------------------------------------------------------------
function module.PlayerNote(guid)
    LoadStore()
    return notes[guid]
end

function module.SetPlayerNote(guid, text, tag, name)
    if not IsPlayerGUID(guid) or guid == UnitGUID("player") then return false end
    if tag ~= nil and not TAG_BY_KEY[tag] then return false end
    LoadStore()
    text = (type(text) == "string" and not Secret(text)) and PlainText(text, NOTE_MAX_LEN) or nil
    if not text and not tag then
        notes[guid] = nil
        return true
    end
    local note = notes[guid] or {}
    note.text, note.tag, note.at = text, tag, time()
    if Readable(name) then
        note.name = name
        if players[guid] then players[guid].name = name end
    end
    notes[guid] = note
    return true
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip, data)
        if not Get("tooltip") or (tooltip.IsForbidden and tooltip:IsForbidden()) then return end
        local guid = data and data.guid
        if type(guid) ~= "string" or Secret(guid) then return end
        LoadStore()
        local note, rec = notes[guid], players[guid]
        if note then
            local tag = TAG_BY_KEY[note.tag]
            if tag then
                if tag.good then
                    tooltip:AddLine(tag.label, 0.4, 0.9, 0.5)
                else
                    tooltip:AddLine(tag.label, 1, 0.3, 0.3)
                end
            else
                tooltip:AddLine(CUI.L("Note"), CUI.Kit.Accent())
            end
            if note.text then tooltip:AddLine(note.text, 1, 1, 1, true) end
        end
        if rec and Enabled() and (rec.groups or 0) > 0 then
            tooltip:AddLine(
                CUI.Lf("Grouped %d time%s, %d dungeon%s, %d raid%s", 
                    rec.groups,
                    rec.groups == 1 and "" or "s",
                    rec.dungeons,
                    rec.dungeons == 1 and "" or "s",
                    rec.raids,
                    rec.raids == 1 and "" or "s"
                ),
                0.6,
                0.6,
                0.6
            )
        end
    end)
end

StaticPopupDialogs["CLUDESUI_PLAYER_NOTE"] = {
    text = "Note on %s",
    button1 = ACCEPT,
    button2 = CANCEL,
    hasEditBox = true,
    maxLetters = NOTE_MAX_LEN,
    OnShow = function(self, data)
        local note = module.PlayerNote(data.guid)
        local box = self.editBox or self.EditBox
        box:SetText(note and note.text or "")
        box:HighlightText()
    end,
    OnAccept = function(self, data)
        local box = self.editBox or self.EditBox
        local note = module.PlayerNote(data.guid)
        module.SetPlayerNote(data.guid, box:GetText(), note and note.tag, data.name)
    end,
    EditBoxOnEnterPressed = function(self)
        local parent = self:GetParent()
        StaticPopupDialogs["CLUDESUI_PLAYER_NOTE"].OnAccept(parent, parent.data)
        parent:Hide()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

local unitMenusAdded
local function AddUnitMenus()
    if unitMenusAdded or not (Menu and Menu.ModifyMenu) then return end
    unitMenusAdded = true
    local function NoteMenu(_, root, ctx)
        if type(ctx) ~= "table" then return end
        local guid, name
        local unit = ctx.unit
        if type(unit) == "string" and not Secret(unit) then
            if UnitIsUnit(unit, "player") then return end
            guid = UnitGUID(unit)
            local first, second = UnitFullName(unit)
            if Readable(first) then name = Readable(second) and (first .. " " .. second) or first end
        else
            guid = ctx.playerLocation and ctx.playerLocation.GetGUID and ctx.playerLocation:GetGUID()
            name = Readable(ctx.name) and ctx.name or nil
        end
        if not IsPlayerGUID(guid) then return end
        root:CreateDivider()
        local sub = root:CreateButton("Player Note")
        sub:CreateButton(
            "Write a Note",
            function()
                StaticPopup_Show(
                    "CLUDESUI_PLAYER_NOTE",
                    name or "this player",
                    nil,
                    { guid = guid, name = name }
                )
            end
        )
        for _, tag in ipairs(NOTE_TAGS) do
            sub:CreateRadio(tag.label, function()
                local n = module.PlayerNote(guid)
                return n and n.tag == tag.key
            end, function()
                local n = module.PlayerNote(guid)
                local tag = (n and n.tag == tag.key) and nil or tag.key
                module.SetPlayerNote(guid, n and n.text, tag, name)
            end)
        end
        sub:CreateButton("Clear Note", function() module.SetPlayerNote(guid, nil, nil) end)
    end
    for _, which in ipairs({
        "PLAYER",
        "TARGET",
        "FOCUS",
        "PARTY",
        "RAID_PLAYER",
        "RAID",
        "FRIEND",
        "CHAT_ROSTER",
        "COMMUNITIES_GUILD_MEMBER",
        "COMMUNITIES_WOW_MEMBER",
        "GUILD",
    }) do
        pcall(
            Menu.ModifyMenu,
            "MENU_UNIT_" .. which,
            function(owner, root, ctx) pcall(NoteMenu, owner, root, ctx) end
        )
    end
end

-------------------------------------------------------------------------------
--  Window
-------------------------------------------------------------------------------
local win, rows, scroll, content, search
-- "1 group", "2 groups".
local function Count(n, one, many) return n == 1 and ("1 " .. one) or (n .. " " .. many) end

-- What a search reads: the name, the tag's own words and the note.
local function SearchText(name, note)
    local tag = note and TAG_BY_KEY[note.tag]
    return ((name or "") .. " " .. (tag and tag.label or "") .. " " .. (note and note.text or "")):lower()
end

local function TimeAgo(s)
    if s < 3600 then return math.floor(s / 60) .. "m" end
    if s < SECONDS_PER_DAY then return math.floor(s / 3600) .. "h" end
    return math.floor(s / SECONDS_PER_DAY) .. "d"
end

local function RefreshList()
    if not (win and win:IsShown()) then return end
    LoadStore()
    local filter = (search:GetText() or ""):lower()
    local list = {}
    local seenThisScan = {}
    for guid, rec in pairs(players) do
        seenThisScan[guid] = true
        local note = notes[guid]
        if filter == "" or SearchText(rec.name, note):find(filter, 1, true) then
            list[#list + 1] = { guid = guid, rec = rec, note = note }
        end
    end
    for guid, note in pairs(notes) do
        if not seenThisScan[guid] then
            if filter == "" or SearchText(note.name, note):find(filter, 1, true) then
                list[#list + 1] = {
                    guid = guid,
                    rec = { name = note.name, lastSeen = note.at, groups = 0, dungeons = 0, raids = 0 },
                    note = note,
                }
            end
        end
    end
    table.sort(list, function(a, b) return (a.rec.lastSeen or 0) > (b.rec.lastSeen or 0) end)
    rows = rows or {}
    for i, entry in ipairs(list) do
        local row = rows[i]
        if not row then
            row = content:CreateFontString(nil, "OVERLAY")
            CUI.Kit.Font(row, 12, "essentials")
            row:SetJustifyH("LEFT")
            row:SetWidth(500)
            row:SetWordWrap(false)
            rows[i] = row
        end
        local rec, note = entry.rec, entry.note
        local c = rec.classFile and RAID_CLASS_COLORS[rec.classFile]
        local name = rec.name or "?"
        if c then name = c:WrapTextInColorCode(name) end
        local tag = note and TAG_BY_KEY[note.tag]
        row:SetPoint("TOPLEFT", 0, -(i - 1) * 16)
        row:SetText(
            CUI.Lf("%s  |cff9aa6b2%s, %s, %s, %s ago|r%s%s", 
                name,
                Count(rec.groups or 0, "group", "groups"),
                Count(rec.dungeons or 0, "dungeon", "dungeons"),
                Count(rec.raids or 0, "raid", "raids"),
                TimeAgo(time() - (rec.lastSeen or time())),
                tag and ((tag.good and "  |cff60d080" or "  |cffff5050") .. tag.label .. "|r") or "",
                note and note.text and ("  |cffffffff" .. note.text .. "|r") or ""
            )
        )
        row:Show()
    end
    for i = #list + 1, #rows do
        rows[i]:Hide()
    end
    if not win.empty then
        win.empty = content:CreateFontString(nil, "OVERLAY")
        CUI.Kit.Font(win.empty, 12, "essentials")
        win.empty:SetPoint("TOPLEFT", 0, 0)
        win.empty:SetTextColor(unpack(CUI.Kit.Palette.muted))
    end
    win.empty:SetText(
        filter ~= "" and "No player matches your search."
            or "No players yet: the players you group with show here."
    )
    win.empty:SetShown(#list == 0)
    content:SetHeight(math.max(1, #list) * 16)
    win.count:SetText(Count(#list, "player", "players"))
end

function module.ShowPlayerHistory()
    if not win then
        win = CreateFrame("Frame", "CludesUIPlayerHistory", UIParent)
        win:SetSize(540, 420)
        win:SetPoint("CENTER")
        CUI.Kit.Panel(win, 0.95)
        win:SetMovable(true)
        win:EnableMouse(true)
        win:RegisterForDrag("LeftButton")
        win:SetScript("OnDragStart", win.StartMoving)
        win:SetScript("OnDragStop", win.StopMovingOrSizing)
        win:SetFrameStrata("HIGH")
        win:SetClampedToScreen(true)
        CUI.Kit.Header(win, CUI.L("Player History"), function() win:Hide() end, { key = "essentials" })
        win.count = win:CreateFontString(nil, "OVERLAY")
        CUI.Kit.Font(win.count, 11, "essentials")
        win.count:SetPoint("LEFT", win.title, "RIGHT", 10, 0)
        search = CUI.Kit.Input(win, 200, 20, "Search a name or tag", "essentials")
        search:SetPoint("TOPLEFT", 10, -34)
        search:HookScript("OnTextChanged", RefreshList)
        scroll = (CUI.Kit.Scroll(win))
        scroll:SetPoint("TOPLEFT", 10, -58)
        scroll:SetPoint("BOTTOMRIGHT", -30, 10)
        content = CreateFrame("Frame", nil, scroll)
        content:SetSize(500, 10)
        scroll:SetScrollChild(content)
        tinsert(UISpecialFrames, "CludesUIPlayerHistory")
    end
    win:Show()
    RefreshList()
end

function module.ClearPlayerHistory(which)
    LoadStore()
    if which == "notes" then
        wipe(notes)
    else
        wipe(players)
        count = 0
        wipe(open)
        resume = nil
    end
    RefreshList()
end

-------------------------------------------------------------------------------
--  Apply
-------------------------------------------------------------------------------
local active
local function Apply()
    AddUnitMenus()
    if Enabled() then
        LoadStore()
        playerGUID = UnitGUID("player")
        if players[playerGUID] then
            players[playerGUID] = nil
            count = count - 1
        end
        for _, event in ipairs({
            "GROUP_ROSTER_UPDATE",
            "PLAYER_ENTERING_WORLD",
            "ZONE_CHANGED_NEW_AREA",
            "PLAYER_LOGOUT",
        }) do
            eventFrame:RegisterEvent(event)
        end
        for event in pairs(CHAT_KIND) do
            if Get("chats") then
                eventFrame:RegisterEvent(event)
            else
                eventFrame:UnregisterEvent(event)
            end
        end
        if not active then
            active = true
            InstanceName()
            ScanGroup(time())
        end
    elseif active then
        active = false
        eventFrame:UnregisterAllEvents()
        local now = time()
        for guid in pairs(open) do
            EndSession(guid, now)
        end
    end
end

CUI._PlayerHistory = {
    Get = Get,
    Cfg = F.Cfg,
    Apply = Apply,
    Show = function() module.ShowPlayerHistory() end,
    Clear = module.ClearPlayerHistory,
}

SLASH_CUIHISTORY1 = "/chistory"
SlashCmdList.CUIHISTORY = function() module.ShowPlayerHistory() end

F.Start(Apply)
