-- Honor Tracker (CludesUIForeverEssentials_HonorTracker.lua, Forever): three
-- honor lines (Gankmaster twice, Healbot once) get "(kill N today)"; the same
-- line seen by a second chat frame is not counted twice; a line that is not
-- an honor kill is left alone; /chonor lists the day; switched off, no note.
local CUI = rawget(_G, "CludesUI")
local HT = CUI._HonorTracker
if not HT then
    OUT:write("== no Honor Tracker on this client\n")
    return
end
COMBATLOG_HONORGAIN = "%s dies, honorable kill Rank: %s (Estimated Honor Points: %d)"
COMBATLOG_HONORGAIN_NO_RANK = "%s dies, honorable kill (Estimated Honor Points: %d)"
CludesUIDB.honorTracker = nil
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Line(label, msg)
    local hide, newMsg = HT.Filter(nil, "CHAT_MSG_COMBAT_HONOR_GAIN", msg)
    local plain = newMsg and (newMsg:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) or "(unchanged)"
    OUT:write(("== %s: %s\n"):format(label, plain))
end
Line("first", "Gankmaster dies, honorable kill Rank: Knight (Estimated Honor Points: 120)")
Line("same line, second frame", "Gankmaster dies, honorable kill Rank: Knight (Estimated Honor Points: 120)")
Line("other player", "Healbot dies, honorable kill (Estimated Honor Points: 80)")
Line("Gankmaster again", "Gankmaster dies, honorable kill Rank: Knight (Estimated Honor Points: 90)")
HARNESS_ADVANCE(5)
Line("Gankmaster third, same honor later", "Gankmaster dies, honorable kill Rank: Knight (Estimated Honor Points: 90)")
Line("not a kill line", "You have been awarded 50 honor.")
HT.Show()
OUT:write("== /chonor: " .. table.concat(said, " / ") .. "\n")
HT.Cfg().enabled = false
HT.Apply()
Line("off", "Healbot dies, honorable kill (Estimated Honor Points: 80)")
CUI.Print = oldPrint
