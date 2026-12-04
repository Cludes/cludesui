-- Roll Tracker (CludesUIForeverEssentials_RollTracker.lua, Forever): in a
-- raid, four players roll; one rolls twice and one rolls 1-1000. The window
-- opens by itself, the list is ranked with the two bad rolls last, Announce
-- names the winner; a tie is announced as a tie; Clear empties it; a roll
-- after two quiet minutes starts a new list.
local CUI = rawget(_G, "CludesUI")
local RT = CUI._RollTracker
if not RT then
    OUT:write("== no Roll Tracker on this client\n")
    return
end
RANDOM_ROLL_RESULT = "%s rolls %d (%d-%d)"
IsInGroup = function() return true end
IsInRaid = function() return true end
local sent = {}
SendChatMessage = function(t, ch) sent[#sent + 1] = ch .. ": " .. t end
if C_ChatInfo then C_ChatInfo.SendChatMessage = SendChatMessage end
local function Roll(msg) HARNESS_FIRE_EVENT("CHAT_MSG_SYSTEM", msg) end
local function List(label)
    local out = {}
    for _, r in ipairs(RT.Ranked()) do out[#out + 1] = r.name .. " " .. r.roll .. (r.why and (" (" .. r.why .. ")") or "") end
    OUT:write(("== %s: %s\n"):format(label, #out > 0 and table.concat(out, ", ") or "empty"))
end
CludesUIDB.rollTracker = nil
RT.Apply()
Roll("Tanky rolls 54 (1-100)")
OUT:write("== window opened by itself: " .. tostring(RT.Window() and RT.Window():IsShown()) .. "\n")
Roll("Healz rolls 87 (1-100)")
Roll("Tanky rolls 99 (1-100)")
Roll("Greedy rolls 950 (1-1000)")
Roll("Stabby rolls 12 (1-100)")
Roll("Someone has come online.")
List("ranked")
RT.Announce()
Roll("Stabby rolls 87 (1-100)")
Roll("Mage rolls 87 (1-100)")
List("with a tie")
RT.Announce()
OUT:write("== announced: " .. table.concat(sent, " / ") .. "\n")
-- The tie-break: the tied players roll again and count; anyone else does not.
Roll("Healz rolls 30 (1-100)")
Roll("Mage rolls 70 (1-100)")
Roll("Tanky rolls 99 (1-100)")
List("tie-break")
wipe(sent)
RT.Announce()
OUT:write("== tie-break announced: " .. table.concat(sent, " / ") .. string.char(10))
RT.Clear()
List("after Clear")
Roll("Tanky rolls 40 (1-100)")
HARNESS_ADVANCE(130)
Roll("Healz rolls 20 (1-100)")
List("after two quiet minutes")
