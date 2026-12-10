-- Tracking Reminder (CludesUIForeverEssentials_TrackingReminder.lua): a
-- hunter knowing three tracks, none on, gets three icons; right-clicking
-- one hides it (and never casts: only left clicks are registered); Show All
-- brings it back. Run as a hunter: COMPARE_CLASS=HUNTER.
local CUI = rawget(_G, "CludesUI")
local TR = CUI and CUI._TrackingReminder
OUT:write("== module " .. tostring(TR ~= nil) .. "\n")
if not TR then return end

local KNOWN = { [1494] = true, [19883] = true, [19884] = true }
C_SpellBook = C_SpellBook or {}
C_SpellBook.IsSpellKnown = function(id) return KNOWN[id] == true end
C_Minimap = C_Minimap or {}
C_Minimap.GetNumTrackingTypes = function() return 0 end
C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end
C_Spell.GetSpellTexture = function(id) return id end

local holder
local function Row(tag)
    holder = holder or _G.CludesUITrackingReminder
    local ids = {}
    for _, child in ipairs(holder and { holder:GetChildren() } or {}) do
        if child:IsShown() and child.spellID then ids[#ids + 1] = tostring(child.spellID) end
    end
    OUT:write(("%s: %s | hidden %s\n"):format(tag, table.concat(ids, " "), tostring(TR.HiddenCount and TR.HiddenCount())))
end

TR.Cfg().enabled = true
TR.Apply()
Row("start")
local second
for _, child in ipairs({ holder:GetChildren() }) do
    if child.spellID == 19883 then second = child end
end
local clicks = second and second.GetAttribute and tostring(second:GetAttribute("type"))
OUT:write("type " .. tostring(clicks) .. "\n")
local onUp = second and second:GetScript("OnMouseUp")
if onUp then
    onUp(second, "LeftButton")
    Row("left click")
    onUp(second, "RightButton")
end
Row("right click")
if TR.ShowAll then TR.ShowAll() end
Row("show all")
TR.Cfg().enabled = false
TR.Apply()
