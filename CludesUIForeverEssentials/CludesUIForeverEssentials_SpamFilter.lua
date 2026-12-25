if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_SpamFilter.lua  (WoW Forever only)
--  Gold Spam Filter: hides gold-seller and boosting adverts in public
--  channels, say, yell and whispers. A line is hidden only when it names a
--  website AND sells gold, levelling or boosts, so ordinary trade chat stays.
--  Friends, guildmates and your group are never filtered.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("spamFilter", { enabled = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local EVENTS = { "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER" }
local SELLING = { "gold", "powerlevel", "powerleveling", "boost", "cheap", "deliver", "discount", "coupon" }
local AddFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
local RemoveFilter = (ChatFrameUtil and ChatFrameUtil.RemoveMessageEventFilter) or ChatFrame_RemoveMessageEventFilter

local hidden = 0

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

-- Adverts space out and swap letters to slip past filters: "w w w . g 0 l d".
local function Squash(text)
    return (text:lower():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:|]*:", ""):gsub("|r", ""):gsub("0", "o"):gsub("[%s%p]", ""))
end

local function NamesSite(text, squashed)
    if squashed:find("www", 1, true) or squashed:find("dotcom", 1, true) then return true end
    local lowered = text:lower():gsub("0", "o")
    return lowered:find("%a%s*[%.,]%s*c%s*o%s*m%f[%A]") or lowered:find("%a%s*[%.,]%s*n%s*e%s*t%f[%A]") or false
end

local function IsSpam(text)
    if type(text) ~= "string" or text == "" then return false end
    local squashed = Squash(text)
    if not NamesSite(text, squashed) then return false end
    for _, word in ipairs(SELLING) do
        if squashed:find(word, 1, true) then return true end
    end
    return false
end

local function Short(name) return (name:gsub("%-.*$", "")) end

local function Known(sender)
    local short = Short(sender)
    if UnitInParty(short) or UnitInRaid(short) then return true end
    if C_FriendList and C_FriendList.GetFriendInfo and C_FriendList.GetFriendInfo(short) then return true end
    if IsInGuild() then
        for i = 1, GetNumGuildMembers() do
            local member = GetGuildRosterInfo(i)
            if member and Short(member) == short then return true end
        end
    end
    return false
end

local function Filter(_, _, message, sender)
    message, sender = Plain(message), Plain(sender)
    if not (message and Enabled() and IsSpam(message)) then return false end
    if type(sender) == "string" and sender ~= "" and Known(sender) then return false end
    hidden = hidden + 1
    return true
end

local filtering = false
local function Apply()
    if not (AddFilter and RemoveFilter) then return end
    local want = Enabled()
    if want == filtering then return end
    for _, event in ipairs(EVENTS) do
        if want then AddFilter(event, Filter) else RemoveFilter(event, Filter) end
    end
    filtering = want
end

CUI._SpamFilter = {
    Get = Get, Cfg = Cfg, Apply = Apply, IsSpam = IsSpam, Filter = Filter,
    Hidden = function() return hidden end,
}

F.Start(Apply)
