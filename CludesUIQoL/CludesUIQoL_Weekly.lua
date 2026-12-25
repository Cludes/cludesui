if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
if CludesUI and CludesUI.IS_FOREVER then return end -- retail only: no Great Vault or keystones on WoW Forever
-------------------------------------------------------------------------------
--  CludesUIQoL_Weekly.lua - Weekly Overview: every character's week in one
--  window (/cweek). Off by default (CludesUIDB.weekly.enabled).
--
--  While on, each character writes down its item level, keystone, Great Vault
--  progress, raid lockouts, crests and gold in CludesUIDB.weekly.chars (by
--  player GUID), at login and logout and when the game says they changed. The
--  window shows them side by side. What the weekly reset clears is cleared for
--  characters not seen since, and one that had unlocked a vault slot is marked
--  as having a reward waiting. Right-click a row to forget that character.
-------------------------------------------------------------------------------
local CUI = CludesUI

local WIDTH = 760
local ROW_H = 22
local TOP = 58 -- where the first row starts
local COLUMNS = {
    { key = "name", title = "Character", x = 10, width = 150 },
    { key = "ilvl", title = "Item Level", x = 165, width = 70 },
    { key = "keystone", title = "Keystone", x = 240, width = 170 },
    { key = "vault", title = "Vault: Raid / M+ / World", x = 415, width = 150 },
    { key = "lockouts", title = "Lockouts", x = 570, width = 60 },
    { key = "gold", title = "Gold", x = 640, width = 110 },
}

-- enum: the game's name for the row (Enum.WeeklyRewardChestThresholdType).
local VAULT_KINDS = {
    { key = "raid", label = "Raid", enum = "Raid" },
    { key = "dungeon", label = "Mythic+", enum = "Activities" },
    { key = "world", label = "World", enum = "World" },
}

local eventFrame = CreateFrame("Frame")
local window
local rows = {}
local myGuid

local function Cfg()
    CludesUIDB.weekly = CludesUIDB.weekly or {}
    return CludesUIDB.weekly
end

local function Enabled() return CludesUIDB and CludesUIDB.weekly and CludesUIDB.weekly.enabled == true end

local function MaxOnly()
    local saved = CludesUIDB and CludesUIDB.weekly
    return not saved or saved.maxOnly ~= false
end

local function Chars()
    local cfg = Cfg()
    cfg.chars = cfg.chars or {}
    return cfg.chars
end

-------------------------------------------------------------------------------
--  Recording this character
-------------------------------------------------------------------------------
local function ReadVault(entry)
    local all = C_WeeklyRewards.GetActivities()
    if type(all) ~= "table" or #all == 0 then return end -- not loaded: keep what is stored
    local vault = {}
    local kinds = Enum.WeeklyRewardChestThresholdType
    for _, group in ipairs(VAULT_KINDS) do
        local slots = {}
        for _, activity in ipairs(all) do
            if activity.type == kinds[group.enum] then
                slots[#slots + 1] = {
                    index = activity.index,
                    progress = activity.progress,
                    threshold = activity.threshold,
                    level = activity.level,
                }
            end
        end
        table.sort(slots, function(a, b) return (a.index or 0) < (b.index or 0) end)
        vault[group.key] = slots
    end
    entry.vault = vault
end

local function ReadLockouts(entry)
    local list = {}
    local now = time()
    for index = 1, GetNumSavedInstances() do
        local name, _, reset, _, locked, extended, _, _, _, difficulty, total, done =
            GetSavedInstanceInfo(index)
        if (locked or extended) and name then
            list[#list + 1] = {
                name = name,
                difficulty = difficulty,
                done = done,
                total = total,
                expires = now + (reset or 0),
            }
        end
    end
    entry.lockouts = list
end

local function ReadCrests(entry)
    local data = _G.CUIUpgCalc and _G.CUIUpgCalc.Data
    if not (data and data.tracks) then return end
    local crests = {}
    for _, track in ipairs(data.trackOrder) do
        local currency = C_CurrencyInfo.GetCurrencyInfo(data.tracks[track].currID)
        if currency then crests[track] = currency.quantity end
    end
    entry.crests = crests
end

local function Record()
    if not Enabled() then return end
    local guid = UnitGUID("player")
    local name = UnitName("player")
    if not (guid and name) then return end
    myGuid = guid
    local chars = Chars()
    local entry = chars[guid] or {}
    chars[guid] = entry
    local now = time()
    -- A new week: what was stored for the last one no longer holds.
    if entry.weekEnd and entry.weekEnd <= now then
        entry.vault, entry.keystone = nil, nil
    end
    entry.name, entry.realm = name, GetRealmName()
    entry.class = select(2, UnitClass("player"))
    local level = UnitLevel("player")
    if level and level > 0 then entry.level = level end
    local _, equipped = GetAverageItemLevel()
    if equipped and equipped > 0 then entry.ilvl = equipped end
    entry.gold = GetMoney()
    local reset = C_DateAndTime.GetSecondsUntilWeeklyReset()
    if reset and reset > 0 then entry.weekEnd = now + reset end
    local keyMap = C_MythicPlus.GetOwnedKeystoneChallengeMapID()
    local keyLevel = C_MythicPlus.GetOwnedKeystoneLevel()
    if keyMap and keyLevel and keyLevel > 0 then
        entry.keystone = { name = C_ChallengeMode.GetMapUIInfo(keyMap), level = keyLevel }
    end
    entry.reward = C_WeeklyRewards.HasAvailableRewards() and true or nil
    ReadVault(entry)
    ReadLockouts(entry)
    ReadCrests(entry)
    entry.seen = now
end

-------------------------------------------------------------------------------
--  What a stored character looks like now
-------------------------------------------------------------------------------
local function UnlockedSlots(slots)
    local unlocked = 0
    for _, slot in ipairs(slots or {}) do
        if (slot.threshold or 0) > 0 and (slot.progress or 0) >= slot.threshold then
            unlocked = unlocked + 1
        end
    end
    return unlocked
end

local function View(guid, entry)
    local now = time()
    local past = entry.weekEnd and entry.weekEnd <= now
    local view = {
        guid = guid,
        entry = entry,
        ilvl = entry.ilvl or 0,
        lockouts = {},
    }
    if past then
        for _, group in ipairs(VAULT_KINDS) do
            if UnlockedSlots(entry.vault and entry.vault[group.key]) > 0 then view.reward = true end
        end
        view.reward = view.reward or entry.reward
    else
        view.vault, view.keystone, view.reward = entry.vault, entry.keystone, entry.reward
    end
    for _, lock in ipairs(entry.lockouts or {}) do
        if (lock.expires or 0) > now then view.lockouts[#view.lockouts + 1] = lock end
    end
    return view
end

local function Views()
    local list = {}
    local minLevel = MaxOnly() and (GetMaxLevelForPlayerExpansion() or 0) or 0
    for guid, entry in pairs(Chars()) do
        -- The character being played is always listed.
        if guid == myGuid or (entry.level or 0) >= minLevel then list[#list + 1] = View(guid, entry) end
    end
    table.sort(list, function(a, b)
        if (a.guid == myGuid) ~= (b.guid == myGuid) then return a.guid == myGuid end
        if a.ilvl ~= b.ilvl then return a.ilvl > b.ilvl end
        return (a.entry.name or "") < (b.entry.name or "")
    end)
    return list
end

local function GoldText(copper)
    local gold = math.floor((copper or 0) / 10000)
    local text = tostring(gold)
    repeat
        local count
        text, count = text:gsub("^(%d+)(%d%d%d)", "%1,%2")
    until count == 0
    return text .. "g"
end

local function VaultText(view)
    if view.reward then return "|cff5ec46b" .. CUI.L("Reward waiting") .. "|r" end
    if not view.vault then return "|cffa3adb5-|r" end
    local parts = {}
    for _, group in ipairs(VAULT_KINDS) do
        parts[#parts + 1] = UnlockedSlots(view.vault[group.key]) .. "/3"
    end
    return table.concat(parts, "  ")
end

local function CellText(key, view)
    local entry = view.entry
    if key == "name" then return entry.name or "?" end
    if key == "ilvl" then return entry.ilvl and ("%.1f"):format(entry.ilvl) or "-" end
    if key == "keystone" then
        local stone = view.keystone
        return stone and ("+" .. stone.level .. " " .. (stone.name or "")) or "-"
    end
    if key == "vault" then return VaultText(view) end
    if key == "lockouts" then return #view.lockouts > 0 and tostring(#view.lockouts) or "-" end
    return GoldText(entry.gold)
end

local function RowTooltip(view)
    local entry = view.entry
    local lines = { (entry.name or "?") .. " - " .. (entry.realm or "") }
    if view.reward then lines[#lines + 1] = CUI.L("A Great Vault reward is waiting.") end
    for _, group in ipairs(VAULT_KINDS) do
        local slots = view.vault and view.vault[group.key]
        if slots and #slots > 0 then
            local parts = {}
            for _, slot in ipairs(slots) do
                parts[#parts + 1] = math.min(slot.progress or 0, slot.threshold or 0)
                    .. "/"
                    .. (slot.threshold or 0)
            end
            lines[#lines + 1] = CUI.L(group.label) .. ": " .. table.concat(parts, "  ")
        end
    end
    for _, lock in ipairs(view.lockouts) do
        lines[#lines + 1] = ("%s (%s) %d/%d"):format(
            lock.name,
            lock.difficulty or "",
            lock.done or 0,
            lock.total or 0
        )
    end
    local data = _G.CUIUpgCalc and _G.CUIUpgCalc.Data
    if data and entry.crests then
        for _, track in ipairs(data.trackOrder) do
            if (entry.crests[track] or 0) > 0 then
                lines[#lines + 1] = data.tracks[track].crestName .. ": " .. entry.crests[track]
            end
        end
    end
    lines[#lines + 1] = CUI.COLOR_CODES.DIM .. CUI.L("Right-click to forget this character.") .. "|r"
    return table.concat(lines, "\n")
end

-------------------------------------------------------------------------------
--  The window
-------------------------------------------------------------------------------
local Refresh

local function NewRow(index)
    local row = CreateFrame("Button", nil, window)
    row:SetSize(WIDTH - 2, ROW_H)
    row:SetPoint("TOPLEFT", window, "TOPLEFT", 1, -(TOP + (index - 1) * ROW_H))
    row:RegisterForClicks("RightButtonUp")
    local hover = row:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.07)
    row.cells = {}
    for _, column in ipairs(COLUMNS) do
        local cell = row:CreateFontString(nil, "OVERLAY")
        CUI.Kit.Font(cell, CUI.Kit.TEXT_SIZE, "extras")
        cell:SetPoint("LEFT", row, "LEFT", column.x - 1, 0)
        cell:SetWidth(column.width)
        cell:SetJustifyH("LEFT")
        cell:SetWordWrap(false)
        row.cells[column.key] = cell
    end
    row:SetScript(
        "OnEnter",
        function(self) CUI.ShowWidgetTooltip(self, RowTooltip(self.view), { justify = "LEFT" }) end
    )
    row:SetScript("OnLeave", function() CUI.HideWidgetTooltip() end)
    row:SetScript("OnClick", function(self)
        CUI.HideWidgetTooltip()
        Chars()[self.view.guid] = nil
        Refresh()
    end)
    rows[index] = row
    return row
end

Refresh = function()
    if not (window and window:IsShown()) then return end
    local views = Views()
    for index, view in ipairs(views) do
        local row = rows[index] or NewRow(index)
        row.view = view
        for _, column in ipairs(COLUMNS) do
            row.cells[column.key]:SetText(CellText(column.key, view))
        end
        local color = CUI.GetClassColor(view.entry.class)
        row.cells.name:SetTextColor(color.r, color.g, color.b)
        row:Show()
    end
    for index = #views + 1, #rows do
        rows[index]:Hide()
    end
    window.empty:SetShown(#views == 0)
    window:SetHeight(TOP + math.max(#views, 1) * ROW_H + 8)
end

local function Build()
    local Kit = CUI.Kit
    window = Kit.Window("CludesUIWeeklyOverview", WIDTH, 120, CUI.L("Weekly Overview"), { key = "extras" })
    for _, column in ipairs(COLUMNS) do
        local head = window:CreateFontString(nil, "OVERLAY")
        Kit.Font(head, Kit.SMALL_SIZE, "extras")
        head:SetPoint("TOPLEFT", window, "TOPLEFT", column.x, -36)
        head:SetTextColor(Kit.Palette.muted[1], Kit.Palette.muted[2], Kit.Palette.muted[3])
        head:SetText(CUI.L(column.title))
    end
    window.empty = window:CreateFontString(nil, "OVERLAY")
    Kit.Font(window.empty, Kit.TEXT_SIZE, "extras")
    window.empty:SetPoint("TOPLEFT", window, "TOPLEFT", 10, -TOP - 4)
    window.empty:SetText(CUI.L("Log into your max level characters to list them here."))
    window:Hide()
end

local function Toggle()
    if not Enabled() then
        CUI.Print(
            CUI.COLOR_CODES.BRAND
                .. "CludesUI:|r "
                .. CUI.L("Turn on Weekly Overview under Utilities, QoL to use /cweek.")
        )
        return
    end
    if not window then Build() end
    if window:IsShown() then
        window:Hide()
        return
    end
    Record()
    window:Show()
    Refresh()
end

-------------------------------------------------------------------------------
--  Events and options
-------------------------------------------------------------------------------
local EVENTS = {
    "PLAYER_LOGOUT",
    "WEEKLY_REWARDS_UPDATE",
    "UPDATE_INSTANCE_INFO",
    "CHALLENGE_MODE_COMPLETED",
}

local function Apply()
    eventFrame:UnregisterAllEvents()
    if not Enabled() then
        if window then window:Hide() end
        return
    end
    for _, event in ipairs(EVENTS) do
        eventFrame:RegisterEvent(event)
    end
    Record()
    -- The lockout list arrives with UPDATE_INSTANCE_INFO once asked for.
    RequestRaidInfo()
    Refresh()
end

eventFrame:SetScript("OnEvent", function()
    Record()
    Refresh()
end)

CUI._Weekly =
    { Cfg = Cfg, Enabled = Enabled, MaxOnly = MaxOnly, Apply = Apply, Refresh = Refresh, Toggle = Toggle }

SLASH_CUIWEEK1 = "/cweek"
SlashCmdList.CUIWEEK = Toggle

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_ENTERING_WORLD")
boot:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    -- The vault, keystone and item level are not ready the moment the world is.
    C_Timer.After(5, Apply)
end)
