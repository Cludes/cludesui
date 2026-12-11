if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_GroupInspect.lua  (WoW Forever only)
--  Group Inspect: one window with everyone in your party or raid: class,
--  level, item level and the enchantable slots they have left bare. Open it
--  with /cinspect or from Forever Tools > General. Click a row to open the
--  game's own inspect window on that player (gear and talents in full).
--
--  The game inspects one player at a time, so the window asks for each in
--  turn, a second and a half apart, and only players in range answer. What
--  it learns is kept for the session, so reopening the window is instant.
-------------------------------------------------------------------------------
local _, module = ...

local PACE = 1.5
-- Classic-era enchantable slots and their names.
local ENCHANT_SLOTS = {
    [5] = "Chest",
    [7] = "Legs",
    [8] = "Feet",
    [9] = "Wrist",
    [10] = "Hands",
    [15] = "Back",
    [16] = "Main Hand",
}

local cache = {} -- guid -> { name, class, level, ilvl, bare = {...}, when }
local queue, asking = {}, nil
local window, rows = nil, {}

local function Secret(val) return issecretvalue and issecretvalue(val) end

local function Members()
    local result = {}
    if IsInRaid() then
        for index = 1, GetNumGroupMembers() do
            result[#result + 1] = "raid" .. index
        end
    else
        result[1] = "player"
        for index = 1, GetNumSubgroupMembers() do
            result[#result + 1] = "party" .. index
        end
    end
    return result
end

local OFF_HAND, ARMOR, SHIELD = 17, 4, 6 -- an off-hand shield takes an enchant too
local RANGED = 18 -- a hunter's bow, gun or crossbow takes a scope

local function BareSlots(unitToken)
    local bare = {}
    local slots = ENCHANT_SLOTS
    local offHand = GetInventoryItemLink(unitToken, OFF_HAND)
    if offHand and not Secret(offHand) then
        local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(offHand)
        if classID == ARMOR and subclassID == SHIELD then
            slots = CopyTable(ENCHANT_SLOTS)
            slots[OFF_HAND] = "Shield"
        end
    end
    -- Only hunters: other classes' wands and thrown weapons take no scope.
    local _, class = UnitClass(unitToken)
    if class == "HUNTER" then
        if slots == ENCHANT_SLOTS then slots = CopyTable(ENCHANT_SLOTS) end
        slots[RANGED] = "Ranged"
    end
    for slot, name in pairs(slots) do
        local itemLink = GetInventoryItemLink(unitToken, slot)
        if itemLink and not Secret(itemLink) then
            local enchant = itemLink:match("item:%d+:(%d*)")
            if enchant == nil or enchant == "" or enchant == "0" then bare[#bare + 1] = CUI.L(name) end
        end
    end
    table.sort(bare)
    return bare
end

local function Read(unitToken)
    local unitGuid = UnitGUID(unitToken)
    if not unitGuid or Secret(unitGuid) then return end
    local _, class = UnitClass(unitToken)
    local ilvl
    if UnitIsUnit(unitToken, "player") then
        local _, equipped = GetAverageItemLevel()
        ilvl = equipped
    elseif C_PaperDollInfo and C_PaperDollInfo.GetInspectItemLevel then
        ilvl = C_PaperDollInfo.GetInspectItemLevel(unitToken)
    end
    if Secret(ilvl) then ilvl = nil end
    cache[unitGuid] = {
        name = UnitName(unitToken),
        class = class,
        level = UnitLevel(unitToken),
        ilvl = ilvl,
        bare = BareSlots(unitToken),
        when = GetTime(),
        score = module.GearScore and CludesUI._GearScore.Get("enabled") and module.GearScore.Unit(unitToken) or nil,
    }
end

local Refresh

local function AskNext()
    asking = nil
    while #queue > 0 do
        local unitToken = table.remove(queue, 1)
        if UnitExists(unitToken) and UnitIsConnected(unitToken) then
            if UnitIsUnit(unitToken, "player") then
                Read(unitToken)
            elseif CanInspect(unitToken, false) and not InCombatLockdown() and not Secret(UnitGUID(unitToken)) then
                asking = { unit = unitToken, guid = UnitGUID(unitToken) }
                NotifyInspect(unitToken)
                C_Timer.After(PACE, function()
                    if asking and asking.unit == unitToken then AskNext() end -- no answer: move on
                end)
                return
            end
        end
    end
    if Refresh then Refresh() end
end

local function ScanGroup()
    wipe(queue)
    for _, unitToken in ipairs(Members()) do
        queue[#queue + 1] = unitToken
    end
    if not asking then AskNext() end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("INSPECT_READY")
eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
eventFrame:SetScript("OnEvent", function(_, evt, unitGuid)
    if evt == "GROUP_ROSTER_UPDATE" then
        if window and window:IsShown() then ScanGroup() end
        return
    end
    if not (asking and asking.guid == unitGuid) then return end
    local unitToken = asking.unit
    Read(unitToken)
    -- Leave the game's own inspect window alone if the player opened it.
    if not (InspectFrame and InspectFrame:IsShown()) then ClearInspectPlayer() end
    if Refresh then Refresh() end
    C_Timer.After(PACE, function()
        if asking and asking.guid == unitGuid then AskNext() end
    end)
end)

-------------------------------------------------------------------------------
--  Window
-------------------------------------------------------------------------------
local ROW_H = 18

local function Build()
    if window then return end
    window = CUI.Kit.Window("CludesUIGroupInspect", 460, 60, CUI.L("Group Inspect"), { key = "essentials" })
    window:Hide()
end

local function Row(index)
    local row = rows[index]
    if not row then
        row = CreateFrame("Button", nil, window)
        row:SetSize(440, ROW_H)
        row.text = row:CreateFontString(nil, "OVERLAY")
        CUI.Kit.Font(row.text, 12, "essentials")
        row.text:SetPoint("LEFT")
        row.text:SetJustifyH("LEFT")
        row.text:SetWidth(440)
        row.text:SetWordWrap(false)
        local highlight = row:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints()
        highlight:SetColorTexture(1, 1, 1, 0.06)
        row:SetScript("OnClick", function(self)
            if self.unit and UnitExists(self.unit) and CanInspect(self.unit, true) then
                InspectUnit(self.unit)
            end
        end)
        rows[index] = row
    end
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", window, "TOPLEFT", 10, -(CUI.Kit.HEADER_H + 6) - (index - 1) * ROW_H)
    row:Show()
    return row
end

Refresh = function()
    if not (window and window:IsShown()) then return end
    local entries = {}
    for _, unitToken in ipairs(Members()) do
        local unitGuid = UnitGUID(unitToken)
        local c = unitGuid and not Secret(unitGuid) and cache[unitGuid]
        local _, class = UnitClass(unitToken)
        local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        local name = UnitName(unitToken) or "?"
        if color then name = color:WrapTextInColorCode(name) end
        local text
        if c then
            text = CUI.Lf("%s  |cff9aa6b2%d|r  %s", 
                name,
                c.level or 0,
                c.ilvl and CUI.Lf("Item Level %.1f", c.ilvl) or ("|cff9aa6b2" .. CUI.L("Item Level ?") .. "|r")
            )
            if c.score then
                text = text .. "  " .. CUI.L("Gear Score") .. " " .. module.GearScore.Text(c.score, c.level)
            end
            if #c.bare > 0 then
                text = text .. "  |cffffb040" .. CUI.L("No enchant:") .. " " .. table.concat(c.bare, ", ") .. "|r"
            end
        else
            text = name .. "  |cff9aa6b2" .. CUI.L("Out of range, or not asked yet") .. "|r"
        end
        entries[#entries + 1] = { unit = unitToken, text = text, ilvl = c and c.ilvl or -1 }
    end
    table.sort(entries, function(a, b) return a.ilvl > b.ilvl end)
    for index, entry in ipairs(entries) do
        local row = Row(index)
        row.unit = entry.unit
        row.text:SetText(entry.text)
    end
    for index = #entries + 1, #rows do
        rows[index]:Hide()
    end
    window:SetHeight(CUI.Kit.HEADER_H + 14 + #entries * ROW_H)
end

function module.ShowGroupInspect()
    Build()
    window:Show()
    Refresh()
    ScanGroup()
end

CUI._GroupInspect = { Show = module.ShowGroupInspect }

SLASH_CUIGROUPINSPECT1 = "/cinspect"
SlashCmdList.CUIGROUPINSPECT = function()
    if window and window:IsShown() then
        window:Hide()
    else
        module.ShowGroupInspect()
    end
end
