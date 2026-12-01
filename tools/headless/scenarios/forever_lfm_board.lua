-- LFM Board (CludesUIForeverEssentials_LFMBoard.lua, Forever): channel lines
-- are read for adverts. A level 20 sees Deadmines (dm), SFK and a WC LFG; a
-- Strat advert is hidden by My Level and shown with it off; a line with no
-- advert word, a dm east line (Dire Maul), and a newer advert from the same
-- poster replacing their old one; ten minutes on, the list is empty. The
-- window opens with a line per advert.
local CUI = rawget(_G, "CludesUI")
local LB = CUI._LFMBoard
if not LB then
    OUT:write("== no LFM Board on this client\n")
    return
end
UnitLevel = function() return 20 end
UnitName = function() return "Me" end
local function Say(author, text) HARNESS_FIRE_EVENT("CHAT_MSG_CHANNEL", text, author) end
local function Show(label)
    local out = {}
    for _, ad in ipairs(LB.List()) do out[#out + 1] = ad.dungeon .. " <" .. ad.name .. (ad.seeking and " LFG" or "") .. ">" end
    OUT:write(("== %s: %s\n"):format(label, #out > 0 and table.concat(out, ", ") or "nothing"))
end
CludesUIDB.lfmBoard = nil
LB.Apply()
Say("Tanky-Realm", "LFM DM need heal and 1 dps")
HARNESS_ADVANCE(1)
Say("Healz", "LF2M SFK quests")
HARNESS_ADVANCE(1)
Say("Newbie", "LFG WC, priest healer")
Say("Seller", "WTS Linen Cloth cheap")
Say("Old", "LF1M strat live")
Say("Sixty", "LFM dm east jump run")
Show("level 20, My Level on")
LB.Cfg().myLevel = false
Show("My Level off")
LB.Cfg().myLevel = nil
Say("Tanky-Realm", "LFM Gnomer need tank")
Show("Tanky moves to Gnomeregan")
OUT:write("== roles: " .. tostring(LB.RolesOf("lfm dm need heal and 1 dps")) .. " | " .. tostring(LB.RolesOf("lf tank for strat")) .. " | " .. tostring(LB.RolesOf("lf2m sfk")) .. "\n")
local broker = LB.Broker()
OUT:write("== data broker: " .. tostring(broker and broker.text) .. "\n")
OUT:write("== words: sm = " .. tostring(LB.DungeonOf("lfm sm cath")) .. ", gy = " .. tostring(LB.DungeonOf("lf2m gy")) .. ", stocks = " .. tostring(LB.DungeonOf("lfm stocks")) .. "\n")
LB.Toggle()
local w = LB.Window()
local shown = 0
for _, child in ipairs({ w:GetChildren() }) do
    if child.ad and child:IsShown() then shown = shown + 1 end
end
OUT:write(("== window shown %s with %d adverts\n"):format(tostring(w:IsShown()), shown))
local realTime = time
time = function() return realTime() + 700 end
Show("ten minutes later")
time = realTime

-- Poster colour and level: a line with a sender GUID gives the class; Chat
-- Zones knows the level.
GetPlayerInfoByGUID = function(guid) if guid == "Player-1-WAR" then return "Warrior", "WARRIOR" end end
CUI._ChatZones.Recent = function(name) if name == "Shieldy" then return { level = 22 } end end
HARNESS_FIRE_EVENT("CHAT_MSG_CHANNEL", "LFM SFK need tank", "Shieldy-Realm", "", "4. LookingForGroup", "", "", 0, 4, "LookingForGroup", 0, 1, "Player-1-WAR")
for _, ad in ipairs(LB.List()) do
    if ad.name == "Shieldy" then OUT:write("== poster: " .. (LB.Poster(ad):gsub("|c(%x%x)(%x%x%x%x%x%x)", "{%2}"):gsub("|r", "")) .. " class " .. tostring(ad.class) .. "\n") end
end

-- Post LFM: dungeons for a level 20, the LFM line with no roles set (a group
-- of two) and with a tank set, and the chat box it opens.
OUT:write("== post list at 20: " .. table.concat(LB.DungeonsForMe(), ", ") .. "\n")
GetNumGroupMembers = function() return 2 end
GetNumSubgroupMembers = function() return 1 end
UnitExists = function(u) return u == "player" or u == "party1" end
local roles = { player = "NONE", party1 = "NONE" }
UnitGroupRolesAssigned = function(u) return roles[u] or "NONE" end
OUT:write("== no roles set: " .. LB.LfmText("The Deadmines") .. "\n")
roles.party1 = "TANK"
OUT:write("== a tank set: " .. LB.LfmText("The Deadmines") .. "\n")
local opened
ChatFrame_OpenChat = function(text) opened = text end
if ChatFrameUtil then ChatFrameUtil.OpenChat = ChatFrame_OpenChat end
CUI._GroupQuests.Channel = function() return 4, "LookingForGroup" end
LB.Post("The Deadmines")
OUT:write("== chat box: " .. tostring(opened) .. "\n")

-- Watch: the Deadmines watched; a new Deadmines advert alerts once with a
-- clickable name and a sound, the same poster again soon does not, and an
-- unwatched dungeon never does.
local said, sounds = {}, 0
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")) end
PlaySound = function() sounds = sounds + 1 end
LB.SetWatched("The Deadmines", true)
Say("Tanky-Realm", "LFM DM need heal")
Say("Tanky-Realm", "LFM DM still need heal")
Say("Healz", "LF2M SFK")
Say("Newbie", "LFG deadmines priest")
OUT:write(("== watching the Deadmines: %d sounds | %s\n"):format(sounds, table.concat(said, " / ")))
CUI.Print = oldPrint
