if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_QuestVoice.lua  (WoW Forever only)
--  Read Quest Text Aloud (off by default): a speaker button on the quest,
--  chat and book windows reads what they say with the game's own text to
--  speech, and Read by Itself starts without a click. Reading carries on
--  after the window closes, so a quest can be heard while walking to it.
--  /cread stops it.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("questVoice", {
    enabled = false,
    auto = false,
    books = true,
    stopOnClose = false,
    voice = "game", -- "game" (the game's text to speech voice) or a voice ID
    femaleVoice = "same", -- "same" (as voice) or a voice ID
    rate = 0,
    volume = 100,
})
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local ICON = "chatframe-button-icon-TTS"
local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

-- Window text as it should sound: no color codes, pictures or markup. Angle
-- brackets go (the speech engine reads them as tags), their words stay.
local function Spoken(text)
    text = Plain(text)
    if type(text) ~= "string" then return nil end
    if text:lower():find("<html", 1, true) then
        text = text:gsub("<[^>]*>", " "):gsub("&quot;", '"'):gsub("&[lg]t;", ""):gsub("&amp;", "&")
    end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn.-:", ""):gsub("|r", "")
    text = text:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|n", " ")
    text = text:gsub("[<>]", ""):gsub("&", " and "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    if text == "" then return nil end
    return text
end

-- What each window says: the event that opens it, the frame it is in, and
-- the text. unit: who is speaking, for the female voice.
local SOURCES = {
    QUEST_DETAIL = {
        window = "QuestFrame",
        unit = "questnpc",
        text = function()
            local parts = {}
            for _, part in ipairs({ GetTitleText(), GetQuestText(), GetObjectiveText() }) do
                local said = Spoken(part)
                if said then parts[#parts + 1] = said:find("[%.%?!]$") and said or (said .. ".") end
            end
            return table.concat(parts, " ")
        end,
    },
    QUEST_PROGRESS = {
        window = "QuestFrame",
        unit = "questnpc",
        text = function() return GetProgressText() end,
    },
    QUEST_COMPLETE = {
        window = "QuestFrame",
        unit = "questnpc",
        text = function() return GetRewardText() end,
    },
    QUEST_GREETING = {
        window = "QuestFrame",
        unit = "questnpc",
        small = true,
        text = function() return GetGreetingText() end,
    },
    GOSSIP_SHOW = {
        window = "GossipFrame",
        unit = "npc",
        small = true,
        text = function() return C_GossipInfo.GetText() end,
    },
    ITEM_TEXT_READY = {
        window = "ItemTextFrame",
        book = true,
        text = function() return ItemTextGetText() end,
    },
}
local CLOSED =
    { QUEST_FINISHED = "QuestFrame", GOSSIP_CLOSED = "GossipFrame", ITEM_TEXT_CLOSED = "ItemTextFrame" }

local shown = {} -- window name -> { text, female } as last opened
local speaking -- { window, at } while our reading is under way
local lastAuto

local function Stop()
    if not speaking then return end
    speaking = nil
    if C_VoiceChat and C_VoiceChat.StopSpeakingText then C_VoiceChat.StopSpeakingText() end
end

-- The voice ID to use, or nil when the client has no voices.
local function VoiceID(female)
    local pick = female and Get("femaleVoice") or "same"
    if pick == "same" then pick = Get("voice") end
    if type(pick) == "number" then return pick end
    local id = C_TTSSettings
        and C_TTSSettings.GetVoiceOptionID
        and Enum.TtsVoiceType
        and C_TTSSettings.GetVoiceOptionID(Enum.TtsVoiceType.Standard)
    if id then return id end
    local voices = C_VoiceChat.GetTtsVoices()
    return voices and voices[1] and voices[1].voiceID
end

local function Speak(window)
    local entry = shown[window]
    if not (entry and C_VoiceChat and C_VoiceChat.SpeakText) then return false end
    local voice = VoiceID(entry.female)
    if not voice then
        CUI.Print(
            "|cff4cc9f0"
                .. CUI.L("Read Quest Text:")
                .. "|r "
                .. CUI.L("The game has no text to speech voice on this computer.")
        )
        return false
    end
    Stop()
    speaking = { window = window, at = GetTime() }
    C_VoiceChat.SpeakText(voice, entry.text, Get("rate"), Get("volume"), false)
    return true
end

-- The button and /cread: stop when reading, else read what is open.
local function Toggle(window)
    if speaking then
        Stop()
        return
    end
    if window then Speak(window) end
end

local buttons = {}
local function Button(window)
    local parent = rawget(_G, window)
    if not parent then return end
    local button = buttons[window]
    if not button then
        button = CreateFrame("Button", nil, parent)
        button:SetSize(24, 24)
        button:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -12, -30)
        button:SetFrameLevel(parent:GetFrameLevel() + 10)
        local art = button:CreateTexture(nil, "ARTWORK")
        art:SetAllPoints()
        art:SetAtlas(ICON)
        button:SetHighlightAtlas(ICON, "ADD")
        button:SetScript("OnClick", function() Toggle(window) end)
        CUI.HoverTip(button, CUI.L("Read this aloud, or stop reading."))
        buttons[window] = button
    end
    button:Show()
end

local function Opened(event)
    local source = SOURCES[event]
    if source.book and not Get("books") then return end
    local text = Spoken(source.text())
    if not text then
        shown[source.window] = nil
        return
    end
    local female = source.unit and UnitExists(source.unit) and Plain(UnitSex(source.unit)) == 3
    shown[source.window] = { text = text, female = female or false }
    Button(source.window)
    if not Get("auto") then return end
    -- A greeting never cuts off a quest being read, and the same text is not
    -- read by itself twice in a row (the chat window reopens after a quest).
    if text == lastAuto or (source.small and speaking) then return end
    if Speak(source.window) then lastAuto = text end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if SOURCES[event] then
        Opened(event)
    elseif CLOSED[event] then
        local window = CLOSED[event]
        shown[window] = nil
        if Get("stopOnClose") and speaking and speaking.window == window then Stop() end
    elseif speaking and GetTime() - speaking.at > 0.2 then
        -- Playback ended (a finish this soon belongs to the reading just cut off).
        speaking = nil
    end
end)

local function Apply()
    events:UnregisterAllEvents()
    if not Enabled() then
        Stop()
        for _, button in pairs(buttons) do
            button:Hide()
        end
        wipe(shown)
        return
    end
    for event in pairs(SOURCES) do
        events:RegisterEvent(event)
    end
    for event in pairs(CLOSED) do
        events:RegisterEvent(event)
    end
    events:RegisterEvent("VOICE_CHAT_TTS_PLAYBACK_FINISHED")
    events:RegisterEvent("VOICE_CHAT_TTS_PLAYBACK_FAILED")
end

SLASH_CUIREAD1 = "/cread"
SlashCmdList.CUIREAD = function()
    if not Enabled() then
        CUI.Print(
            "|cff4cc9f0"
                .. CUI.L("Read Quest Text:")
                .. "|r "
                .. CUI.L("It is off. Turn it on under Forever Tools, Questing.")
        )
        return
    end
    for window in pairs(shown) do
        local frame = rawget(_G, window)
        if frame and frame:IsShown() then return Toggle(window) end
    end
    Stop()
end

CUI._QuestVoice =
    { Get = Get, Cfg = Cfg, Apply = Apply, Toggle = Toggle, Stop = Stop, Spoken = Spoken, Speak = Speak }

F.Start(Apply)
