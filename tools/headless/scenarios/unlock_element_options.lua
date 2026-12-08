-- Unlock mode's Element Options: Ctrl+Right Click on an element (and the cog
-- menu's top row) goes to that element's options. A mapped element uses its
-- deep link; any other opens the options row named like it.
local CUI = rawget(_G, "CludesUI")
local orig = CUI.NavigateToElementSettings
CUI.NavigateToElementSettings = function(self, module, page, section, preSelect, highlight)
    OUT:write(("  navigate: %s / %s / %s / %s\n"):format(tostring(module), tostring(page), tostring(section), tostring(highlight)))
    return orig(self, module, page, section, preSelect, highlight)
end
-- Open the options once so the load-on-demand options addon is in.
CUI:Show()
HARNESS_ADVANCE(0.5)
CUI:Hide()
HARNESS_ADVANCE(0.2)

local function Movers()
    -- A plain stack: the fake client's frame tree is too deep to recurse.
    local found, seen, stack = {}, {}, { UIParent }
    while #stack > 0 do
        local frame = table.remove(stack)
        for _, kid in ipairs({ frame:GetChildren() }) do
            if not seen[kid] then
                seen[kid] = true
                if kid._barKey and kid._openCogMenu then found[kid._barKey] = kid end
                stack[#stack + 1] = kid
            end
        end
    end
    return found
end

CUI:OpenUnlockMode()
HARNESS_TICK(0.1, 30)
local keys = {}
for key in pairs(Movers()) do keys[#keys + 1] = key end
table.sort(keys)
OUT:write(("movers: %d\n"):format(#keys))
CUI:ToggleUnlockMode()
HARNESS_ADVANCE(0.5)

local realCtrl = IsControlKeyDown
for _, key in ipairs(keys) do
    CUI:OpenUnlockMode()
    HARNESS_TICK(0.1, 30)
    local mover = Movers()[key]
    OUT:write(("%s:\n"):format(key))
    if mover and mover:IsShown() then
        IsControlKeyDown = function() return true end
        mover:GetScript("OnClick")(mover, "RightButton")
        IsControlKeyDown = realCtrl
        HARNESS_ADVANCE(1)
        OUT:write(("  unlock open=%s, options at %s / %s\n"):format(tostring(CUI._unlockActive == true), tostring(CUI:GetActiveModule()), tostring(CUI:GetActivePage())))
    end
    CUI:Hide()
    if CUI._unlockActive then CUI:ToggleUnlockMode() end
    HARNESS_ADVANCE(0.3)
end
