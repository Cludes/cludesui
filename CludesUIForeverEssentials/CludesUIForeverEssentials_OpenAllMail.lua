if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_OpenAllMail.lua  (WoW Forever only)
--  Open All Mail: an Open All button on the mailbox inbox takes the gold and
--  items from every letter, one at a time, then says how much gold came in.
--  Cash on delivery and Game Master letters are left for you; it stops when
--  your bags are full or the mailbox closes. Not added when the game's own
--  Open All button is there.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("openAllMail", { enabled = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local STEP = 0.35 -- seconds between takes; the server refuses faster

local running, button = false, nil
local startMoney, letters = 0, 0
local tries, skip, touched = {}, {}, {}

local function FreeSlots()
    local free = 0
    for bag = 0, NUM_BAG_SLOTS or 4 do
        free = free + (C_Container.GetContainerNumFreeSlots(bag) or 0)
    end
    return free
end

local function Coins(copper)
    local fn = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or GetCoinTextureString
    return fn and fn(copper) or tostring(copper)
end

local function Finish(reason)
    if not running then return end
    running = false
    if button then button:Enable() end
    local gained = (GetMoney() or 0) - startMoney
    local text = CUI.Lf("Took gold and items from %d letters", letters)
    if gained > 0 then text = text .. " " .. CUI.Lf("and collected %s", Coins(gained)) end
    if reason then text = text .. ". " .. reason end
    CUI.Print("|cff4cc9f0" .. CUI.L("Open All:") .. "|r " .. text .. ".")
end

-- The next letter worth opening, from the bottom of the inbox up (taking one
-- empties it and the ones below keep their place).
local function NextLetter(bagsFull)
    for i = GetInboxNumItems() or 0, 1, -1 do
        local _, _, sender, subject, money, cod, _, items, _, _, _, _, isGM = GetInboxHeaderInfo(i)
        local key = table.concat({ i, tostring(sender), tostring(subject), tostring(money), tostring(items) }, ":")
        local wanted = ((money or 0) > 0 or (items and items ~= 0 and not bagsFull)) and (cod or 0) == 0 and not isGM
        if wanted and not skip[key] then return i, money or 0, key, tostring(sender) .. "|" .. tostring(subject) end
    end
end

local function Step()
    if not running then return end
    local full = FreeSlots() == 0
    local index, money, key, letter = NextLetter(full)
    if not index then
        return Finish(full and CUI.L("Your bags are full") or nil)
    end
    tries[key] = (tries[key] or 0) + 1
    if tries[key] > 3 then skip[key] = true end
    if not touched[letter] then
        touched[letter] = true
        letters = letters + 1
    end
    if money > 0 then
        TakeInboxMoney(index)
    elseif AutoLootMailItem then
        AutoLootMailItem(index)
    else
        TakeInboxItem(index, 1)
    end
    C_Timer.After(STEP, Step)
end

local function Start()
    if running or not Enabled() then return end
    running = true
    startMoney, letters = GetMoney() or 0, 0
    wipe(tries)
    wipe(skip)
    wipe(touched)
    if button then button:Disable() end
    Step()
end

local function MakeButton()
    if button or rawget(_G, "OpenAllMail") or not InboxFrame then return end
    button = CreateFrame("Button", "CludesUIOpenAllMail", InboxFrame, "UIPanelButtonTemplate")
    button:SetSize(100, 22)
    button:SetPoint("BOTTOM", InboxFrame, "BOTTOM", -10, 100)
    button:SetText(CUI.L("Open All"))
    button:SetScript("OnClick", Start)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(CUI.L("Open All"))
        GameTooltip:AddLine(CUI.L("Takes the gold and items from every letter. Cash on delivery letters are left alone."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, _, message)
    if event == "MAIL_SHOW" then
        MakeButton()
        if button then button:SetShown(Enabled()) end
    elseif event == "MAIL_CLOSED" then
        Finish()
    elseif event == "UI_ERROR_MESSAGE" and running and message == ERR_INV_FULL then
        Finish(CUI.L("Your bags are full"))
    end
end)

local function Apply()
    events:UnregisterAllEvents()
    if button then button:SetShown(Enabled()) end
    if not Enabled() then
        Finish()
        return
    end
    events:RegisterEvent("MAIL_SHOW")
    events:RegisterEvent("MAIL_CLOSED")
    events:RegisterEvent("UI_ERROR_MESSAGE")
end

CUI._OpenAllMail = { Get = Get, Cfg = Cfg, Apply = Apply, Start = Start, Running = function() return running end }

F.Start(Apply)
