-- Uncollected Appearance Mark: which bag items get it. 1 nothing collected;
-- 2 collected from another item; 3 nobody can learn it; 4 only another
-- character can, unbound; 5 the same, soulbound; 6 not gear.
local CUI = rawget(_G, "CludesUI")
local bags = rawget(_G, "CUI_Bags")
if not (bags and CUI._bagsDB) then OUT:write("no bags module\n") return end
local mod = CUI._ModuleNS.CludesUIBags
if not mod.SyncAppearanceMark then OUT:write("no appearance mark\n") return end
C_Item.GetItemInfoInstant = function(link)
    local id = tonumber(link:match("%d+"))
    return id, "", "", "", 1, id == 6 and Enum.ItemClass.Consumable or Enum.ItemClass.Armor
end
C_TransmogCollection.GetItemInfo = function(link)
    local id = tonumber(link:match("%d+"))
    return 100 + id, 200 + id
end
C_TransmogCollection.GetAllAppearanceSources = function(a)
    return a == 102 and { 202, 999 } or { a + 100 }
end
C_TransmogCollection.PlayerHasTransmogItemModifiedAppearance = function(s) return s == 999 end
C_TransmogCollection.AccountCanCollectSource = function(s) return true, s ~= 203 end
C_TransmogCollection.PlayerCanCollectSource = function(s) return true, s == 201 or s == 202 end
C_Bank.IsItemAllowedInBankType = function() return false end
local painted = {}
local realCreate = CUI._bagsDB.profile.bagShowAppearanceMark
CUI._bagsDB.profile.bagShowAppearanceMark = true
mod.SyncAppearanceMark()
local paint = bags.itemOverlayIcons.CUI_Appearance
if not paint then OUT:write("not registered\n") return end
for id = 1, 6 do
    local shown = false
    local texture = { SetAtlas = function() end, SetSize = function() end, SetPoint = function() end }
    texture.SetShown = function(_, v) shown = v end
    texture.Hide = function() shown = false end
    local button = { _textOverlay = { CreateTexture = function() return texture end } }
    paint(button, {
        bag = 0,
        slot = id,
        itemLink = "item:" .. id,
        info = { isBound = id == 5 },
    })
    OUT:write("item ", id, " marked=", tostring(shown), "\n")
end
CUI._bagsDB.profile.bagShowAppearanceMark = false
mod.SyncAppearanceMark()
OUT:write("off registered=", tostring(bags.itemOverlayIcons.CUI_Appearance ~= nil), "\n")
