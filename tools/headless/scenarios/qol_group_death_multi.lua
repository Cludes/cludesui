-- Group Death Alert: players who die together are all named on the one alert,
-- also when they fall a moment apart while it is still up.
local CUI = rawget(_G, "CludesUI")
if not (CUI and CUI._applyAnnounceGroupDeaths) then OUT:write("== no death alert\n") return end
local names = { "Anna", "Bert", "Cleo", "Dag", "Elin", "Finn" }
local dead = {}
local function Index(u) return tonumber(u:match("^raid(%d+)$")) end
IsInRaid = function() return true end
IsInGroup = function() return true end
GetNumGroupMembers = function() return #names end
UnitExists = function(u) return Index(u) ~= nil end
UnitIsUnit = function() return false end
UnitGUID = function(u) return "guid-" .. u end
UnitIsConnected = function() return true end
UnitIsDeadOrGhost = function(u) return dead[Index(u)] or false end
UnitIsFeignDeath = function() return false end
UnitName = function(u) return names[Index(u) or 0] end
UnitClass = function() return "Warrior", "WARRIOR" end

-- The alert's line, without colours and the skull.
local alert
local function Find()
    if alert then return alert end
    for _, child in ipairs({ UIParent:GetChildren() }) do
        local text = child._text and child._text:GetText()
        if text and text:find("DIED", 1, true) then alert = child return child end
    end
end
local function Line()
    local frame = Find()
    if not (frame and frame:IsShown()) then return "no alert" end
    return (frame._text:GetText():gsub("|T.-|t ", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
local function Close() if Find() then alert:Hide() end end

CludesUIDB.announceGroupDeaths = true
CUI._applyAnnounceGroupDeaths()
local function Poll() HARNESS_ADVANCE(0.6) end
Poll()
dead[1], dead[2] = true, true
Poll()
OUT:write("== two at once: " .. Line() .. "\n")
dead[3] = true
Poll()
OUT:write("== a third a moment later: " .. Line() .. "\n")
Close()
dead = {}
Poll()
dead = { true, true, true, true, true, true }
Poll()
OUT:write("== six at once: " .. Line() .. "\n")
Close()
dead = {}
Poll()
dead[5] = true
Poll()
OUT:write("== one alone: " .. Line() .. "\n")
