-- Journal Map Key (CludesUIForeverEssentials_Journal.lua, Forever): inside a
-- dungeon the Journal has a map for, the world map key (M) opens the Journal
-- on that dungeon and closes it again; the key is given back on leaving,
-- waits for combat to end, is left alone in a dungeon without a map, and is
-- let go when the option is turned off.
local CUI = rawget(_G, "CludesUI")
local MK = CUI and CUI._Journal and CUI._Journal.MapKey
if not MK then
    OUT:write("== no Journal Map Key on this client\n")
    return
end

local overrides, combat = {}, false
local mine = "CludesUIJournalMapKey"
GetBindingKey = function(action) if action == "TOGGLEWORLDMAP" then return "M" end end
-- Only the Journal's own button is tracked (other addons clear theirs).
SetOverrideBindingClick = function(owner, prio, key, button)
    if owner and owner.GetName and owner:GetName() == mine then overrides[key] = button end
end
ClearOverrideBindings = function(owner)
    if owner and owner.GetName and owner:GetName() == mine then wipe(overrides) end
end
InCombatLockdown = function() return combat end
local worldMapToggles = 0
ToggleWorldMap = function() worldMapToggles = worldMapToggles + 1 end

local function Report(label)
    local keys = {}
    for key, button in pairs(overrides) do keys[#keys + 1] = key .. "->" .. button end
    table.sort(keys)
    local win = rawget(_G, "CludesUIJournal")
    local title = win and win:IsShown() and win.title and win.title:GetText() or nil
    OUT:write(("== %s: bound %s, keys %s, journal %s%s\n"):format(label, tostring(MK.Bound()),
        #keys > 0 and table.concat(keys, ", ") or "none", tostring(win and win:IsShown()), title and (" (" .. title .. ")") or ""))
end
local function Zone(inside, name, id)
    IsInInstance = function() return inside, inside and "party" or "none" end
    GetInstanceInfo = function() return name or "Elwynn Forest", inside and "party" or "none", 1, "Normal", 5, 0, false, id or 0 end
    HARNESS_FIRE_EVENT("ZONE_CHANGED_NEW_AREA")
    HARNESS_ADVANCE(0.1)
end
local function Press()
    local button = rawget(_G, mine)
    local click = button and button:GetScript("OnClick")
    if click then click(button) end
end

Report("outside")
Zone(true, "The Deadmines", 36)
Report("in the Deadmines")
Press()
Report("pressed M")
-- What the Journal shows: the dungeon's name and its map (a shown texture with art).
local function Walk(frame, found, depth)
    if depth > 12 then return end
    for _, region in ipairs({ frame:GetRegions() }) do
        if region:IsShown() then
            if region.GetText and region:GetText() == "The Deadmines" then found.name = true end
            if region.GetTexture and type(region:GetTexture()) == "string" and region:GetTexture():find("Media\\Maps", 1, true) then found.map = region:GetTexture() end
        end
    end
    for _, child in ipairs({ frame:GetChildren() }) do
        if child:IsShown() then Walk(child, found, depth + 1) end
    end
end
local found = {}
local journal = rawget(_G, "CludesUIJournal")
if journal then Walk(journal, found, 0) end
OUT:write("journal shows the Deadmines " .. tostring(found.name == true) .. ", map " .. tostring(found.map) .. "\n")
Press()
Report("pressed M again")
Zone(false)
Report("left")
combat = true
Zone(true, "The Deadmines", 36)
Report("entered in combat")
combat = false
HARNESS_FIRE_EVENT("PLAYER_REGEN_ENABLED")
HARNESS_ADVANCE(0.1)
Report("combat over")
Zone(true, "Nowhere Keep", 99999)
Report("dungeon without a map")
Zone(true, "The Deadmines", 36)
MK.Cfg().enabled = false
MK.Apply()
Report("option off")
MK.Cfg().enabled = true
MK.Apply()
Report("option on")
OUT:write("world map toggled by the key: " .. worldMapToggles .. "\n")
