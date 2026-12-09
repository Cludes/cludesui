-- Raid Lead notes and timers: spell ID parsing (AuraGlows), a {spell:N}
-- note parse (NoteParser), a shared note sent in parts and received back from
-- the raid leader (Comms -> Reminders), a break timer (BreakTimer), boss pace
-- durations (BossPace) and the immunity list (Immunities); logs each result.
local CUI = rawget(_G, "CludesUI")
local mod = CUI and CUI._ModuleNS and CUI._ModuleNS.CludesUIRaidLead
OUT:write("== raidlead " .. tostring(mod ~= nil) .. "\n")
if not mod then return end

local function Log(tag, ok, ...)
    local parts = {}
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
    OUT:write(("%s: %s %s\n"):format(tag, ok and "ok" or "ERR", table.concat(parts, " | ")))
end

local ids = mod.ParseSpellIDs("12345, 678 12345 0 abc 99")
Log("spell ids", true, table.concat(ids, ","))

C_Spell = C_Spell or {}
local realName = C_Spell.GetSpellName
C_Spell.GetSpellName = function(id) return id == 1022 and "Blessing of Protection" or nil end
local entries, skipped = mod.NoteParser.Parse("{time:0:30}Use {spell:1022} on tank\n{time:1:10,p2}Later", C_Spell.GetSpellName)
Log("parse", true, #entries, skipped, entries[1] and entries[1].at, entries[1] and entries[1].text)

-- Shared note round trip: capture what is sent, feed it back as the leader.
IsInRaid = function() return true end
IsInGroup = function() return true end
local sent = {}
C_ChatInfo.SendAddonMessage = function(prefix, msg) sent[#sent + 1] = { prefix, msg } return 0 end
UnitIsGroupLeader = function(name) return name == "Lead" or name == "player" end
UnitIsGroupAssistant = function() return false end
local realIsUnit = UnitIsUnit
UnitIsUnit = function(a, b) return a == b end
local lines = {}
local realPrint = CUI.Print
CUI.Print = function(...) lines[#lines + 1] = table.concat({ ... }, " ") end
math.randomseed(1)
-- Harness gap: the fake clock can be held up by a zero-delay anchor batch
-- that keeps rescheduling, so the send queue's paced timers run by hand here.
local realAfter, paced = C_Timer.After, {}
C_Timer.After = function(_, fn) paced[#paced + 1] = fn end
Log("share", pcall(mod.ShareNote, "Boss", ("{time:0:15}Move out\n"):rep(30)))
while #paced > 0 do table.remove(paced, 1)() end
C_Timer.After = realAfter
OUT:write("sent " .. #sent .. "\n")
for i, item in ipairs(sent) do
    HARNESS_FIRE_EVENT("CHAT_MSG_ADDON", item[1], item[2], "RAID", "Lead-TestRealm")
    if i == 1 then OUT:write("first part " .. item[2]:match("^N|%d+|(%d+|%d+|[^|]*)|") .. "\n") end
end
for _, l in ipairs(lines) do OUT:write("chat: " .. l:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "\n") end

Log("break", pcall(mod.ReceiveBreak, 300, "Lead"))
Log("duration", true, mod.ParseDuration("4:30"), mod.FormatDuration(270))
Log("immunities", pcall(mod.RefreshImmunities))
CUI.Print = realPrint
UnitIsUnit = realIsUnit
C_Spell.GetSpellName = realName
