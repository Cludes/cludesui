-- Read Quest Text Aloud (CludesUIForeverEssentials_QuestVoice.lua, Forever):
-- off by default; on, the quest window gets a speaker button that reads the
-- quest and stops on a second click; Read by Itself reads at once without
-- cutting a quest off for a greeting; markup is not read; a female speaker
-- gets the other voice; the options rows are built on the Questing page.
local CUI = rawget(_G, "CludesUI")
local QV = CUI._QuestVoice
if not QV then
    OUT:write("== no Read Quest Text on this client\n")
    return
end
local calls = {}
C_VoiceChat = {
    SpeakText = function(voice, text, rate, volume) calls[#calls + 1] = ("speak voice %d rate %d volume %d: %s"):format(voice, rate, volume, text) end,
    StopSpeakingText = function() calls[#calls + 1] = "stop" end,
    GetTtsVoices = function() return { { voiceID = 0, name = "David" }, { voiceID = 1, name = "Zira" } } end,
}
C_TTSSettings = { GetVoiceOptionID = function() return 0 end }
Enum.TtsVoiceType = { Standard = 0 }
C_GossipInfo.GetText = function() return "Hello there, $N." end
GetTitleText = function() return "Red Bandanas" end
GetQuestText = function() return "The |cffff0000Defias|r are back.\n\n<Sighs heavily.> Bring me ten|nbandanas." end
GetObjectiveText = function() return "Collect 10 bandanas" end
local sex = 2
UnitSex = function() return sex end
UnitExists = function() return true end
QuestFrame = QuestFrame or CreateFrame("Frame", "QuestFrame", UIParent)
GossipFrame = GossipFrame or CreateFrame("Frame", "GossipFrame", UIParent)
local now = 100
GetTime = function() return now end
local function Out(label)
    OUT:write("== " .. label .. ": " .. (#calls > 0 and table.concat(calls, " / ") or "silent") .. "\n")
    wipe(calls)
end
local function SpeakerButton(frame)
    for _, child in ipairs({ frame:GetChildren() }) do
        if child:GetScript("OnClick") and child:IsShown() and child:GetWidth() == 24 then return child end
    end
end
local function Set(key, val)
    QV.Cfg()[key] = val
    QV.Apply()
end

HARNESS_FIRE_EVENT("QUEST_DETAIL")
OUT:write("== off by default: button " .. tostring(SpeakerButton(QuestFrame) ~= nil) .. "\n")
Out("off")

Set("enabled", true)
HARNESS_FIRE_EVENT("QUEST_DETAIL")
Out("on, no Read by Itself")
local button = SpeakerButton(QuestFrame)
OUT:write("== button " .. tostring(button ~= nil) .. "\n")
button:GetScript("OnClick")(button)
Out("clicked")
button:GetScript("OnClick")(button)
Out("clicked again")
button:GetScript("OnClick")(button)
wipe(calls)
now = now + 5
HARNESS_FIRE_EVENT("VOICE_CHAT_TTS_PLAYBACK_FINISHED", 1)
button:GetScript("OnClick")(button)
Out("click after it finished reads again")
HARNESS_FIRE_EVENT("QUEST_FINISHED")
Out("window closed")
now = now + 5
HARNESS_FIRE_EVENT("VOICE_CHAT_TTS_PLAYBACK_FINISHED", 2)

Set("auto", true)
Set("femaleVoice", 1)
sex = 3
HARNESS_FIRE_EVENT("QUEST_DETAIL")
Out("by itself, a woman")
sex = 2
HARNESS_FIRE_EVENT("GOSSIP_SHOW")
Out("greeting while a quest is read")
now = now + 5
HARNESS_FIRE_EVENT("VOICE_CHAT_TTS_PLAYBACK_FINISHED", 3)
HARNESS_FIRE_EVENT("GOSSIP_SHOW")
Out("greeting after it")
now = now + 5
HARNESS_FIRE_EVENT("VOICE_CHAT_TTS_PLAYBACK_FINISHED", 4)
HARNESS_FIRE_EVENT("GOSSIP_SHOW")
Out("same greeting again")
GetProgressText = function() return "Have you got them?" end
Set("stopOnClose", true)
HARNESS_FIRE_EVENT("QUEST_PROGRESS")
HARNESS_FIRE_EVENT("QUEST_FINISHED")
Out("Stop on Closing")

ItemTextGetText = function() return "<HTML><BODY><H1>A Letter</H1><P>Dear Bob &amp; friends</P></BODY></HTML>" end
ItemTextFrame = ItemTextFrame or CreateFrame("Frame", "ItemTextFrame", UIParent)
HARNESS_FIRE_EVENT("ITEM_TEXT_READY")
Out("a book")

QuestFrame:Show()
HARNESS_FIRE_EVENT("QUEST_DETAIL")
wipe(calls)
SlashCmdList.CUIREAD("")
Out("/cread while reading")
Set("enabled", false)
OUT:write("== turned off: button shown " .. tostring(SpeakerButton(QuestFrame) ~= nil) .. "\n")

CUI:SelectModule("CludesUIForeverEssentials")
CUI:SelectPage("Questing")
local found = {}
local function Walk(f, d)
    if d > 14 then return end
    for _, r in ipairs({ f:GetRegions() }) do
        local text = r.GetText and r:GetText()
        if text == "QUEST TEXT" or text == "Read Quest Text Aloud" or text == "Female Voice" or text == "Reading Speed" then found[#found + 1] = text end
    end
    for _, ch in ipairs({ f:GetChildren() }) do Walk(ch, d + 1) end
end
Walk(CUI._scrollFrame, 0)
table.sort(found)
OUT:write("== options rows: " .. table.concat(found, ", ") .. "\n")
