-- Minimap button icon: after load and the minimap skin, the CludesUI
-- LibDBIcon button's icon texture, size, alpha, shown state and anchors.
local CUI = rawget(_G, "CludesUI")
if CUI.CreateMinimapButton then CUI.CreateMinimapButton() end
for _ = 1, 30 do HARNESS_ADVANCE(0.1) end
local b = _G.LibDBIcon10_CludesUI
if not b then
    OUT:write("== no minimap button\n")
    return
end
local icon = b.icon
OUT:write(("== button shown %s size %.0fx%.0f alpha %.2f parent %s\n"):format(tostring(b:IsShown()), b:GetWidth(), b:GetHeight(), b:GetAlpha(), tostring(b:GetParent() and b:GetParent():GetName())))
if icon then
    OUT:write(("== icon texture %s shown %s alpha %.2f size %.0fx%.0f layer %s points %d\n"):format(tostring(icon:GetTexture()), tostring(icon:IsShown()), icon:GetAlpha(), icon:GetWidth(), icon:GetHeight(), tostring(icon:GetDrawLayer()), icon:GetNumPoints()))
    OUT:write(("== icon texcoord %s\n"):format(table.concat({ icon:GetTexCoord() }, ", ")))
end
for i, r in ipairs({ b:GetRegions() }) do
    if r.IsObjectType and r:IsObjectType("Texture") then
        local layer, sub = r:GetDrawLayer()
        OUT:write(("== region %d %s layer %s/%s shown %s alpha %.2f%s\n"):format(i, tostring(r:GetTexture()), tostring(layer), tostring(sub), tostring(r:IsShown()), r:GetAlpha(), r == icon and " (icon)" or ""))
    end
end
