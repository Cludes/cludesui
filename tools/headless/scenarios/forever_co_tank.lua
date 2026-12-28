-- Co-Tank Panel (CludesUIForeverEssentials_CoTank.lua): who it picks (pinned
-- name, raid Main Tank, Tank role, never you), the container on that unit
-- with its cap, the click target, health text (percent, dead, offline), a
-- roster change in combat waiting for it to end, the debuff row off, the
-- panel off, and the settings section on Forever Tools > Dungeons.
local CUI = rawget(_G, "CludesUI")
local CT = CUI._CoTank
OUT:write("== co-tank " .. tostring(CT ~= nil) .. "\n")
if not CT then return end

-- A stand-in container recording what the module asks of it.
local rec = {}
local realCreate = CreateFrame
CreateFrame = function(kind, name, parent, template)
    if kind ~= "AuraContainer" then return realCreate(kind, name, parent, template) end
    local c = realCreate("Frame", name, parent)
    rec.made = (rec.made or 0) + 1
    rec.frame = c
    function c:AddAuraGroup(key, filter, opts)
        rec.group = key .. ":" .. filter
        rec.cap = opts.maxFrameCount
        local b = realCreate("Button", nil, c)
        b.SetIcon = function() end
        b.SetDurationCooldown = function() end
        b.SetApplicationCount = function() end
        b.SetDurationText = function() rec.timer = true end
        opts.initializeFrame(b)
        rec.button = b
    end
    function c:SetAuraGroupMaxFrameCount(_, n) rec.cap = n end
    function c:SetUnit(u) rec.unit = u end
    function c:SetEnabled(on) rec.enabled = on end
    function c:UpdateAllAuras() rec.updates = (rec.updates or 0) + 1 end
    return c
end
C_Secrets = { ShouldAurasBeSecret = function() return false end }

-- The group: tokens -> { name, role, main, class, hp, dead, offline }.
local group, raid, combat = {}, false, false
local function M(token) return group[token] end
IsInGroup = function() return next(group) ~= nil end
IsInRaid = function() return raid end
GetNumGroupMembers = function()
    local n = 0
    for _ in pairs(group) do n = n + 1 end
    return raid and n or n + 1
end
UnitExists = function(u) return M(u) ~= nil end
UnitIsUnit = function(u, other) return other == "player" and M(u) ~= nil and M(u).me == true end
UnitName = function(u) return M(u) and M(u).name or "Me" end
UnitGroupRolesAssigned = function(u) return M(u) and M(u).role or "NONE" end
GetPartyAssignment = function(kind, u) return kind == "MAINTANK" and M(u) ~= nil and M(u).main == true end
UnitClass = function(u) return "Warrior", M(u) and M(u).class or "WARRIOR" end
UnitHealthPercent = function(u) return M(u) and M(u).hp or 0 end
UnitIsDeadOrGhost = function(u) return M(u) ~= nil and M(u).dead == true end
UnitIsConnected = function(u) return not (M(u) and M(u).offline) end
CurveConstants = CurveConstants or { ScaleTo100 = "scale100" }
InCombatLockdown = function() return combat end

local function Show(tag)
    local holder = _G.CludesUICoTank
    local click = _G.CludesUICoTankClick
    local bar = holder and select(1, holder:GetChildren())
    local texts = {}
    if bar then
        for _, r in ipairs({ bar:GetRegions() }) do
            if r.GetText and r:GetText() then texts[#texts + 1] = r:GetText() end
        end
    end
    OUT:write(("== %s: unit=%s shown=%s size=%sx%s | box unit=%s on=%s cap=%s | click=%s | %s\n"):format(tag,
        tostring(CT.Unit()), tostring(holder and holder:IsShown()), tostring(holder and holder:GetWidth()),
        tostring(holder and holder:GetHeight()), tostring(rec.unit), tostring(rec.enabled), tostring(rec.cap),
        tostring(click and click:GetAttribute("unit")), table.concat(texts, " / ")))
end

local c = CT.Cfg()
c.enabled = true
CT.Apply()
Show("on, solo")
OUT:write("== container " .. tostring(rec.group) .. " made=" .. tostring(rec.made) .. " timer=" .. tostring(rec.timer) .. "\n")

group = { party1 = { name = "Healy", role = "HEALER", hp = 90 }, party2 = { name = "Tanko", role = "TANK", class = "PALADIN", hp = 42 } }
HARNESS_FIRE_EVENT("GROUP_ROSTER_UPDATE")
Show("party, Tank role")
group.party2.hp = 17
HARNESS_FIRE_EVENT("UNIT_HEALTH", "party2")
Show("health 17")
group.party2.dead = true
HARNESS_FIRE_EVENT("UNIT_HEALTH", "party2")
Show("dead")
group.party2.dead, group.party2.offline = nil, true
HARNESS_FIRE_EVENT("UNIT_CONNECTION", "party2")
Show("offline")
group.party2.offline = nil

-- Raid: you are a Main Tank too; the other Main Tank wins over a Tank role.
raid = true
group = {
    raid1 = { name = "Me", main = true, me = true, hp = 100 },
    raid2 = { name = "Roley", role = "TANK", hp = 80 },
    raid3 = { name = "Mainy", main = true, hp = 60 },
    raid4 = { name = "Bob", hp = 55 },
}
HARNESS_FIRE_EVENT("GROUP_ROSTER_UPDATE")
Show("raid, Main Tank")

-- A pinned name (realm ignored, any case).
c.pinned = "bob-Someplace"
CT.Apply()
Show("pinned Bob")
c.pinned = ""

-- Roster change in combat waits for it to end.
combat = true
CT.Apply()
group.raid3 = nil
HARNESS_FIRE_EVENT("GROUP_ROSTER_UPDATE")
Show("in combat, Main Tank left")
combat = false
HARNESS_FIRE_EVENT("PLAYER_REGEN_ENABLED")
Show("after combat")

-- Debuff row positions: panel size and where the bar and row sit.
local function Points(tag)
    local holder = _G.CludesUICoTank
    local bar = select(1, holder:GetChildren())
    local _, _, _, bx, by = bar:GetPoint(1)
    local box = rec.frame
    local rx, ry = "?", "?"
    if box and box.GetPoint then
        local _, _, _, x, y = box:GetPoint(1)
        rx, ry = tostring(x), tostring(y)
    end
    OUT:write(("== position %s: size=%sx%s bar=%s,%s row=%s,%s\n"):format(tag, tostring(holder:GetWidth()),
        tostring(holder:GetHeight()), tostring(bx), tostring(by), rx, ry))
end
for _, where in ipairs({ "below", "above", "left", "right" }) do
    c.debuffPosition = where
    CT.Apply()
    Points(where)
end
c.debuffPosition = nil
CT.Apply()

-- The position restore after a loading screen, still in combat: the click
-- button makes the panel protected,
-- so nothing may resize it until combat ends.
do
    local holder = _G.CludesUICoTank
    local blocked = 0
    local realSetSize = holder.SetSize
    holder.SetSize = function(self, ...)
        if combat and _G.CludesUICoTankClick then blocked = blocked + 1 end
        return realSetSize(self, ...)
    end
    combat = true
    c.width = 220
    HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD")
    HARNESS_ADVANCE(2)
    OUT:write("== position restore in combat: resized while protected=" .. blocked .. "\n")
    combat = false
    HARNESS_FIRE_EVENT("PLAYER_REGEN_ENABLED")
    OUT:write("== after combat width=" .. tostring(holder:GetWidth()) .. "\n")
    holder.SetSize = realSetSize
    c.width = nil
    CT.Apply()
end

-- No debuff row; then the panel off.
c.debuffMax = 0
CT.Apply()
Show("debuff icons 0")
c.debuffMax = nil
c.enabled = nil
CT.Apply()
Show("off")

-- The settings section.
CUI:SelectModule("CludesUIForeverEssentials")
CUI:SelectPage("Dungeons")
local want = { ["CO-TANK PANEL"] = 0, ["Co-Tank Panel"] = 0, ["Click to Target"] = 0, ["Pin Co-Tank"] = 0,
    ["Debuff Icons"] = 0, ["Health Bar Height"] = 0, ["Stacks"] = 0 }
local function Walk(f, d)
    if d > 14 then return end
    for _, r in ipairs({ f:GetRegions() }) do
        local t = r.GetText and r:GetText()
        if t and want[t] then want[t] = want[t] + 1 end
    end
    for _, ch in ipairs({ f:GetChildren() }) do Walk(ch, d + 1) end
end
if CUI._scrollFrame then Walk(CUI._scrollFrame, 0) end
local seen = {}
for k, v in pairs(want) do seen[#seen + 1] = k .. "=" .. v end
table.sort(seen)
OUT:write("== page: " .. table.concat(seen, " ") .. "\n")
