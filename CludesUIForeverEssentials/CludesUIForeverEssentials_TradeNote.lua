if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_TradeNote.lua  (WoW Forever only)
--  Trade Partner Note (off by default): when a trade window opens, a chat
--  line names who you are trading with, their level, class and guild:
--  "Trade: Trading with Bob, a level 40 Mage of <Iron Vanguard>." Useful
--  for crafting services and spotting a stranger before you hand anything:
--  a guildmate or someone on your friends list is said to be one.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("tradeNote", { enabled = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local UNIT = "NPC" -- the game's unit for your trade partner

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local function Say(text)
    CUI.Print("|cff4cc9f0" .. CUI.L("Trade:") .. "|r " .. CUI.SentenceCase(text))
end

local function Note()
    local name = Plain(UnitName(UNIT))
    if type(name) ~= "string" or name == "" then return end
    local level = Plain(UnitLevel(UNIT))
    local className, class = UnitClass(UNIT)
    className, class = Plain(className), Plain(class)
    local guild = Plain(GetGuildInfo(UNIT))
    local color = class and C_ClassColor and C_ClassColor.GetClassColor(class)
    local shown = color and color:WrapTextInColorCode(name) or name
    local who
    if type(level) == "number" and level > 0 and className then
        who = CUI.Lf("%1$s, a level %2$d %3$s", shown, level, className)
    else
        who = shown
    end
    local text
    if type(guild) == "string" and guild ~= "" then
        text = CUI.Lf("Trading with %1$s of <%2$s>.", who, guild)
    else
        text = CUI.Lf("Trading with %s, who is not in a guild.", who)
    end
    -- Someone you know, said outright: the rest are strangers.
    local guid = Plain(UnitGUID(UNIT))
    local mine = Plain(GetGuildInfo("player"))
    if type(guild) == "string" and guild ~= "" and guild == mine then
        text = text .. " " .. CUI.L("They are in your guild.")
    elseif guid and C_FriendList and C_FriendList.IsFriend and C_FriendList.IsFriend(guid) then
        text = text .. " " .. CUI.L("They are on your friends list.")
    end
    Say(text)
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", Note)

local function Apply()
    events:UnregisterAllEvents()
    if Enabled() then events:RegisterEvent("TRADE_SHOW") end
end

CUI._TradeNote = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
