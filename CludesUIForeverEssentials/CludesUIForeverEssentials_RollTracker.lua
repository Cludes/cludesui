if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_RollTracker.lua  (WoW Forever only)
--  Roll Tracker (/croll): every /roll in the group, highest first, in a small
--  window that opens by itself when someone rolls (a switch). A second roll
--  from the same player and a roll that is not 1-100 are shown greyed with
--  why, and never win. Announce puts the winner in group chat; a tie is
--  named as a tie and starts a tie-break: a fresh list where only the tied
--  players' new rolls count. Clear starts over, and a roll after two quiet
--  minutes starts a fresh list. Read from the game's own roll line in system
--  chat.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("rollTracker", { enabled = true, autoOpen = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg
local Kit = CUI.Kit

local QUIET = 120 -- seconds without a roll before the next one starts over
local SHOWN = 12

local rolls = {} -- { name, roll, low, high, at, why }
local lastAt = 0
local tieOnly -- during a tie-break: [name] = true for the tied players

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local pattern
local function Pattern()
    if pattern ~= nil then return pattern end
    local text = _G.RANDOM_ROLL_RESULT
    if type(text) ~= "string" or not text:find("%s", 1, true) then
        pattern = false
        return pattern
    end
    pattern = "^" .. text:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)") .. "$"
    return pattern
end

-- The ranked list: counted rolls high to low (ties keep roll order), then
-- the ones that do not count.
local function Ranked()
    local counted, other = {}, {}
    for _, r in ipairs(rolls) do
        if r.why then other[#other + 1] = r else counted[#counted + 1] = r end
    end
    table.sort(counted, function(a, b)
        if a.roll ~= b.roll then return a.roll > b.roll end
        return a.seq < b.seq
    end)
    for _, r in ipairs(other) do counted[#counted + 1] = r end
    return counted
end

local function Winners()
    local list = Ranked()
    local top = list[1]
    if not top or top.why then return {} end
    local out = {}
    for _, r in ipairs(list) do
        if not r.why and r.roll == top.roll then out[#out + 1] = r end
    end
    return out
end

local window, lines, Refresh = nil, {}, nil

local function Add(name, roll, low, high)
    local now = GetTime()
    if now - lastAt > QUIET then
        wipe(rolls)
        tieOnly = nil
    end
    lastAt = now
    local why
    if low ~= 1 or high ~= 100 then why = CUI.Lf("rolled %1$d-%2$d, not 1-100", low, high) end
    if not why and tieOnly and not tieOnly[name] then why = CUI.L("not in the tie") end
    for _, r in ipairs(rolls) do
        if r.name == name and not r.why then
            why = why or CUI.L("rolled again")
            break
        end
    end
    rolls[#rolls + 1] = { name = name, roll = roll, low = low, high = high, at = now, seq = #rolls + 1, why = why }
end

local function OnSystem(_, _, message)
    message = Plain(message)
    if type(message) ~= "string" or not Pattern() then return end
    local name, roll, low, high = message:match(Pattern())
    if not name then return end
    Add(name, tonumber(roll), tonumber(low), tonumber(high))
    if Get("autoOpen") and IsInGroup() and not (window and window:IsShown()) then
        CUI._RollTracker.Open()
    end
    if Refresh then Refresh() end
end

local function Announce()
    local winners = Winners()
    if #winners == 0 or not IsInGroup() then return end
    local names = {}
    for _, r in ipairs(winners) do names[#names + 1] = r.name end
    local text = #winners == 1 and CUI.Lf("Roll winner: %1$s (%2$d)", names[1], winners[1].roll)
        or CUI.Lf("Roll tie at %1$d between %2$s. Please roll again.", winners[1].roll, (table.concat(names, ", "):gsub(", ([^,]+)$", " and %1")))
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    send(text, IsInRaid() and "RAID" or "PARTY")
    -- A tie: the tied players roll again on a fresh list, and only they count.
    if #winners > 1 then
        tieOnly = {}
        for _, name in ipairs(names) do tieOnly[name] = true end
        wipe(rolls)
        lastAt = GetTime()
    else
        tieOnly = nil
    end
    if Refresh then Refresh() end
end

local function Clear()
    wipe(rolls)
    tieOnly = nil
    if Refresh then Refresh() end
end

-------------------------------------------------------------------------------
--  Window
-------------------------------------------------------------------------------
local WIN_W = 240

local function Line(index)
    local line = lines[index]
    if line then return line end
    line = CreateFrame("Frame", nil, window)
    line:SetHeight(Kit.ROW_H - 4)
    line:SetPoint("TOPLEFT", 10, -(Kit.HEADER_H + 6) - (index - 1) * (Kit.ROW_H - 4))
    line:SetPoint("RIGHT", -10, 0)
    line.roll = line:CreateFontString(nil, "OVERLAY")
    Kit.Font(line.roll, Kit.TEXT_SIZE, "essentials")
    line.roll:SetPoint("LEFT")
    line.roll:SetWidth(30)
    line.roll:SetJustifyH("RIGHT")
    line.name = line:CreateFontString(nil, "OVERLAY")
    Kit.Font(line.name, Kit.TEXT_SIZE, "essentials")
    line.name:SetPoint("LEFT", line.roll, "RIGHT", 8, 0)
    line.name:SetPoint("RIGHT")
    line.name:SetJustifyH("LEFT")
    lines[index] = line
    return line
end

function Refresh()
    if not (window and window:IsShown()) then return end
    local P = Kit.Palette
    local list = Ranked()
    local winners = Winners()
    local best = winners[1] and winners[1].roll
    local count = math.min(#list, SHOWN)
    for i = 1, count do
        local r = list[i]
        local line = Line(i)
        line.roll:SetText(r.roll)
        line.name:SetText(r.why and ("%s  (%s)"):format(r.name, r.why) or r.name)
        local colour = r.why and P.muted or (r.roll == best and P.green or P.text)
        line.roll:SetTextColor(colour[1], colour[2], colour[3])
        line.name:SetTextColor(colour[1], colour[2], colour[3])
        line:Show()
    end
    for i = count + 1, #lines do lines[i]:Hide() end
    window.empty:SetShown(count == 0)
    window.announce:SetEnabled(#winners > 0 and IsInGroup())
    window:SetHeight(Kit.HEADER_H + 12 + math.max(count, 1) * (Kit.ROW_H - 4) + 34)
end

local function Build()
    window = Kit.Window("CludesUIRollTracker", WIN_W, 120, CUI.L("Rolls"), { key = "essentials", special = false })
    window:SetPoint("CENTER", 300, 60)
    window.empty = window:CreateFontString(nil, "OVERLAY")
    Kit.Font(window.empty, Kit.SMALL_SIZE, "essentials")
    window.empty:SetPoint("TOPLEFT", 10, -(Kit.HEADER_H + 8))
    window.empty:SetText(CUI.L("No rolls yet. Type /roll to roll."))
    local muted = Kit.Palette.muted
    window.empty:SetTextColor(muted[1], muted[2], muted[3])
    window.announce = Kit.Button(window, CUI.L("Announce"), 105, 22, Announce, { key = "essentials", tip = CUI.L("Say the winner (or a tie) in group chat.") })
    window.announce:SetPoint("BOTTOMLEFT", 10, 8)
    window.clear = Kit.Button(window, CUI.L("Clear"), 105, 22, Clear, { key = "essentials" })
    window.clear:SetPoint("BOTTOMRIGHT", -10, 8)
    window:HookScript("OnShow", Refresh)
    window:Hide()
end

local function Open()
    if not window then Build() end
    window:Show()
    Refresh()
end

local function Toggle()
    if window and window:IsShown() then window:Hide() else Open() end
end

SLASH_CUIROLLS1 = "/croll"
SlashCmdList.CUIROLLS = Toggle

local events = CreateFrame("Frame")
events:SetScript("OnEvent", OnSystem)

local function Apply()
    events:UnregisterAllEvents()
    if Enabled() then events:RegisterEvent("CHAT_MSG_SYSTEM") end
end

CUI._RollTracker = {
    Get = Get, Cfg = Cfg, Apply = Apply, Ranked = Ranked, Winners = Winners, Announce = Announce, Clear = Clear,
    Open = Open, Toggle = Toggle, Window = function() return window end,
}

F.Start(Apply)
