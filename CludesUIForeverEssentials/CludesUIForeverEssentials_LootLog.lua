if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_LootLog.lua  (WoW Forever only)
--  Loot Log (/cloot): every green or better item looted in your group this
--  session, newest first, with who got it and when. Hover an item for its
--  tooltip; Shift-click links it in chat. Read from the game's own loot lines
--  in chat, which are not changed. The last 100 are kept until you log out or
--  press Clear.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("lootLog", { enabled = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg
local Kit = CUI.Kit

local KEEP = 100
local SHOWN = 16
-- Link colors to quality: green, blue, purple, orange.
local QUALITY = { ["1eff00"] = 2, ["0070dd"] = 3, ["a335ee"] = 4, ["ff8000"] = 5 }

local log = {} -- { who, link, count, at }

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local selfPrefix
local function IsMine(message)
    if selfPrefix == nil then
        local s = type(LOOT_ITEM_SELF) == "string" and LOOT_ITEM_SELF:match("^(.-)%%s")
        local m = type(LOOT_ITEM_SELF_MULTIPLE) == "string" and LOOT_ITEM_SELF_MULTIPLE:match("^(.-)%%s")
        selfPrefix = { s or false, m or false }
    end
    for _, prefix in ipairs(selfPrefix) do
        if prefix and prefix ~= "" and message:sub(1, #prefix) == prefix then return true end
    end
    return false
end

-- The game's "receives loot" lines as patterns. Loot chat also carries the
-- roll lines (selected Need, rolled 47, won), each with the item's link;
-- only a line saying someone received the item is logged.
local receivedPatterns
local function ToPattern(fmt)
    fmt = fmt:gsub("%%%d%$", "%%") -- "%1$s" (other languages) reads as "%s"
    fmt = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    return "^" .. fmt:gsub("%%s", "(.+)"):gsub("%%d", "%%d+") .. "$"
end
local function Received(message)
    if not receivedPatterns then
        receivedPatterns = {}
        for _, key in ipairs({ "LOOT_ITEM", "LOOT_ITEM_MULTIPLE", "LOOT_ITEM_SELF", "LOOT_ITEM_SELF_MULTIPLE" }) do
            local fmt = _G[key]
            if type(fmt) == "string" and fmt ~= "" then receivedPatterns[#receivedPatterns + 1] = ToPattern(fmt) end
        end
    end
    if #receivedPatterns == 0 then return true end -- nothing to check against
    for _, pattern in ipairs(receivedPatterns) do
        if message:find(pattern) then return true end
    end
    return false
end

local Refresh

local function Note(message, looter)
    message, looter = Plain(message), Plain(looter)
    if type(message) ~= "string" or not IsInGroup() or not Received(message) then return end
    -- The link's colour is |cffRRGGBB or a named one, |cnIQ<quality>:
    local prefix, link = message:match("(|c[^|]*)(|Hitem:.-|h.-|h)|r")
    if not link then return end
    local named = tonumber(prefix:match("^|cnIQ(%d+):$"))
    local quality
    if named then
        quality = named >= 2 and named <= 5 and named or nil
    else
        quality = QUALITY[prefix:sub(5):lower()]
    end
    if not quality then return end
    local who
    if IsMine(message) then
        who = UnitName("player")
    elseif type(looter) == "string" and looter ~= "" then
        who = looter:gsub("%-.*$", "")
    else
        who = message:match("^(%S+)") or "?"
    end
    local count = tonumber(message:match("|r[x\195\151](%d+)")) or 1
    table.insert(log, 1, { who = who, link = prefix .. link .. "|r", quality = quality, count = count, at = time() })
    while #log > KEEP do table.remove(log) end
    if Refresh then Refresh() end
end

local function List() return log end

-------------------------------------------------------------------------------
--  Window
-------------------------------------------------------------------------------
local WIN_W = 380
local window
local lines = {}

local function ClassColor(name)
    local _, class = UnitClass(name)
    local cc = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if cc then return cc.r, cc.g, cc.b end
    local P = Kit.Palette.text
    return P[1], P[2], P[3]
end

local function Line(index)
    local line = lines[index]
    if line then return line end
    line = CreateFrame("Button", nil, window)
    line:SetHeight(Kit.ROW_H - 2)
    line:SetPoint("TOPLEFT", 10, -(Kit.HEADER_H + 6) - (index - 1) * (Kit.ROW_H - 2))
    line:SetPoint("RIGHT", -10, 0)
    line.at = line:CreateFontString(nil, "OVERLAY")
    Kit.Font(line.at, Kit.SMALL_SIZE, "essentials")
    line.at:SetPoint("LEFT")
    line.at:SetWidth(40)
    line.at:SetJustifyH("LEFT")
    line.who = line:CreateFontString(nil, "OVERLAY")
    Kit.Font(line.who, Kit.SMALL_SIZE, "essentials")
    line.who:SetPoint("LEFT", line.at, "RIGHT", 4, 0)
    line.who:SetWidth(90)
    line.who:SetJustifyH("LEFT")
    line.who:SetWordWrap(false)
    line.item = line:CreateFontString(nil, "OVERLAY")
    Kit.Font(line.item, Kit.SMALL_SIZE, "essentials")
    line.item:SetPoint("LEFT", line.who, "RIGHT", 6, 0)
    line.item:SetPoint("RIGHT")
    line.item:SetJustifyH("LEFT")
    line.item:SetWordWrap(false)
    line:SetScript("OnEnter", function(self)
        if not self.entry then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(self.entry.link)
        GameTooltip:Show()
    end)
    line:SetScript("OnLeave", function() GameTooltip:Hide() end)
    line:SetScript("OnClick", function(self)
        if not (self.entry and IsShiftKeyDown()) then return end
        local insert = (ChatFrameUtil and ChatFrameUtil.InsertLink) or ChatEdit_InsertLink
        if insert then insert(self.entry.link) end
    end)
    lines[index] = line
    return line
end

function Refresh()
    if not (window and window:IsShown()) then return end
    local P = Kit.Palette
    local count = math.min(#log, SHOWN)
    for i = 1, count do
        local entry = log[i]
        local line = Line(i)
        line.entry = entry
        line.at:SetText(date("%H:%M", entry.at))
        line.at:SetTextColor(P.muted[1], P.muted[2], P.muted[3])
        line.who:SetText(entry.who)
        line.who:SetTextColor(ClassColor(entry.who))
        line.item:SetText(entry.link .. (entry.count > 1 and (" x" .. entry.count) or ""))
        line:Show()
    end
    for i = count + 1, #lines do lines[i]:Hide() end
    window.empty:SetShown(count == 0)
    window:SetHeight(Kit.HEADER_H + 12 + math.max(count, 1) * (Kit.ROW_H - 2) + 34)
end

local function Clear()
    wipe(log)
    Refresh()
end

local function Build()
    window = Kit.Window("CludesUILootLog", WIN_W, 160, CUI.L("Loot Log"), { key = "essentials", special = false })
    window.empty = window:CreateFontString(nil, "OVERLAY")
    Kit.Font(window.empty, Kit.SMALL_SIZE, "essentials")
    window.empty:SetPoint("TOPLEFT", 10, -(Kit.HEADER_H + 8))
    window.empty:SetText(CUI.L("Nothing looted in a group yet this session."))
    local muted = Kit.Palette.muted
    window.empty:SetTextColor(muted[1], muted[2], muted[3])
    window.clear = Kit.Button(window, CUI.L("Clear"), 90, 22, Clear, { key = "essentials" })
    window.clear:SetPoint("BOTTOMRIGHT", -10, 8)
    window.hint = window:CreateFontString(nil, "OVERLAY")
    Kit.Font(window.hint, Kit.SMALL_SIZE, "essentials")
    window.hint:SetPoint("BOTTOMLEFT", 10, 12)
    window.hint:SetText(CUI.L("Shift-click an item to link it."))
    window.hint:SetTextColor(muted[1], muted[2], muted[3])
    window:HookScript("OnShow", Refresh)
    window:Hide()
end

-- Off, nothing is recorded: say so instead of opening an empty window.
local function Toggle()
    if not (window and window:IsShown()) and not Enabled() then
        CUI.Print("|cff4cc9f0" .. CUI.L("Loot Log:") .. "|r " .. CUI.L("Turn on Loot Log in Forever Tools > Loot first."))
        return
    end
    if not window then Build() end
    window:SetShown(not window:IsShown())
end

SLASH_CUILOOTLOG1 = "/cloot"
SlashCmdList.CUILOOTLOG = Toggle

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, _, message, looter, _, _, looter2)
    Note(message, (type(looter2) == "string" and looter2 ~= "" and looter2) or looter)
end)

local function Apply()
    events:UnregisterAllEvents()
    if Enabled() then events:RegisterEvent("CHAT_MSG_LOOT") end
end

CUI._LootLog = { Get = Get, Cfg = Cfg, Apply = Apply, List = List, Note = Note, Toggle = Toggle, Clear = Clear, Window = function() return window end }

F.Start(Apply)
