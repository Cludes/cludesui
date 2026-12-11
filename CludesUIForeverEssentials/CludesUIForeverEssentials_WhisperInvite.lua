if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_WhisperInvite.lua  (WoW Forever only)
--  Whisper Invite (off by default): someone who whispers you just "inv" or
--  "invite" gets a party invite, and chat says so. Whispers are only read,
--  never changed or answered. When you cannot invite (not the leader or an
--  assistant, or the party is full), chat says why instead.
-------------------------------------------------------------------------------
local THIS_ADDON, module = ...

local F = module.Feature("whisperInvite", { enabled = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local WORDS = { inv = true, invite = true }

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local function Say(text)
    CUI.Print("|cff4cc9f0" .. CUI.L("Whisper Invite:") .. "|r " .. CUI.SentenceCase(text))
end

local function Short(name) return (name:gsub("%-.*$", "")) end

-- "inv", "Invite!", " inv. " count; "can I get an inv" does not.
local function Asks(text)
    local word = text:lower():gsub("^%s+", ""):gsub("[%s%p]+$", "")
    return WORDS[word] == true
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, _, text, sender)
    text, sender = Plain(text), Plain(sender)
    if type(text) ~= "string" or type(sender) ~= "string" or not Asks(text) then return end
    if IsInGroup() then
        local short = Short(sender)
        if UnitInParty(short) or UnitInRaid(short) then
            Say(CUI.Lf("%s asked for an invite, but is already in your group.", short))
            return
        end
        if not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then
            Say(CUI.Lf("%s asked for an invite, but only the group leader can invite.", short))
            return
        end
        if not IsInRaid() and GetNumGroupMembers() >= 5 then
            Say(CUI.Lf("%s asked for an invite, but your party is full.", short))
            return
        end
        if IsInRaid() and GetNumGroupMembers() >= 40 then
            Say(CUI.Lf("%s asked for an invite, but your raid is full.", short))
            return
        end
    end
    C_PartyInfo.InviteUnit(sender)
    Say(CUI.Lf("Invited %s.", Short(sender)))
end)

local Apply

-- If the game will not let addons invite, the option turns itself off and says so once.
local blockWatch = CreateFrame("Frame")
blockWatch:SetScript("OnEvent", function(_, _, addon, func)
    if addon ~= THIS_ADDON or type(func) ~= "string" or not func:find("InviteUnit", 1, true) then return end
    Cfg().enabled = false
    Apply()
    Say(CUI.L("The game does not let addons invite players, so Whisper Invite has been turned off."))
end)

function Apply()
    events:UnregisterAllEvents()
    blockWatch:UnregisterAllEvents()
    if not Enabled() then return end
    events:RegisterEvent("CHAT_MSG_WHISPER")
    blockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
    blockWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
end

CUI._WhisperInvite = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
