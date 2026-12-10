-- Active Stance (CludesUIForeverEssentials_ActiveForm.lua): whether the class
-- is supported, then a stance bar with one form going active and back off.
-- Run as a rogue (Stealth) or priest (Shadowform) with COMPARE_CLASS; a class
-- with no forms reports unsupported and draws nothing.
local CUI = rawget(_G, "CludesUI")
local AF = CUI and CUI._ActiveForm
OUT:write("== module " .. tostring(AF ~= nil) .. " supported " .. tostring(AF and AF.Supported) .. "\n")
if not AF then return end

local formActive = false
GetNumShapeshiftForms = function() return 1 end
GetShapeshiftFormInfo = function() return 132320, formActive, true, 1784 end
C_Spell.GetSpellTexture = function(id) return id == 1784 and 132320 or nil end

AF.Cfg().enabled = true
AF.Apply()
local widget = _G.CludesUIActiveForm
local function State(tag)
    local shown = widget and widget:IsShown() or false
    local tex = widget and shown and select(1, widget:GetRegions())
    OUT:write(tag .. ": shown " .. tostring(shown) .. (tex and tex.GetTexture and (" icon " .. tostring(tex:GetTexture())) or "") .. "\n")
end
State("off")
formActive = true
HARNESS_FIRE_EVENT("UPDATE_SHAPESHIFT_FORM")
State("on")
formActive = false
HARNESS_FIRE_EVENT("UPDATE_SHAPESHIFT_FORM")
State("off again")
AF.Cfg().enabled = false
AF.Apply()
