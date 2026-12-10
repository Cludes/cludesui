if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_CorpseFinder.lua  (WoW Forever only)
--  Corpse Finder (off by default): while you are a ghost out in the world, a
--  line at the top of the screen says how far your corpse is and which way to
--  turn: "Corpse: 85 yards, ahead to the left". Never inside dungeons (the
--  game hides positions there), and it goes when you are alive again.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("corpseFinder", { enabled = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg
local Kit = CUI.Kit

local STEP = 0.2

local function Secret(v) return v ~= nil and issecretvalue and issecretvalue(v) end

local function WorldSpot(map, pos)
    if not (map and pos) or Secret(pos.x) or Secret(pos.y) then return nil end
    local _, world = C_Map.GetWorldPosFromMapPos(map, pos)
    if not world or Secret(world.x) or Secret(world.y) then return nil end
    return world
end

-- Which way to turn for a target at a world bearing, given your facing (both
-- counter-clockwise from north, in radians).
local WAYS = {
    { 1, "ahead" }, { 3, "ahead to the %s" }, { 5, "to the %s" }, { 7, "behind to the %s" }, { 9, "behind" },
}
local function Way(bearing, facing)
    local rel = (bearing - facing + math.pi) % (2 * math.pi) - math.pi
    local eighths = math.abs(rel) / (math.pi / 8)
    local side = rel > 0 and CUI.L("left") or CUI.L("right")
    for _, w in ipairs(WAYS) do
        if eighths < w[1] then return (CUI.L(w[2]):gsub("%%s", side)) end
    end
    return CUI.L("behind")
end

-- Your spot and your corpse's, in world yards. A corpse across a zone border
-- is not on your zone's map, so the parent maps are tried (up to the
-- continent, where both show); world positions agree across them.
local function Spots(map)
    for _ = 1, 4 do
        local corpse = C_DeathInfo.GetCorpseMapPosition(map)
        if corpse then
            return WorldSpot(map, C_Map.GetPlayerMapPosition(map, "player")), WorldSpot(map, corpse)
        end
        local info = C_Map.GetMapInfo(map)
        local parent = info and info.parentMapID
        if not parent or parent == 0 or Secret(parent) then return nil end
        map = parent
    end
    return nil
end

-- "Corpse: 85 yards, ahead to the left", or nil when it cannot be told.
local function Line()
    if IsInInstance() then return nil end
    local map = C_Map.GetBestMapForUnit("player")
    if not map or Secret(map) then return nil end
    if not (C_DeathInfo and C_DeathInfo.GetCorpseMapPosition) then return nil end
    local a, b = Spots(map)
    if not (a and b) then return nil end
    local north, west = b.x - a.x, b.y - a.y
    local yards = math.floor(math.sqrt(north * north + west * west) + 0.5)
    if yards < 5 then return CUI.L("Corpse: right here.") end
    local facing = GetPlayerFacing and GetPlayerFacing()
    local text = CUI.Lf("Corpse: %d yards", yards)
    if facing and not Secret(facing) then text = text .. ", " .. Way(math.atan2(west, north), facing) end
    return text
end

local frame, ticker
local function Frame()
    if frame then return frame end
    frame = CreateFrame("Frame", "CludesUICorpseFinder", UIParent)
    frame:SetSize(360, 24)
    frame:SetPoint("TOP", UIParent, "TOP", 0, -120)
    frame.text = frame:CreateFontString(nil, "OVERLAY")
    Kit.Font(frame.text, 16, "essentials")
    frame.text:SetAllPoints()
    frame.text:SetTextColor(0.75, 0.85, 1)
    frame.text:SetShadowOffset(1, -1)
    frame:Hide()
    return frame
end

local function Tick()
    local text = Enabled() and UnitIsGhost("player") and Line()
    if text then
        Frame().text:SetText(text)
        frame:Show()
    elseif frame then
        frame:Hide()
    end
end

local function Stop()
    if ticker then ticker:Cancel() end
    ticker = nil
    if frame then frame:Hide() end
end

local function Start()
    if ticker then return end
    ticker = C_Timer.NewTicker(STEP, function()
        if not UnitIsGhost("player") then return Stop() end
        Tick()
    end)
    Tick()
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function()
    if UnitIsGhost("player") then Start() else Stop() end
end)

local function Apply()
    events:UnregisterAllEvents()
    if not Enabled() then return Stop() end
    for _, ev in ipairs({ "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_DEAD", "PLAYER_ENTERING_WORLD" }) do
        events:RegisterEvent(ev)
    end
    if UnitIsGhost("player") then Start() end
end

CUI._CorpseFinder = { Get = Get, Cfg = Cfg, Apply = Apply, Line = Line, Way = Way, Frame = function() return frame end }

F.Start(Apply)
