if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_RaidCheck.lua  (WoW Forever only)
--  Raid Check (/craidcheck): before a raid, who is offline, who is in another
--  zone (and so needs a summon), who is dead, who is below level 60, and the
--  tanks, healers and damage dealers. Shown to you only; "/craidcheck post"
--  puts a short version in raid or party chat. When you start a ready check
--  it runs by itself (a switch), and when it ends a line names who was not
--  ready and who did not answer (another switch). From the group roster,
--  never positions.
--  Buffs in the Raid Check (off by default) also names who lacks Fortitude,
--  Mark of the Wild or Arcane Intellect (when that class is along), who is
--  not Well Fed and, in a raid, who has no flask. Auras are only read while
--  the game lets addons (never in combat).
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature(
    "raidCheck",
    { enabled = true, onReadyCheck = true, readySummary = true, amulet = true, buffs = false }
)
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local MAX_LEVEL = 60

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local function Short(name) return name and (name:gsub("%-.*$", "")) or "?" end

-- Everyone in the group but you: { name, level, zone, online, dead, role }.
local function Members()
    local list = {}
    if IsInRaid() then
        local me = UnitName("player")
        for i = 1, GetNumGroupMembers() do
            local name, _, _, level, _, _, zone, online, dead, _, _, role = GetRaidRosterInfo(i)
            name = Plain(name)
            if name and Short(name) ~= me then
                list[#list + 1] = {
                    name = Short(name),
                    level = Plain(level) or 0,
                    zone = Plain(zone),
                    online = online and true or false,
                    dead = dead and true or false,
                    role = Plain(role),
                }
            end
        end
    elseif IsInGroup() then
        for i = 1, GetNumSubgroupMembers() do
            local unit = "party" .. i
            if UnitExists(unit) then
                list[#list + 1] = {
                    name = Short(Plain(UnitName(unit))),
                    level = Plain(UnitLevel(unit)) or 0,
                    online = UnitIsConnected(unit) and true or false,
                    dead = UnitIsDeadOrGhost(unit) and true or false,
                    role = Plain(UnitGroupRolesAssigned(unit)),
                }
            end
        end
    end
    return list
end

local function RoleOf(role)
    if role == "TANK" or role == "MAINTANK" then return "tank" end
    if role == "HEALER" then return "healer" end
    if role == "DAMAGER" then return "damage" end
    return "unset"
end

-- The findings: lists of names and role counts (you are counted too).
local function Check()
    local here = GetRealZoneText()
    local out = {
        size = 1,
        offline = {},
        away = {},
        dead = {},
        low = {},
        roles = { tank = 0, healer = 0, damage = 0, unset = 0 },
    }
    local mine = RoleOf(UnitGroupRolesAssigned("player"))
    out.roles[mine] = out.roles[mine] + 1
    for _, m in ipairs(Members()) do
        out.size = out.size + 1
        local role = RoleOf(m.role)
        out.roles[role] = out.roles[role] + 1
        if not m.online then
            out.offline[#out.offline + 1] = m.name
        else
            if m.zone and here and m.zone ~= here then
                out.away[#out.away + 1] = ("%s (%s)"):format(m.name, m.zone)
            end
            if m.dead then out.dead[#out.dead + 1] = m.name end
        end
        if m.level > 0 and m.level < MAX_LEVEL then
            out.low[#out.low + 1] = ("%s (%d)"):format(m.name, m.level)
        end
    end
    return out
end

-------------------------------------------------------------------------------
--  Buffs
-------------------------------------------------------------------------------
local WELL_FED_SPELL, WELL_FED_ICON, SCAN = 19705, 136000, 60
-- Food buffs not called Well Fed (squid, soups, sunfruit and the like).
local OTHER_FOOD =
    { [18192] = true, [18194] = true, [22730] = true, [25661] = true, [18125] = true, [18141] = true }
local FLASKS = { [17626] = true, [17627] = true, [17628] = true, [17629] = true }
-- The class buffs: asked for only when someone of that class can give them.
local CLASS_BUFFS = {
    { family = "fort", from = "PRIEST", label = "No Fortitude:" },
    { family = "mark", from = "DRUID", label = "No Mark of the Wild:" },
    { family = "ai", from = "MAGE", label = "No Arcane Intellect:" },
}

-- One unit's helpful auras as { ids = {...}, fed = bool }, or nil when the
-- game will not say.
local function Auras(unit, wellFed)
    local found = { ids = {}, fed = false }
    for index = 1, SCAN do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, index, "HELPFUL")
        if not ok then return nil end
        if not aura then break end
        local id, name, icon = Plain(aura.spellId), Plain(aura.name), Plain(aura.icon)
        if id then found.ids[id] = true end
        if icon == WELL_FED_ICON or (name and name == wellFed) or (id and OTHER_FOOD[id]) then
            found.fed = true
        end
    end
    return found
end

local function HasAny(found, ids)
    for _, id in ipairs(ids) do
        if found.ids[id] then return true end
    end
    return false
end

local function AnyOf(found, set)
    for id in pairs(set) do
        if found.ids[id] then return true end
    end
    return false
end

-- { label, names } for everything missing; a note instead when auras cannot
-- be read. nil while the setting is off.
local function BuffFindings()
    if not Get("buffs") then return nil end
    if InCombatLockdown() or (CUI.AuraKit and CUI.AuraKit.AurasRestricted()) then
        return { note = CUI.L("Buffs cannot be checked in combat.") }
    end
    local units, classes = { "player" }, {}
    local prefix, count = "party", GetNumSubgroupMembers()
    if IsInRaid() then
        prefix, count = "raid", GetNumGroupMembers()
    end
    for i = 1, count do
        local unit = prefix .. i
        if UnitExists(unit) and not UnitIsUnit(unit, "player") then units[#units + 1] = unit end
    end
    local readable, unseen = {}, {}
    local wellFed = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(WELL_FED_SPELL)
    for _, unit in ipairs(units) do
        local name = Plain(UnitName(unit))
        if name and UnitIsConnected(unit) and not UnitIsDeadOrGhost(unit) then
            local class = Plain(select(2, UnitClass(unit)))
            if class then classes[class] = true end
            local found = UnitIsVisible(unit) and Auras(unit, wellFed)
            if found then
                readable[#readable + 1] = { name = name, class = class, found = found }
            else
                unseen[#unseen + 1] = name
            end
        end
    end
    local out = {}
    local function Missing(label, has)
        local list = {}
        for _, member in ipairs(readable) do
            if not has(member) then list[#list + 1] = member.name end
        end
        if #list > 0 then out[#out + 1] = { CUI.L(label), list } end
    end
    for _, buff in ipairs(CLASS_BUFFS) do
        local family = CUI.FOREVER_BUFF_FAMILIES and CUI.FOREVER_BUFF_FAMILIES[buff.family]
        if family and classes[buff.from] then
            Missing(buff.label, function(m)
                if family.beneficiaries and not family.beneficiaries[m.class] then return true end
                return HasAny(m.found, family.ids)
            end)
        end
    end
    Missing("Not Well Fed:", function(m) return m.found.fed end)
    if IsInRaid() then Missing("No flask:", function(m) return AnyOf(m.found, FLASKS) end) end
    if #out == 0 and #readable > 0 then out.note = CUI.L("Everyone checked has their buffs.") end
    if #unseen > 0 then out[#out + 1] = { CUI.L("Too far to check buffs:"), unseen } end
    return out
end

local function Lines(c)
    local lines = {}
    local r = c.roles
    lines[#lines + 1] = CUI.Lf(
        "%1$d in the group. Tanks: %2$d, healers: %3$d, damage: %4$d",
        c.size,
        r.tank,
        r.healer,
        r.damage
    ) .. (r.unset > 0 and CUI.Lf(", no role: %d", r.unset) or "") .. "."
    local function Add(label, list)
        if #list > 0 then lines[#lines + 1] = label .. " " .. table.concat(list, ", ") end
    end
    Add(CUI.L("Offline:"), c.offline)
    Add(CUI.L("Elsewhere (summon):"), c.away)
    Add(CUI.L("Dead:"), c.dead)
    Add(CUI.L("Below 60:"), c.low)
    if #c.offline + #c.away + #c.dead + #c.low == 0 then
        lines[#lines + 1] = CUI.L("Everyone is online, here and alive.")
    end
    local buffs = BuffFindings()
    if buffs then
        for _, finding in ipairs(buffs) do
            Add(finding[1], finding[2])
        end
        if buffs.note then lines[#lines + 1] = buffs.note end
    end
    return lines
end

local AskAmulets

local function Show()
    if not IsInGroup() then
        CUI.Print("|cff4cc9f0" .. CUI.L("Raid Check:") .. "|r " .. CUI.L("You are not in a group."))
        return
    end
    for i, line in ipairs(Lines(Check())) do
        CUI.Print((i == 1 and ("|cff4cc9f0" .. CUI.L("Raid Check:") .. "|r ") or "  ") .. line)
    end
    if (UnitLevel("player") or 0) >= MAX_LEVEL and Get("amulet") then AskAmulets() end
end

-- "Label: a, b, c." within a chat line's 255 characters; a long list ends
-- "and N more".
local LINE_ROOM = 250
local function Fit(label, list)
    local text = label
    for index, name in ipairs(list) do
        local piece = (index > 1 and ", " or " ") .. name
        if #text + #piece + #" and 99 more." > LINE_ROOM then
            return text .. CUI.Lf(" and %d more.", #list - index + 1)
        end
        text = text .. piece
    end
    return text .. "."
end

-- Short lines for the group's chat: the findings joined while they fit a
-- chat line, the rest on lines of their own.
local function Post()
    if not IsInGroup() then return Show() end
    local c = Check()
    local parts = {}
    if #c.offline > 0 then parts[#parts + 1] = Fit(CUI.L("Offline:"), c.offline) end
    if #c.away > 0 then parts[#parts + 1] = Fit(CUI.L("Needs a summon:"), c.away) end
    if #c.dead > 0 then parts[#parts + 1] = Fit(CUI.L("Dead:"), c.dead) end
    if #c.low > 0 then parts[#parts + 1] = Fit(CUI.L("Below 60:"), c.low) end
    if #parts == 0 then parts[1] = CUI.L("Everyone is here.") end
    for _, finding in ipairs(BuffFindings() or {}) do
        parts[#parts + 1] = Fit(finding[1], finding[2])
    end
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    local channel = IsInRaid() and "RAID" or "PARTY"
    local line = CUI.L("Raid Check.")
    for _, part in ipairs(parts) do
        if #line + 1 + #part > LINE_ROOM then
            send(line, channel)
            line = part
        else
            line = line .. " " .. part
        end
    end
    send(line, channel)
end

SLASH_CUIRAIDCHECK1 = "/craidcheck"
SlashCmdList.CUIRAIDCHECK = function(msg)
    if (msg or ""):lower():match("post") then
        Post()
    else
        Show()
    end
end

-------------------------------------------------------------------------------
--  Ready Check Summary (its own switch): when a ready check you started ends,
--  one line says who was not ready and who did not answer.
-------------------------------------------------------------------------------
local answers, tracking = {}, false

-- Everyone in the group but you, by short name.
local function GroupNames()
    local names = {}
    local prefix, count = "party", GetNumSubgroupMembers()
    if IsInRaid() then
        prefix, count = "raid", GetNumGroupMembers()
    end
    for i = 1, count do
        local unit = prefix .. i
        if UnitExists(unit) and not UnitIsUnit(unit, "player") then
            local name = Plain(UnitName(unit))
            if name then names[#names + 1] = name end
        end
    end
    return names
end

local function Summary()
    local notReady, noAnswer = {}, {}
    for _, name in ipairs(GroupNames()) do
        local answer = answers[name]
        if answer == false then
            notReady[#notReady + 1] = name
        elseif answer == nil then
            noAnswer[#noAnswer + 1] = name
        end
    end
    if #notReady == 0 and #noAnswer == 0 then return CUI.L("Everyone is ready.") end
    local parts = {}
    if #notReady > 0 then
        parts[#parts + 1] = CUI.L("Not ready:") .. " " .. table.concat(notReady, ", ") .. "."
    end
    if #noAnswer > 0 then
        parts[#parts + 1] = CUI.L("No answer:") .. " " .. table.concat(noAnswer, ", ") .. "."
    end
    return table.concat(parts, " ")
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "READY_CHECK" then
        local initiator = Plain(arg1)
        local mine = initiator and Short(initiator) == UnitName("player")
        wipe(answers)
        tracking = mine and Get("readySummary") or false
        if mine and Get("onReadyCheck") then Show() end
    elseif event == "READY_CHECK_CONFIRM" then
        if not tracking then return end
        local unit = Plain(arg1)
        if not unit or (issecretvalue and issecretvalue(arg2)) then return end
        local name = Plain(UnitName(unit))
        if name then answers[name] = arg2 and true or false end
    elseif event == "READY_CHECK_FINISHED" then
        if not tracking then return end
        tracking = false
        CUI.Print("|cff4cc9f0" .. CUI.L("Ready Check:") .. "|r " .. Summary())
    end
end)

-------------------------------------------------------------------------------
--  Drakefire Amulet check (at level 60, with the raid check): other CludesUI
--  users in the group are asked by a hidden addon message whether they carry
--  the amulet; two seconds later one line says who has it, who does not, and
--  who did not answer (no CludesUI), plus the group's fire resistance
--  (average and lowest) for Onyxia. Answers go back by addon whisper, so no
--  one sees anything in chat.
-------------------------------------------------------------------------------
local PREFIX = "CUIRC"
local AMULET = 16309
local WAIT = 2
local amulets, fires, durabilities, asking = {}, {}, {}, false
local FIRE = 2 -- UnitResistance school index

-- Your lowest gear durability in percent (100 when nothing is worn down).
local function MyDurability()
    local GC = CUI._GearCheck
    local worst = GC and GC.Worn and GC.Worn(101)[1]
    return worst and worst.pct or 100
end

local function MyFire()
    local value = Plain(select(2, UnitResistance("player", FIRE)))
    return type(value) == "number" and value or nil
end
local repliedAt = {}

local function HaveAmulet()
    return ((C_Item and C_Item.GetItemCount and C_Item.GetItemCount(AMULET, true)) or 0) > 0
end

function AskAmulets()
    if asking or not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    asking = true
    wipe(amulets)
    wipe(fires)
    wipe(durabilities)
    C_ChatInfo.SendAddonMessage(PREFIX, "Q", IsInRaid() and "RAID" or "PARTY")
    C_Timer.After(WAIT, function()
        asking = false
        local have, missing, unknown = {}, {}, {}
        if HaveAmulet() then
            have[#have + 1] = UnitName("player")
        else
            missing[#missing + 1] = UnitName("player")
        end
        for _, name in ipairs(GroupNames()) do
            local answer = amulets[name]
            if answer == true then
                have[#have + 1] = name
            elseif answer == false then
                missing[#missing + 1] = name
            else
                unknown[#unknown + 1] = name
            end
        end
        local parts =
            { CUI.Lf("Drakefire Amulet: %1$d of %2$d have it.", #have, #have + #missing + #unknown) }
        if #missing > 0 then
            parts[#parts + 1] = CUI.L("Missing:") .. " " .. table.concat(missing, ", ") .. "."
        end
        if #unknown > 0 then
            parts[#parts + 1] = CUI.L("No answer (no CludesUI):") .. " " .. table.concat(unknown, ", ") .. "."
        end
        -- Fire resistance of everyone who answered (and you): the average and the lowest.
        local mine = MyFire()
        if mine then fires[UnitName("player")] = mine end
        local total, count, lowName, lowValue = 0, 0, nil, nil
        for name, value in pairs(fires) do
            total, count = total + value, count + 1
            if not lowValue or value < lowValue then
                lowName, lowValue = name, value
            end
        end
        if count > 0 then
            parts[#parts + 1] = CUI.Lf(
                "Fire resistance: average %1$d, lowest %2$s %3$d.",
                math.floor(total / count + 0.5),
                lowName,
                lowValue
            )
        end
        -- The most worn-down gear among those who answered (and you).
        durabilities[UnitName("player")] = MyDurability()
        local worstName, worstPct
        for name, pct in pairs(durabilities) do
            if not worstPct or pct < worstPct then
                worstName, worstPct = name, pct
            end
        end
        if worstPct and worstPct < 100 then
            parts[#parts + 1] = CUI.Lf("Lowest durability: %1$s %2$d%%.", worstName, worstPct)
        end
        CUI.Print("|cff4cc9f0" .. CUI.L("Raid Check:") .. "|r " .. table.concat(parts, " "))
    end)
end

local comms = CreateFrame("Frame")
comms:SetScript("OnEvent", function(_, _, prefix, text, _, sender)
    prefix, text, sender = Plain(prefix), Plain(text), Plain(sender)
    if prefix ~= PREFIX or type(text) ~= "string" or type(sender) ~= "string" then return end
    local name = Short(sender)
    if name == UnitName("player") then return end
    if text == "Q" then
        -- At most one answer to the same asker every five seconds.
        local now = GetTime()
        if repliedAt[name] and now - repliedAt[name] < 5 then return end
        repliedAt[name] = now
        local fire = MyFire()
        C_ChatInfo.SendAddonMessage(
            PREFIX,
            (HaveAmulet() and "A1" or "A0") .. (fire and (" F" .. fire) or "") .. " D" .. MyDurability(),
            "WHISPER",
            sender
        )
    elseif asking then
        -- "A1" or "A0", then " F<fire resistance>" and " D<durability %>" from
        -- players on newer versions.
        local has = text:match("^A([01])")
        if has then
            amulets[name] = has == "1"
            local fire = text:match(" F(%d+)")
            if fire then fires[name] = tonumber(fire) end
            local dura = text:match(" D(%d+)")
            if dura then durabilities[name] = tonumber(dura) end
        end
    end
end)

local function Apply()
    events:UnregisterAllEvents()
    comms:UnregisterAllEvents()
    if Enabled() and Get("amulet") and C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
        comms:RegisterEvent("CHAT_MSG_ADDON")
    end
    if not (Enabled() and (Get("onReadyCheck") or Get("readySummary"))) then return end
    events:RegisterEvent("READY_CHECK")
    if Get("readySummary") then
        events:RegisterEvent("READY_CHECK_CONFIRM")
        events:RegisterEvent("READY_CHECK_FINISHED")
    end
end

CUI._RaidCheck = {
    Get = Get,
    Cfg = Cfg,
    Apply = Apply,
    Check = Check,
    Lines = Lines,
    Show = Show,
    Post = Post,
    Summary = Summary,
    AskAmulets = function() AskAmulets() end,
}

F.Start(Apply)
