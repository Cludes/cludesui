-- Open All Mail (CludesUIForeverEssentials_OpenAllMail.lua, Forever): an
-- inbox of five letters (gold, an item, gold and an item, a cash on delivery
-- parcel, a GM letter). Open All takes the first three and leaves the other
-- two, then says how much gold came in. With bags full, gold is still taken
-- and items stay.
local CUI = rawget(_G, "CludesUI")
local OM = CUI._OpenAllMail
if not OM then
    OUT:write("== no Open All Mail on this client\n")
    return
end
local inbox, money, free, log
local function Fill()
    inbox = {
        { sender = "Auction House", money = 5000, items = 0 },
        { sender = "Alt", money = 0, items = 2 },
        { sender = "Friend", money = 120, items = 1 },
        { sender = "Seller", money = 0, items = 1, cod = 900 },
        { sender = "GM", money = 0, items = 1, gm = true },
    }
    money, log = 10000, {}
end
local waiting = 0 -- letters past the 50 the inbox shows
GetInboxNumItems = function() return #inbox, #inbox + waiting end
GetInboxHeaderInfo = function(i)
    local m = inbox[i]
    return nil, nil, m.sender, "subject", m.money, m.cod or 0, 30, m.items, false, false, false, true, m.gm or false
end
local function Gone(i) if inbox[i].money == 0 and inbox[i].items == 0 then table.remove(inbox, i) end end
TakeInboxMoney = function(i) money = money + inbox[i].money; log[#log + 1] = "gold:" .. inbox[i].sender; inbox[i].money = 0; Gone(i) end
AutoLootMailItem = function(i) log[#log + 1] = "items:" .. inbox[i].sender; inbox[i].items = 0; Gone(i) end
GetMoney = function() return money end
C_Container.GetContainerNumFreeSlots = function(bag) return bag == 0 and free or 0 end
C_CurrencyInfo = C_CurrencyInfo or {}
C_CurrencyInfo.GetCoinTextureString = function(c) return c .. "c" end
local said = {}
local oldPrint = CUI.Print
CUI.Print = function(t) said[#said + 1] = (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Run(label)
    OM.Start()
    for _ = 1, 60 do HARNESS_ADVANCE(0.1) end
    local left = {}
    for _, m in ipairs(inbox) do left[#left + 1] = m.sender end
    OUT:write(("== %s: %s | left %s | %s\n"):format(label, table.concat(log, ", "), table.concat(left, ", "), table.concat(said, " / ")))
    wipe(said)
end
CludesUIDB.openAllMail = nil
OM.Apply()
Fill(); free = 10
Run("Open All")
Fill(); free = 0
Run("bags full")
Fill(); free = 10; waiting = 12
Run("more letters on the server")
waiting = 0; inbox = {}
Run("empty inbox")

-- The button on the inbox: the house (Kit) button, dimmed while it runs.
InboxFrame = InboxFrame or CreateFrame("Frame", "InboxFrame", UIParent)
HARNESS_FIRE_EVENT("MAIL_SHOW")
local openAll
for _, child in ipairs({ InboxFrame:GetChildren() }) do
    if child.label and child.label:GetText() == "Open All" then openAll = child end
end
if not openAll then
    OUT:write("== Open All button: not found\n")
else
    Fill(); free = 10
    OM.Start()
    local during = openAll:GetAlpha()
    for _ = 1, 60 do HARNESS_ADVANCE(0.1) end
    OUT:write(("== Open All button: house style %s, alpha while running %.1f, after %.1f\n"):format(
        tostring(openAll._bg ~= nil and openAll._paint ~= nil), during, openAll:GetAlpha()))
end
