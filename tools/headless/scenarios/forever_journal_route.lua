-- Dungeon Journal Route button (Forever): shown only while Journeys is on and
-- the dungeon has a recorded entrance. A click prints the entrance's map pin
-- link in chat (clicking that places the pin; Journeys plans the way). The
-- fake client has no CanSetUserWaypointOnMap, GetMapInfo or MAP_PIN_HYPERLINK.
local CUI = rawget(_G, "CludesUI")
local JN = CUI and CUI._Journal
if not (CUI.IS_FOREVER and JN and JN.Open) then
    OUT:write("== not Forever\n")
    return
end
C_Map.CanSetUserWaypointOnMap = function() return true end
C_Map.GetMapInfo = function(id) return id == 1436 and { name = "Westfall" } or nil end
MAP_PIN_HYPERLINK = "Map Pin"
local said = {}
CUI.Print = function(t)
    said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H(.-)|h", "<%1>"):gsub("|h", ""))
end

CludesUIDB.journeys = CludesUIDB.journeys or {}
for _, case in ipairs({
    { "Deadmines", true, "Deadmines, Journeys on" },
    { "Deadmines", false, "Deadmines, Journeys off" },
    { "Kroldok", true, "Kroldok (no entrance), Journeys on" },
}) do
    CludesUIDB.journeys.enabled = case[2]
    JN.Open(case[1])
    OUT:write(("== %s: Route shown=%s\n"):format(case[3], tostring(_G.CludesUIJournal.route:IsShown())))
end
CludesUIDB.journeys.enabled = true
JN.Open("Deadmines")
local route = _G.CludesUIJournal.route
route:GetScript("OnClick")(route, "LeftButton")
OUT:write("== click: " .. table.concat(said, " | ") .. "\n")
