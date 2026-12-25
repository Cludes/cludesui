if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_RunLog.lua  (WoW Forever only)
--  Dungeon Runs (/cruns, or Forever Tools > Dungeons): this character's last
--  runs from the Instance Tracker, newest first, one row each: when, where,
--  the time (green for a clear, the accent for your best clear there),
--  bosses, deaths and wipes, the gold made and what the loot is worth.
--  Hover a run for its bosses with their kill times, the party and the
--  notable loot. Read only: the runs are the Instance Tracker's.
-------------------------------------------------------------------------------
local _, module = ...
local Kit = CUI.Kit

local WIN_W = 600
local PAD = 10
local SHOWN = 20
-- Column x offsets (from the row's left) and widths.
local COLS = {
    { key = "when", x = 0, w = 86 },
    { key = "name", x = 90, w = 170 },
    { key = "time", x = 264, w = 56, right = true },
    { key = "bosses", x = 326, w = 44, right = true },
    { key = "deaths", x = 376, w = 56, right = true },
    { key = "gold", x = 438, w = 70, right = true },
    { key = "loot", x = 510, w = 70, right = true },
}

local window, headRow, summary, hint
local rows = {}

local function Tracker() return CUI._InstanceTracker end
local function Runs()
    local IT = Tracker()
    return IT and IT.Runs and IT.Runs() or {}
end

local function Clock(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    if seconds >= 3600 then
        return ("%d:%02d:%02d"):format(math.floor(seconds / 3600), math.floor(seconds % 3600 / 60), seconds % 60)
    end
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

-- Gold to the nearest silver ("1g 15s"), copper only under a silver.
local function Coins(copper)
    copper = math.floor(copper or 0)
    if copper <= 0 then return "" end
    if copper >= 100 then copper = copper - copper % 100 end
    local Fn = GetCoinTextureString or GetMoneyString
    return Fn and Fn(copper) or tostring(copper)
end

local function Hex(color) return CUI.HexColor(color[1], color[2], color[3]) end

-- The loot's worth: the auction price where there is one, else the vendor's.
local function LootWorth(run)
    local auction, vendor = run.auction or 0, run.vendor or 0
    return math.max(auction, vendor)
end

-- Each dungeon's best clear, so its row can stand out.
local function BestClears(list)
    local best = {}
    for _, run in ipairs(list) do
        if run.cleared and (run.seconds or 0) > 0 and (not best[run.name] or run.seconds < best[run.name]) then
            best[run.name] = run.seconds
        end
    end
    return best
end

local function Cell(row, col, size)
    local text = row:CreateFontString(nil, "OVERLAY")
    Kit.Font(text, size or Kit.SMALL_SIZE, "essentials")
    text:SetPoint("LEFT", row, "LEFT", col.x, 0)
    text:SetWidth(col.w)
    text:SetJustifyH(col.right and "RIGHT" or "LEFT")
    text:SetWordWrap(false)
    return text
end

-- The hover card: bosses with their kill times, the party, the loot.
local function ShowRun(owner, run)
    local P = Kit.Palette
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddDoubleLine(run.name or "?", date("%d %b %H:%M", run.start or 0), Kit.Accent())
    if run.cleared then
        GameTooltip:AddLine(CUI.Lf("Cleared in %s.", Clock(run.seconds)), P.green[1], P.green[2], P.green[3])
    elseif run.pulled == false then
        GameTooltip:AddLine(CUI.Lf("Not cleared. %s inside.", Clock(run.seconds)), P.muted[1], P.muted[2], P.muted[3])
    else
        GameTooltip:AddLine(CUI.Lf("Not cleared. %s from the first pull.", Clock(run.seconds)), P.muted[1], P.muted[2], P.muted[3])
    end
    if run.kills and #run.kills > 0 then
        GameTooltip:AddLine(" ")
        for _, kill in ipairs(run.kills) do
            GameTooltip:AddDoubleLine(kill.name or "?", Clock(kill.t), P.text[1], P.text[2], P.text[3], P.muted[1], P.muted[2], P.muted[3])
        end
    end
    if run.party and #run.party > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(CUI.Lf("With %s", table.concat(run.party, ", ")), P.muted[1], P.muted[2], P.muted[3], true)
    end
    if (run.xp or 0) > 0 then
        local Thousands = BreakUpLargeNumbers or tostring
        GameTooltip:AddLine(CUI.Lf("%s experience", Thousands(run.xp)), P.muted[1], P.muted[2], P.muted[3])
    end
    if run.loot and #run.loot > 0 then
        GameTooltip:AddLine(" ")
        for _, link in ipairs(run.loot) do
            GameTooltip:AddLine(link)
        end
    end
    if (run.vendor or 0) > 0 or (run.auction or 0) > 0 then
        GameTooltip:AddLine(" ")
        if (run.vendor or 0) > 0 then GameTooltip:AddDoubleLine(CUI.L("Loot to a vendor"), Coins(run.vendor), P.muted[1], P.muted[2], P.muted[3], 1, 1, 1) end
        if (run.auction or 0) > 0 then GameTooltip:AddDoubleLine(CUI.L("Loot at auction"), Coins(run.auction), P.muted[1], P.muted[2], P.muted[3], 1, 1, 1) end
    end
    GameTooltip:Show()
end

local function Row(index)
    local row = rows[index]
    if row then return row end
    row = CreateFrame("Button", nil, window)
    row:SetHeight(Kit.ROW_H)
    row:SetPoint("TOPLEFT", PAD, -(Kit.HEADER_H + 30 + index * Kit.ROW_H))
    row:SetPoint("RIGHT", -PAD, 0)
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.06)
    row.cells = {}
    for _, col in ipairs(COLS) do
        row.cells[col.key] = Cell(row, col)
    end
    row:SetScript("OnEnter", function(self)
        if self.run then ShowRun(self, self.run) end
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[index] = row
    return row
end

local function Refresh()
    if not (window and window:IsShown()) then return end
    local P = Kit.Palette
    local list = Runs()
    local best = BestClears(list)
    local count = math.min(#list, SHOWN)
    local cleared, gold = 0, 0
    for _, run in ipairs(list) do
        if run.cleared then cleared = cleared + 1 end
        gold = gold + (run.money or 0)
    end
    if #list == 0 then
        summary:SetText(CUI.L("No runs yet. Turn on the Instance Tracker and run a dungeon."))
    else
        local text = CUI.Lf("%1$d runs, %2$d cleared.", #list, cleared)
        if gold > 0 then text = text .. " " .. CUI.Lf("%s made in all.", Coins(gold)) end
        summary:SetText(text)
    end
    headRow:SetShown(count > 0)
    local muted, accent = Hex(P.muted), Kit.AccentHex()
    for index = 1, count do
        local run, row = list[index], Row(index)
        row.run = run
        local c = row.cells
        c.when:SetText(muted .. date("%d %b %H:%M", run.start or 0) .. "|r")
        c.name:SetText(run.name or "?")
        local timeColor = (run.cleared and best[run.name] == run.seconds) and accent
            or run.cleared and Hex(P.green) or muted
        c.time:SetText(timeColor .. Clock(run.seconds) .. "|r")
        c.bosses:SetText(tostring(run.bosses or 0))
        local deaths = tostring(run.deaths or 0)
        if (run.wipes or 0) > 0 then deaths = deaths .. muted .. " / " .. run.wipes .. "|r" end
        c.deaths:SetText(deaths)
        c.gold:SetText(Coins(run.money))
        c.loot:SetText(Coins(LootWorth(run)))
        row:Show()
    end
    for index = count + 1, #rows do
        rows[index]:Hide()
        rows[index].run = nil
    end
    window:SetHeight(Kit.HEADER_H + 30 + (count + 1) * Kit.ROW_H + 34)
end

local function Build()
    local P = Kit.Palette
    window = Kit.Window("CludesUIRunLog", WIN_W, 200, CUI.L("Dungeon Runs"), { key = "essentials" })
    summary = window:CreateFontString(nil, "OVERLAY")
    Kit.Font(summary, Kit.SMALL_SIZE, "essentials")
    summary:SetPoint("TOPLEFT", PAD, -(Kit.HEADER_H + 10))
    summary:SetTextColor(P.text[1], P.text[2], P.text[3])
    -- Column titles over the rows.
    headRow = CreateFrame("Frame", nil, window)
    headRow:SetHeight(Kit.ROW_H)
    headRow:SetPoint("TOPLEFT", PAD, -(Kit.HEADER_H + 30))
    headRow:SetPoint("RIGHT", -PAD, 0)
    local titles = {
        when = CUI.L("When"), name = CUI.L("Dungeon"), time = CUI.L("Time"), bosses = CUI.L("Bosses"),
        deaths = CUI.L("Deaths"), gold = CUI.L("Gold"), loot = CUI.L("Loot"),
    }
    for _, col in ipairs(COLS) do
        local text = Cell(headRow, col)
        text:SetText(titles[col.key])
        text:SetTextColor(P.muted[1], P.muted[2], P.muted[3])
    end
    local rule = headRow:CreateTexture(nil, "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT")
    rule:SetPoint("BOTTOMRIGHT")
    rule:SetColorTexture(P.line[1], P.line[2], P.line[3], 1)
    hint = window:CreateFontString(nil, "OVERLAY")
    Kit.Font(hint, Kit.SMALL_SIZE, "essentials")
    hint:SetPoint("BOTTOMLEFT", PAD, 12)
    hint:SetText(CUI.L("Hover a run for its bosses, party and loot. Deaths / wipes; loot at its auction price where known."))
    hint:SetTextColor(P.muted[1], P.muted[2], P.muted[3])
    window:HookScript("OnShow", Refresh)
    window:Hide()
end

local function Toggle()
    local IT = Tracker()
    if not (window and window:IsShown()) and not (IT and IT.Get("enabled")) and #Runs() == 0 then
        CUI.Print("|cff4cc9f0" .. CUI.L("Dungeon Runs:") .. "|r " .. CUI.L("Turn on the Instance Tracker in Forever Tools > Dungeons first."))
        return
    end
    if not window then Build() end
    window:SetShown(not window:IsShown())
end

SLASH_CUIRUNLOG1 = "/cruns"
SlashCmdList.CUIRUNLOG = Toggle

CUI._RunLog = { Toggle = Toggle, Refresh = Refresh, Window = function() return window end }
module.RunLogRefresh = Refresh
