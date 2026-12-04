if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_GroupQuests.lua  (WoW Forever only)
--  Group Quest LFM: /clfm (or Post on the Questing page) writes a "LFM" line
--  for the group quests in your log that are not done yet, with their level
--  and group size, into the chat box for the looking-for-group channel (or
--  General when you are not in one). The game refuses an addon post in a
--  public channel, so your Enter sends it, and you can edit it first.
-------------------------------------------------------------------------------
local _, module = ...

local CHANNEL_NAMES = { "lookingforgroup", "lfg", "world" }

local function Say(text) CUI.Print("|cff4cc9f0" .. CUI.L("Group Quests:") .. "|r " .. CUI.SentenceCase(CUI.L(text))) end

-- Group quests in your log not yet done: { title, level, size }.
local function GroupQuests()
    local list = {}
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        local size = info and not info.isHeader and info.suggestedGroup
        if type(size) == "number" and size >= 2 and info.questID and not C_QuestLog.IsComplete(info.questID) then
            list[#list + 1] = { title = info.title, level = info.level, size = size }
        end
    end
    return list
end

-- The looking-for-group channel's number and name, else General's (1).
local function Channel()
    local list = { GetChannelList() }
    for _, want in ipairs(CHANNEL_NAMES) do
        for i = 1, #list, 3 do
            local id, name = list[i], list[i + 1]
            if type(id) == "number" and type(name) == "string" and not (issecretvalue and issecretvalue(name)) then
                local lower = name:lower():gsub("%s", "")
                if lower:find("^" .. want) then return id, name end
            end
        end
    end
    return 1, "General"
end

-- A chat line holds 255 characters; the channel command ("/5 ") comes first.
local LINE_ROOM = 245

local function LfmText(quests)
    local most = 0
    for _, quest in ipairs(quests) do
        most = math.max(most, quest.size)
    end
    local tail = (", need %d more, whisper me"):format(math.max(1, most - math.max(1, GetNumGroupMembers())))
    -- Quests as long as the line has room; the rest as "and N more".
    local parts, length = {}, #"LFM " + #tail
    for index, quest in ipairs(quests) do
        local part = quest.level and quest.level > 0 and ("%s (%d)"):format(quest.title, quest.level) or quest.title
        local left = #quests - index
        local more = left > 0 and #(" and 99 more") or 0
        if #parts > 0 and length + 2 + #part + more > LINE_ROOM then
            parts[#parts] = parts[#parts] .. (" and %d more"):format(#quests - #parts)
            break
        end
        parts[#parts + 1] = part
        length = length + (#parts > 1 and 2 or 0) + #part
    end
    return "LFM " .. table.concat(parts, ", ") .. tail
end

local function Post()
    local quests = GroupQuests()
    if #quests == 0 then return Say("No group quests left to do in your log.") end
    local id, name = Channel()
    local open = (ChatFrameUtil and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
    if not open then return Say(LfmText(quests)) end
    open("/" .. id .. " " .. LfmText(quests))
    Say(("Press Enter to post it in %s (edit it first if you like)."):format(name))
end

SLASH_CUIGROUPQUESTS1 = "/clfm"
SlashCmdList.CUIGROUPQUESTS = Post

CUI._GroupQuests = { Post = Post, GroupQuests = GroupQuests, LfmText = LfmText, Channel = Channel }
