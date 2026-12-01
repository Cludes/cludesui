-- Boss Alerts (CludesUIForeverEssentials_BossAlerts.lua, Forever): in
-- Onyxia's Lair, her Deep Breath emote, her take-off yell and her landing
-- yell each show a warning; the same Deep Breath again at once does not
-- repeat; an unrelated yell shows nothing; outside the raid nothing shows.
local CUI = rawget(_G, "CludesUI")
local BA = CUI._BossAlerts
if not BA then
    OUT:write("== no Boss Alerts on this client\n")
    return
end
local raid = "Onyxia's Lair"
GetInstanceInfo = function() return raid, "raid" end
local shown = {}
RaidNotice_AddMessage = function(_, text) shown[#shown + 1] = text end
local function Line(label, event, text)
    HARNESS_FIRE_EVENT(event, text, "Onyxia")
    OUT:write(("== %s: %s\n"):format(label, #shown > 0 and table.concat(shown, " / ") or "nothing"))
    wipe(shown)
end
CludesUIDB.bossAlerts = nil
BA.Apply()
Line("deep breath", "CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...")
Line("deep breath again at once", "CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...")
Line("take-off yell", "CHAT_MSG_MONSTER_YELL", "This meaningless exertion bores me. I'll incinerate you all from above!")
Line("landing yell", "CHAT_MSG_MONSTER_YELL", "It seems you'll need another lesson, mortals!")
Line("other yell", "CHAT_MSG_MONSTER_YELL", "How fortuitous. Usually, I must leave my lair to feed.")
raid = "Stormwind City"
HARNESS_ADVANCE(10)
Line("outside the raid", "CHAT_MSG_RAID_BOSS_EMOTE", "%s takes in a deep breath...")
