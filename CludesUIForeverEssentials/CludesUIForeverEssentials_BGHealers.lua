if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_BGHealers.lua  (WoW Forever only)
--  Healer Marks in Battlegrounds (off by default): a healer icon above the
--  nameplate of each enemy healer. Healers are read from the scoreboard
--  every ten seconds (healing done at least twice their damage, and over
--  3,000), never the combat log, so a healer shows once they have healed.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("bgHealers", { enabled = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local SCAN_EVERY = 10
local MIN_HEALING = 3000
local ICON_SIZE = 22

local healers = {} -- short name -> true
local icons = setmetatable({}, { __mode = "k" }) -- plate -> texture

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end
local function Short(name) return (name:gsub("%-.*$", "")) end

local function InBattleground()
    local _, kind = IsInInstance()
    return kind == "pvp"
end

-- Enemy healers from the scoreboard (faction 0 Horde, 1 Alliance).
local function Scan()
    wipe(healers)
    if not (C_PvP and C_PvP.GetScoreInfo) then return end
    local enemy = UnitFactionGroup("player") == "Horde" and 1 or 0
    for i = 1, GetNumBattlefieldScores() or 0 do
        local info = C_PvP.GetScoreInfo(i)
        local name = info and Plain(info.name)
        local healing, damage = info and Plain(info.healingDone), info and Plain(info.damageDone)
        if name and info.faction == enemy and healing and damage and healing >= MIN_HEALING and healing >= damage * 2 then
            healers[Short(name)] = true
        end
    end
end

local function Icon(plate)
    local tex = icons[plate]
    if not tex then
        tex = plate:CreateTexture(nil, "OVERLAY", nil, 7)
        tex:SetSize(ICON_SIZE, ICON_SIZE)
        tex:SetPoint("BOTTOM", plate, "TOP", 0, 2)
        tex:SetAtlas("roleicon-tiny-healer")
        icons[plate] = tex
    end
    return tex
end

local function Mark(unit)
    if not unit or (issecretvalue and issecretvalue(unit)) then return end
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    if not plate or (plate.IsForbidden and plate:IsForbidden()) then return end
    local name = Plain(UnitName(unit))
    local show = Enabled() and InBattleground() and name and healers[name] and UnitIsPlayer(unit) and UnitIsEnemy("player", unit)
    if show then
        Icon(plate):Show()
    elseif icons[plate] then
        icons[plate]:Hide()
    end
end

local function MarkAll()
    for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
        local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
        if unit then Mark(unit) end
    end
end

local ticker
local function StartScanning()
    if ticker then return end
    ticker = C_Timer.NewTicker(SCAN_EVERY, function()
        if RequestBattlefieldScoreData then RequestBattlefieldScoreData() end
    end)
end

local function StopScanning()
    if ticker then ticker:Cancel() end
    ticker = nil
    wipe(healers)
    MarkAll()
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_ENTERING_WORLD" then
        if InBattleground() then StartScanning() else StopScanning() end
    elseif event == "UPDATE_BATTLEFIELD_SCORE" then
        if InBattleground() then
            Scan()
            MarkAll()
        end
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        Mark(unit)
    end
end)

local function Apply()
    events:UnregisterAllEvents()
    if not Enabled() then
        StopScanning()
        return
    end
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("UPDATE_BATTLEFIELD_SCORE")
    events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
    if InBattleground() then StartScanning() end
end

CUI._BGHealers = { Get = Get, Cfg = Cfg, Apply = Apply, Scan = Scan, Mark = Mark, Healers = function() return healers end }

F.Start(Apply)
