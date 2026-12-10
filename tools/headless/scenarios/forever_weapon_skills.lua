-- Weapon Skills (CludesUIForeverEssentials_WeaponSkills.lua, Forever): a
-- level 30 (cap 150) with Swords 112, Daggers 150, Bows 140 and Defense 148:
-- /cskills lists the three below cap, furthest first; holding a sword and a
-- bow, the warning names Swords (38 behind), not Bows (10); with the warning
-- line at 5 both are named.
local CUI = rawget(_G, "CludesUI")
local WS = CUI._WeaponSkills
if not WS then
    OUT:write("== no Weapon Skills on this client\n")
    return
end
local SKILL = {
    [43] = { name = "Swords", rank = 112, maxRank = 150 },
    [173] = { name = "Daggers", rank = 150, maxRank = 150 },
    [45] = { name = "Bows", rank = 140, maxRank = 150 },
    [95] = { name = "Defense", rank = 148, maxRank = 150 },
}
C_SkillInfo = C_SkillInfo or {}
C_SkillInfo.GetSkillLineInfoByID = function(id) return SKILL[id] end
local HELD = { [16] = "item:sword", [18] = "item:bow" }
GetInventoryItemLink = function(_, slot) return HELD[slot] end
C_Item.GetItemInfoInstant = function(link)
    local sub = ({ ["item:sword"] = 7, ["item:bow"] = 2 })[link]
    return 1, "", "", "", 0, 2, sub
end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
CludesUIDB.weaponSkills = { enabled = true }
WS.Apply()
WS.Show()
WS.Warn()
CludesUIDB.weaponSkills.behind = 5
WS.Warn()
for _, line in ipairs(said) do OUT:write("== " .. line .. "\n") end
-- Equipping a freshly trained dagger (1/150) warns at once; swapping to it
-- again later in the session stays quiet; a ring is not a weapon slot.
wipe(said)
CludesUIDB.weaponSkills.behind = 20
SKILL[173].rank = 1
HELD[16] = "item:dagger"
local realInstant = C_Item.GetItemInfoInstant
C_Item.GetItemInfoInstant = function(link)
    if link == "item:dagger" then return 1, "", "", "", 0, 2, 15 end
    return realInstant(link)
end
local function Equip(label, slot)
    HARNESS_FIRE_EVENT("PLAYER_EQUIPMENT_CHANGED", slot, false)
    for _ = 1, 6 do HARNESS_ADVANCE(0.25) end
    OUT:write(("== %s: %s\n"):format(label, #said > 0 and table.concat(said, " / ") or "nothing"))
    wipe(said)
end
Equip("equip the dagger", 16)
Equip("equip it again", 16)
Equip("a ring", 11)
CUI.Print = oldPrint
