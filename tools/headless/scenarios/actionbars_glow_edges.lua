-- Action bar glows and cooldown edges (CUI_ActionBars_Glows.lua, Events.lua):
-- the cooldown edge color in default, class and custom modes, the misc
-- texture tint, the proc glow scan and refresh, the assist glow color, and
-- the combat and cooldown events, hotkey text, pushed and highlight textures.
local CUI = rawget(_G, "CludesUI")
local mod = CUI._ModuleNS.CludesUIActionBars
local ABAR = mod and mod.EAB
OUT:write("== eab " .. tostring(ABAR ~= nil and ABAR.db ~= nil) .. "\n")
if not (ABAR and ABAR.db) then return end
local profile = ABAR.db.profile

local function R(v) return v and ("%.3f"):format(v) or "nil" end
local first, lists, count = nil, 0, 0
for _, list in pairs(mod.barButtons or {}) do
    lists = lists + 1
    for _ in pairs(list) do count = count + 1 end
    for _, button in pairs(list) do
        if button and button.cooldown then first = button break end
    end
    if first then break end
end
if not first then
    -- Harness gap: the fake ActionButton template has no cooldown child.
    for _, list in pairs(mod.barButtons or {}) do
        local _, button = next(list)
        if button then
            button.cooldown = CreateFrame("Cooldown", nil, button)
            first = button
            break
        end
    end
end
OUT:write(("== bars %d buttons %d with cooldown %s\n"):format(lists, count, tostring(first ~= nil)))
if first then
    local cd = first.cooldown
    cd.SetEdgeColor = function(_, r, g, b, a)
        OUT:write(("edge %s %s %s %s\n"):format(R(r), R(g), R(b), R(a)))
    end
    if first.NewActionTexture then
        local tex = first.NewActionTexture
        local orig = tex.SetVertexColor
        tex.SetVertexColor = function(self, r, g, b, a)
            OUT:write(("tint %s %s %s %s\n"):format(R(r), R(g), R(b), R(a)))
            return orig(self, r, g, b, a)
        end
    end
end

profile.squareIcons = true
for _, mode in ipairs({ "default", "class", "custom" }) do
    profile.cooldownEdgeColorMode = mode
    profile.cooldownEdgeUseClassColor = mode == "class"
    profile.cooldownEdgeColor = { r = 0.2, g = 0.4, b = 0.6, a = 0.8 }
    OUT:write("== edge mode " .. mode .. "\n")
    ABAR:ApplyCooldownEdge()
end
for _, cc in ipairs({ false, true }) do
    profile.pushedUseClassColor = cc
    OUT:write("== misc class " .. tostring(cc) .. "\n")
    ABAR:ApplyMiscTextures()
end
OUT:write("== procs\n")
ABAR:ScanExistingProcs()
ABAR:RefreshProcGlows()
if mod._AssistCustomGlowColor then
    local r, g, b = mod._AssistCustomGlowColor()
    OUT:write(("== assist color %s %s %s\n"):format(R(r), R(g), R(b)))
end
for _, evt in ipairs({ "PLAYER_REGEN_DISABLED", "SPELL_UPDATE_COOLDOWN", "ACTIONBAR_UPDATE_COOLDOWN",
    "SPELL_UPDATE_CHARGES", "PLAYER_REGEN_ENABLED" }) do
    HARNESS_FIRE_EVENT(evt)
    HARNESS_TICK(0.1, 5)
    OUT:write("== fired " .. evt .. "\n")
end

local Inner = mod._internals
if Inner and Inner.FormatHotkeyText then
    for _, key in ipairs({ "CTRL-SHIFT-1", "ALT-MOUSEWHEELUP", "NUMPADPLUS", "BUTTON4", "" }) do
        OUT:write(("hotkey %s -> %s\n"):format(key, Inner.FormatHotkeyText(key)))
    end
end
for _, cc in ipairs({ false, true }) do
    profile.pushedUseClassColor = cc
    OUT:write("== pushed and highlight class " .. tostring(cc) .. "\n")
    for _, name in ipairs({ "ApplyPushedTextures", "ApplyHighlightTextures" }) do
        local ok, err = pcall(ABAR[name], ABAR)
        OUT:write(name .. " " .. (ok and "ok" or tostring(err):gsub("^.-([%w_]+%.lua:%d+)", "%1")) .. "\n")
    end
end

-- Layout: every bar's buttons laid out at two paddings and two grow
-- directions, with the background repainted; logs each button's offset.
local function Dump(tag)
    local keys = {}
    for key in pairs(mod.barButtons or {}) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, key in ipairs(keys) do
        local list, parts = mod.barButtons[key], {}
        for i = 1, #list do
            local button = list[i]
            local _, _, _, x, y = button:GetPoint(1)
            parts[#parts + 1] = ("%s,%s"):format(x and ("%.1f"):format(x) or "-", y and ("%.1f"):format(y) or "-")
        end
        OUT:write(("layout %s %s: %s\n"):format(tag, tostring(key), table.concat(parts, " ")))
    end
end
local mainCfg = profile.bars and profile.bars.MainBar
for _, pad in ipairs({ 2, 6 }) do
    for _, key in pairs({ "MainBar", "MultiBarBottomLeft" }) do
        local cfg = profile.bars and profile.bars[key]
        if cfg then cfg.padding = pad end
    end
    for key in pairs(mod.barButtons or {}) do
        pcall(ABAR.ApplyPaddingForBar, ABAR, key)
        pcall(ABAR.ApplyBackgroundForBar, ABAR, key)
    end
    Dump("pad" .. pad)
end
if mainCfg then
    for _, dir in ipairs({ "LEFT", "UP" }) do
        local ok = pcall(ABAR.SetGrowDirectionForBar, ABAR, "MainBar", dir)
        Dump("grow" .. dir .. (ok and "" or " (error)"))
    end
end
if mod.AB_ChromeReach then
    OUT:write(("chrome reach %s %s\n"):format(mod.AB_ChromeReach(45, 45, true, "forever", false, 1, "MainBar")))
end
