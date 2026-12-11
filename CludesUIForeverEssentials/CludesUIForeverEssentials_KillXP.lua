if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_KillXP.lua  (WoW Forever only)
--  Kill XP on Tooltips: a creature's tooltip says the experience you got the
--  last time you killed one at your level, and about how many like it you
--  need for your next level: "Kill XP: 320 (~42 to level)". Learned from the
--  game's own "dies, you gain N experience" line, so it is what Forever really
--  gives (group share included, rested bonus not), never a formula. The kill
--  count counts your rested XP, which doubles kills until it runs out. Kept
--  per character and forgotten on each new level.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("killXPTip", { enabled = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

-- "%s dies, you gain %d experience." capturing the mob and the amount.
local pattern
local function Pattern()
    if pattern then return pattern end
    local fmt = COMBATLOG_XPGAIN_FIRSTPERSON
    if type(fmt) ~= "string" or not fmt:find("%d", 1, true) then fmt = "%s dies, you gain %d experience." end
    fmt = fmt:gsub("%.$", "")
    pattern = "^" .. fmt:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
    return pattern
end

local function Mine()
    CludesUIDB.killXP = CludesUIDB.killXP or {}
    local guid = UnitGUID("player") or "?"
    local level = UnitLevel("player") or 0
    local entry = CludesUIDB.killXP[guid]
    if not entry or entry.level ~= level then
        entry = { level = level, mobs = {} }
        CludesUIDB.killXP[guid] = entry
    end
    return entry
end

-- The rested part of the line, "(+45 exp Rested bonus)": the word between the
-- two %s of the game's own format, " exp " in English.
local restedPattern
local function RestedPattern()
    if restedPattern then return restedPattern end
    local fmt = COMBATLOG_XPGAIN_EXHAUSTION1
    local word = type(fmt) == "string" and fmt:match("%(%%s(.-)%%s") or " exp "
    restedPattern = "%(%+(%d+)" .. word:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0")
    return restedPattern
end

local function Note(message)
    message = Plain(message)
    if type(message) ~= "string" then return end
    local name, xp = message:match(Pattern())
    xp = tonumber(xp)
    if not (name and xp) then return end
    xp = xp - (tonumber(message:match(RestedPattern())) or 0)
    if xp > 0 then Mine().mobs[name] = xp end
end

-- Kills of `xp` each to cover `left`, with the rested pool doubling each
-- kill (by up to its own XP) until the pool runs out.
local function KillsToLevel(left, xp, rested)
    rested = math.max(0, rested or 0)
    local doubled = math.floor(rested / xp) -- kills that get the full bonus
    if doubled * 2 * xp >= left then return math.ceil(left / (2 * xp)) end
    left = left - doubled * 2 * xp
    rested = rested - doubled * xp
    -- One kill takes what is left of the pool, then plain kills.
    if rested > 0 then
        doubled = doubled + 1
        left = left - xp - rested
    end
    if left <= 0 then return doubled end
    return doubled + math.ceil(left / xp)
end

-- The tooltip line for a creature by name, or nil.
local function Line(name)
    local xp = name and Mine().mobs[name]
    if not xp then return nil end
    local left = (UnitXPMax("player") or 0) - (UnitXP("player") or 0)
    local text = CUI.Lf("Kill XP: %d", xp)
    if left > 0 then
        local rested = Plain(GetXPExhaustion and GetXPExhaustion()) or 0
        text = text .. " " .. CUI.Lf("(~%d to level)", KillsToLevel(left, xp, rested))
    end
    return text
end

local hooked = false
local function Hook()
    if hooked or not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall) then return end
    hooked = true
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tip)
        if not Enabled() or tip ~= GameTooltip or (tip.IsForbidden and tip:IsForbidden()) then return end
        local _, unit = tip:GetUnit()
        if not unit or (issecretvalue and issecretvalue(unit)) or UnitIsPlayer(unit) then return end
        local text = Line(Plain(UnitName(unit)))
        if text then tip:AddLine(text, 0.6, 0.4, 0.85) end
    end)
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, _, message) Note(message) end)

local function Apply()
    events:UnregisterAllEvents()
    if not Enabled() then return end
    Hook()
    events:RegisterEvent("CHAT_MSG_COMBAT_XP_GAIN")
end

CUI._KillXP = { Get = Get, Cfg = Cfg, Apply = Apply, Line = Line, Note = Note }

F.Start(Apply)
