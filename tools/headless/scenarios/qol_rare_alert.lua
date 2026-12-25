-- Rare Alerts (CludesUIQoL_RareAlert.lua, retail): off, nothing;
-- on, a rare and a treasure are announced once with their spot, events only
-- when chosen, a click has the game track it, a marker that goes takes the
-- card with it, and instances are quiet. Then the options rows.
local CUI = rawget(_G, "CludesUI")
local R = CUI._RareAlert
if not R then
    OUT:write("no Rare Alert on this client\n")
    return
end
local marks = {
    a = { name = "Grimfang", atlasName = "VignetteKill", onMinimap = true, type = 0 },
    b = { name = "Sunken Chest", atlasName = "VignetteLoot", onMinimap = true, type = 0 },
    c = { name = "Supply Drop", atlasName = "VignetteEvent", onMinimap = true, type = 0 },
    d = { name = "Flight Master", atlasName = "TaxiNode_Neutral", onMinimap = true, type = 0 },
}
Enum.VignetteType = { Treasure = 3 }
local listed = {}
C_VignetteInfo = {
    GetVignetteInfo = function(guid) return marks[guid] end,
    GetVignettePosition = function() return { GetXY = function() return 0.482, 0.617 end } end,
    GetVignettes = function() return listed end,
}
C_Map.GetBestMapForUnit = function() return 2395 end
local tracked, sounds, said = "none", 0, {}
C_SuperTrack.SetSuperTrackedVignette = function(guid) tracked = guid end
PlaySound = function() sounds = sounds + 1 end
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local inside = false
IsInInstance = function() return inside, inside and "party" or "none" end

local function State(label)
    local card = _G.CludesUIRareAlert
    local shown = card and card:IsShown()
    local texts = {}
    if shown then
        for _, region in ipairs({ card:GetRegions() }) do
            if region.GetText and region:GetText() then texts[#texts + 1] = region:GetText() end
        end
    end
    OUT:write(("%s: card %s [%s] sounds %d chat [%s] tracked %s\n"):format(
        label, tostring(shown == true), table.concat(texts, " / "), sounds, table.concat(said, " / "), tracked))
    wipe(said)
end
local function Seen(guid) HARNESS_FIRE_EVENT("VIGNETTE_MINIMAP_UPDATED", guid, true) end

Seen("a")
State("off")
R.Cfg().enabled = true
R.Apply()
Seen("a")
State("rare")
Seen("a")
State("same rare again")
HARNESS_ADVANCE(10)
Seen("b")
State("treasure")
HARNESS_ADVANCE(10)
Seen("c")
Seen("d")
State("event off and a flight master")
local card = _G.CludesUIRareAlert
card["\0scripts"].OnClick(card, "LeftButton")
State("clicked")
R.Cfg().events = true
listed = { "c" }
HARNESS_FIRE_EVENT("VIGNETTES_UPDATED")
State("events on")
marks.c.isDead = true
HARNESS_FIRE_EVENT("VIGNETTES_UPDATED")
State("event over")
marks.e = { name = "Hollow Stag", atlasName = "VignetteKillElite", onMinimap = true, type = 0 }
inside = true
Seen("e")
State("inside an instance")
inside = false
Seen("e")
State("outside")
HARNESS_ADVANCE(40)
State("half a minute later")
R.Preview()
State("preview")

CUI:SelectModule("CludesUIQoL")
CUI:SelectPage("QoL")
CUI:InvalidatePageCache()
CUI:RefreshPage(true)
SNAP("qol page", CUI._scrollFrame)
