-- Trinket Menu in CludesUI (CludesUIForeverTrinkets + the Trinket Menu page,
-- Forever): the page is CludesUI rows that work the addon's own (hidden)
-- controls. Shows: the rows built per type, the addon window not put in the
-- page, a toggle, a button row, sliders and a dropdown changing the real
-- settings, and /trinketmenu options still opening its own window.
local CUI = rawget(_G, "CludesUI")
local TM = CUI._TrinketMenu
if not TM then
    OUT:write("== no Trinket Menu on this client (standalone on: " .. tostring(CUI._TrinketMenuStandalone) .. ")\n")
    return
end
OUT:write("== loaded, slash command " .. tostring(SlashCmdList.FOREVERTRINKETMENU ~= nil) .. "\n")
OUT:write("== bar skin " .. tostring(TrinketMenuDB.skin) .. ", set once " .. tostring(TrinketMenuDB.cuiFlatSkin) .. "\n")
OUT:write(("== fresh setup: minimap button hidden %s, chat quiet %s\n"):format(tostring(TrinketMenuDB.hideMinimapButton), tostring(TrinketMenuDB.hideChat)))
local host = CreateFrame("Frame", nil, UIParent)
host:SetSize(700, 900)
host:Show()
local height = _G._CUI_BuildForeverTrinketsPage("Trinkets", host, -10)
local o = TM.options
local rows = CUI._TrinketMenuPage.rows
local kinds = {}
for _, cfg in ipairs(rows) do kinds[cfg.type] = (kinds[cfg.type] or 0) + 1 end
local list = {}
for kind, n in pairs(kinds) do list[#list + 1] = kind .. " " .. n end
table.sort(list)
OUT:write(("== page built, height %d, rows: %s\n"):format(height or -1, table.concat(list, ", ")))
OUT:write(("== addon window: in the page %s, shown %s\n"):format(tostring(o and o:GetParent() == host), tostring(o and o:IsShown())))

-- The fake client's Click does nothing: give the addon's controls a real one
-- (a checkbox flips, then its OnClick runs), as the game's does.
local function RealClick(self)
    if self.GetObjectType and self:GetObjectType() == "CheckButton" then self:SetChecked(not self:GetChecked()) end
    local onClick = self:GetScript("OnClick")
    if onClick then onClick(self, "LeftButton") end
end
local function Walk(w, d)
    if d > 8 then return end
    for _, c in ipairs({ w:GetChildren() }) do
        c.Click = RealClick
        Walk(c, d + 1)
    end
end
Walk(o, 0)

local function Find(text)
    for _, cfg in ipairs(rows) do
        if cfg.text == text then return cfg end
    end
end
local labels = {}
for i = 1, 6 do labels[#labels + 1] = tostring(rows[i] and rows[i].text) end
OUT:write("== first labels: " .. table.concat(labels, " | ") .. "\n")

local minimap = Find("Hide the Minimap Button")
if minimap then
    local before = TrinketMenuDB.hideMinimapButton and true or false
    minimap.setValue(not before)
    OUT:write(("== Hide the Minimap Button: %s -> saved %s, row reads %s\n"):format(tostring(before), tostring(TrinketMenuDB.hideMinimapButton), tostring(minimap.getValue())))
    minimap.setValue(before)
else
    OUT:write("== no Hide the Minimap Button row\n")
end

for _, cfg in ipairs(rows) do
    if cfg.type == "segmented" or cfg.type == "dropdown" then
        local names = {}
        for _, key in ipairs(cfg.order) do names[#names + 1] = tostring(key) .. "=" .. tostring(cfg.values[key]) end
        OUT:write(("== choice %s (%s): %s, chosen %s\n"):format(tostring(cfg.text), cfg.type, table.concat(names, " "), tostring(cfg.getValue())))
    end
end
local skin
for _, cfg in ipairs(rows) do
    if cfg.values and cfg.values.classic then skin = cfg end
end
if skin then
    skin.setValue("dark")
    OUT:write(("== skin row set to dark: saved %s, row reads %s\n"):format(tostring(TrinketMenuDB.skin), tostring(skin.getValue())))
    skin.setValue("flat")
end

local scale = Find("Bar Scale")
scale.setValue(120)
OUT:write(("== Bar Scale 120: saved %s, row reads %s\n"):format(tostring(TrinketMenuDB.scale), tostring(scale.getValue())))
local size = Find("Number Size")
size.setValue(130)
OUT:write(("== Number Size 130: saved %s\n"):format(tostring(TrinketMenuDB.textSize)))
local delay = Find("Swap Delay")
delay.setValue(3)
OUT:write(("== Swap Delay 3: saved %s\n"):format(tostring(TrinketMenuDB.swapDelay)))
local soon = Find("Seconds Before")
OUT:write(("== Seconds Before disabled while Ready Soon is off: %s\n"):format(tostring(soon.disabled())))

host:Hide()
SlashCmdList.FOREVERTRINKETMENU("options")
OUT:write(("== /trinketmenu options: window on UIParent %s, shown %s, house panel %s\n"):format(tostring(o:GetParent() == UIParent), tostring(o:IsShown()), tostring(o._cuiPanel)))
o:Hide()
