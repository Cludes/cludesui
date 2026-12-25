if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
-------------------------------------------------------------------------------
--  CUI_ForeverEssentials_Questing_Options.lua
--  Forever Tools > Questing: quests and levelling: quest automation, Discovery, the quest list and rares, the guide window, XP per hour and group XP. Each section reads and writes its own feature's
--  keys (the same ones it had on the General page).
-------------------------------------------------------------------------------
if not CUI._ModuleNS["CludesUIForeverEssentials"] then return end

function _G._CUI_BuildForeverQuestingPage(_, parent, yOffset)
    local W = CUI.Widgets
    local cursorY = yOffset
    local _, height, heading

    CUI:ClearContentHeader()

    ---------------------------------------------------------------------------
    --  QUEST AUTOMATION
    ---------------------------------------------------------------------------
    local QA = CUI._QuestAutomation
    if QA then
        local function qaOff() return not QA.Get("enabled") end
        local function QASet(key, val)
            QA.Cfg()[key] = val and true or false
            QA.Apply()
        end
        _, height = W:SectionHeader(parent, "QUEST AUTOMATION", cursorY)
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Quest Automation",
            tooltip = "Accepts and turns in quests for you. Hold Shift while talking to an NPC to do it yourself. With a choice of rewards it always stops for you to pick.",
            getValue = function() return not qaOff() end,
            setValue = function(val) QASet("enabled", val) end,
        }, {
            type = "toggle",
            text = "Skip Gray Quests",
            disabled = qaOff,
            disabledTooltip = "Quest Automation",
            tooltip = "Leave quests far below your level alone.",
            getValue = function() return QA.Get("skipGrey") end,
            setValue = function(val) QASet("skipGrey", val) end,
        })
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Auto Accept",
            tooltip = "Accepts quests as a character offers them.",
            disabled = qaOff,
            disabledTooltip = "Quest Automation",
            getValue = function() return QA.Get("accept") end,
            setValue = function(val) QASet("accept", val) end,
        }, {
            type = "toggle",
            text = "Auto Turn In",
            tooltip = "Hands in finished quests as you talk to the character. A quest that costs gold to hand in is left for you.",
            disabled = qaOff,
            disabledTooltip = "Quest Automation",
            getValue = function() return QA.Get("turnIn") end,
            setValue = function(val) QASet("turnIn", val) end,
        })
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Progress to Party",
            disabled = qaOff,
            disabledTooltip = "Quest Automation",
            tooltip = "Says your quest objective progress (Kobold Vermin slain: 4/10) in party chat. Never in a raid.",
            getValue = function() return QA.Get("progress") end,
            setValue = function(val) QASet("progress", val) end,
        }, {
            type = "toggle",
            text = "Pick Most Valuable Reward",
            disabled = function() return qaOff() or not QA.Get("turnIn") end,
            disabledTooltip = function() return qaOff() and "Quest Automation" or "Auto Turn In" end,
            tooltip = "With Auto Turn In, a quest with a choice of rewards takes the one that sells for most instead of stopping. When off, you always pick. It still stops when an item's price is not known yet.",
            getValue = function() return QA.Get("pickValuable") end,
            setValue = function(val) QASet("pickValuable", val) end,
        })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  QUEST TEXT
    ---------------------------------------------------------------------------
    local QV = CUI._QuestVoice
    if QV then
        local function qvOff() return not QV.Get("enabled") end
        local function QVSet(key, val)
            QV.Cfg()[key] = val
            QV.Apply()
        end
        local function QVToggle(key, text, tooltip)
            return {
                type = "toggle",
                text = text,
                tooltip = tooltip,
                disabled = qvOff,
                disabledTooltip = "Read Quest Text Aloud",
                getValue = function() return QV.Get(key) end,
                setValue = function(val) QVSet(key, val and true or false) end,
            }
        end
        -- The voices this computer has, after the first choice (first, label).
        local function Voices(first, label)
            local values, order = { [first] = label }, { first }
            local voices = C_VoiceChat and C_VoiceChat.GetTtsVoices and C_VoiceChat.GetTtsVoices()
            for _, voice in ipairs(voices or {}) do
                values[voice.voiceID] = voice.name
                order[#order + 1] = voice.voiceID
            end
            return values, order
        end
        local function VoiceRow(key, text, tooltip, first, label)
            local values, order = Voices(first, label)
            return {
                type = "dropdown",
                text = text,
                tooltip = tooltip,
                values = values,
                order = order,
                disabled = qvOff,
                disabledTooltip = "Read Quest Text Aloud",
                getValue = function() return QV.Get(key) end,
                setValue = function(val) QVSet(key, val) end,
            }
        end
        local function VoiceSlider(key, text, tooltip, low, high)
            return {
                type = "slider",
                text = text,
                tooltip = tooltip,
                min = low,
                max = high,
                step = 1,
                disabled = qvOff,
                disabledTooltip = "Read Quest Text Aloud",
                getValue = function() return QV.Get(key) end,
                setValue = function(val) QV.Cfg()[key] = math.floor(val + 0.5) end,
            }
        end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        _, height = W:SectionHeader(parent, "QUEST TEXT", cursorY)
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Read Quest Text Aloud",
            tooltip = "A speaker button on quest, character chat and book windows reads the text to you with the game's own text to speech. Click it again, or type /cread, to stop.",
            getValue = function() return not qvOff() end,
            setValue = function(val) QVSet("enabled", val and true or false) end,
        }, QVToggle("auto", "Read by Itself", "Starts reading as soon as the window opens. Works together with Quest Automation: you keep hearing a quest after it has been accepted."))
        cursorY = cursorY - height
        _, height = W:DualRow(
            parent,
            cursorY,
            QVToggle("books", "Read Books and Letters", "Puts the speaker button on books, plaques and letters too."),
            QVToggle("stopOnClose", "Stop on Closing", "Reading stops when you close the window. When off, it carries on while you walk away.")
        )
        cursorY = cursorY - height
        _, height = W:DualRow(
            parent,
            cursorY,
            VoiceRow("voice", "Voice", "Which of your computer's voices reads. Game Setting follows the voice chosen in the game's own text to speech settings.", "game", "Game Setting"),
            VoiceRow("femaleVoice", "Female Voice", "A different voice when the character speaking to you is female.", "same", "Same Voice")
        )
        cursorY = cursorY - height
        _, height = W:DualRow(
            parent,
            cursorY,
            VoiceSlider("rate", "Reading Speed", "Zero is the voice's normal speed; higher is faster.", -10, 10),
            VoiceSlider("volume", "Reading Volume", "How loud the voice reads.", 0, 100)
        )
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  QUEST SHARING
    ---------------------------------------------------------------------------
    local QS = CUI._QuestShare
    if QS then
        local function qsOff() return not QS.Get("enabled") end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        _, height = W:SectionHeader(parent, "QUEST SHARING", cursorY)
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Quest Sharing",
            tooltip = "/cshare shares every quest in your log that can be shared and that someone in your group does not have, one every few seconds, and says which quests go to whom.",
            getValue = function() return not qsOff() end,
            setValue = function(val)
                QS.Cfg().enabled = val and true or false
                QS.Apply()
            end,
        }, {
            type = "labeledButton",
            text = "Share Missing Quests",
            buttonText = "Share Now",
            width = 90,
            disabled = qsOff,
            disabledTooltip = "Quest Sharing",
            tooltip = "Shares your quests with group members who do not have them. Slash command: /cshare.",
            onClick = function() QS.Share() end,
        })
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Share on Accept",
            disabled = qsOff,
            disabledTooltip = "Quest Sharing",
            tooltip = "In a party, a quest you accept that can be shared is shared with your group a moment later (after combat if you are fighting), and chat says so. A quest everyone already has is not shared back.",
            getValue = function() return QS.Get("autoShare") end,
            setValue = function(val)
                QS.Cfg().autoShare = val and true or false
                QS.Apply()
            end,
        }, { type = "label", text = "" })
        cursorY = cursorY - height
        local GQ = CUI._GroupQuests
        if GQ then
            _, height = W:DualRow(parent, cursorY, {
                type = "labeledButton",
                text = "Find a Group for Group Quests",
                buttonText = "Post",
                width = 90,
                tooltip = "Writes an LFM line for the group quests in your log that are not done yet into the chat box for the looking-for-group channel (or General); press Enter to post it. Slash command: /clfm.",
                onClick = function() GQ.Post() end,
            }, { type = "label", text = "" })
            cursorY = cursorY - height
        end
    end

    ---------------------------------------------------------------------------
    --  QUEST LOG
    ---------------------------------------------------------------------------
    local QLS = CUI._QuestLogSpace
    if QLS then
        local function qlsOff() return not QLS.Get("enabled") end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        _, height = W:SectionHeader(parent, "QUEST LOG", cursorY)
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Quest Log Space Warning",
            tooltip = "When accepting a quest leaves your log nearly full, chat says how many slots are left and names the quests furthest below your level, the ones worth abandoning.",
            getValue = function() return not qlsOff() end,
            setValue = function(val)
                QLS.Cfg().enabled = val and true or false
                QLS.Apply()
            end,
        }, {
            type = "slider",
            text = "Warn With Slots Left",
            tooltip = "The warning shows once this few quest log slots are left.",
            min = 0,
            max = 5,
            step = 1,
            disabled = qlsOff,
            disabledTooltip = "Quest Log Space Warning",
            getValue = function() return QLS.Get("warnAt") end,
            setValue = function(val) QLS.Cfg().warnAt = math.floor(val + 0.5) end,
        })
        cursorY = cursorY - height
    end

    local QLV = CUI._QuestLevels
    if QLV then
        if not QLS then
            _, height = W:Spacer(parent, cursorY, 20)
            cursorY = cursorY - height
            _, height = W:SectionHeader(parent, "QUEST LOG", cursorY)
            cursorY = cursorY - height
        end
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Quest Level in Quest Window",
            tooltip = "When a character offers a quest, its title shows the quest's level, colored by how hard it is for you.",
            getValue = function() return QLV.Get("enabled") end,
            setValue = function(val) QLV.Cfg().enabled = val and true or false end,
        }, {
            type = "toggle",
            text = "Quest Levels in NPC Lists",
            tooltip = "The quests a character offers in its chat window or greeting list show their level after the name, colored by how hard each one is for you.",
            getValue = function() return QLV.Get("lists") end,
            setValue = function(val)
                QLV.Cfg().lists = val and true or false
                QLV.Apply()
            end,
        })
        cursorY = cursorY - height
        local GQ = CUI._GreyQuests
        if GQ then
            _, height = W:DualRow(parent, cursorY, {
                type = "toggle",
                text = "Gray Quest Note",
                tooltip = "After each new level, a chat line names the quests in your log that have just turned gray and now give little experience.",
                getValue = function() return GQ.Get("enabled") end,
                setValue = function(val)
                    GQ.Cfg().enabled = val and true or false
                    GQ.Apply()
                end,
            }, { type = "label", text = "" })
            cursorY = cursorY - height
        end
    end

    local QST = CUI._QuestStarters
    if QST then
        if not QLS then
            _, height = W:Spacer(parent, cursorY, 20)
            cursorY = cursorY - height
            _, height = W:SectionHeader(parent, "QUEST LOG", cursorY)
            cursorY = cursorY - height
        end
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Quest Starter Alert",
            tooltip = "When an item that starts a quest lands in your bags, chat names it once so you read it instead of selling it. Right-click the item to see the quest.",
            getValue = function() return QST.Get("enabled") end,
            setValue = function(val)
                QST.Cfg().enabled = val and true or false
                QST.Apply()
            end,
        }, CUI._QuestJunk and {
            type = "labeledButton",
            text = "Quest Items in Your Bags",
            buttonText = "Check",
            width = 90,
            tooltip = "Lists the quest items in your bags in chat: safe to destroy, check first, or keep, with the reason for each. Slash command: /questjunk.",
            onClick = function() CUI._QuestJunk.Show() end,
        } or { type = "label", text = "" })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  DISCOVERY
    ---------------------------------------------------------------------------
    local DC = CUI._Discovery
    if DC then
        local function dOff() return not DC.Get("enabled") end
        local function Set(key, val)
            DC.Cfg()[key] = val
            DC.Apply()
        end
        local function Tog(key, text, tipText)
            return {
                type = "toggle",
                text = text,
                tooltip = tipText,
                disabled = dOff,
                disabledTooltip = "Discovery",
                getValue = function() return DC.Get(key) end,
                setValue = function(val) Set(key, val and true or false) end,
            }
        end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        heading, height = W:SectionHeader(parent, "DISCOVERY", cursorY)
        cursorY = cursorY - height
        CUI.BuildSectionUnlockJump(
            heading,
            { key = "CUI_DiscoveryTracker", disabled = dOff, disabledTooltip = "Discovery Tracker" }
        )
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Discovery",
            tooltip = "A window (/cdiscovery) of the library books, the Cozy Sleeping Bag's hidden chain, the Field Journal, and every quest and rare by zone, with trackers and map pins.",
            getValue = function() return not dOff() end,
            setValue = function(val) Set("enabled", val and true or false) end,
        }, {
            type = "labeledButton",
            text = "Discovery Window",
            buttonText = "Open",
            width = 90,
            disabled = dOff,
            disabledTooltip = "Discovery",
            tooltip = "Opens the Discovery window. Slash command: /cdiscovery.",
            onClick = function() DC.Open() end,
        })
        cursorY = cursorY - height
        _, height = W:DualRow(
            parent,
            cursorY,
            Tog(
                "tracker",
                "Library Books Tracker",
                "Lists the books still to find in your zone, and the ones you carry. Its X closes it until you enter another zone. Move it in Edit Layout."
            ),
            Tog(
                "bagTracker",
                "Sleeping Bag Tracker",
                "From level 14 until you have the bag, the chain's next step on the same tracker."
            )
        )
        cursorY = cursorY - height
        _, height = W:DualRow(
            parent,
            cursorY,
            Tog("mapPins", "Library Book Pins", "A pin on the world map for each book you still need."),
            Tog(
                "mapTurnIn",
                "Librarian Pin",
                "While you carry books, a pin at the librarian or mage trainer who takes them."
            )
        )
        cursorY = cursorY - height
        _, height = W:DualRow(
            parent,
            cursorY,
            Tog("bagMapPins", "Sleeping Bag Pins", "A pin on the world map at the chain's next step."),
            Tog(
                "fieldJournal",
                "Count the Field Journal",
                "Counts the fish you catch, the herbs you pick from their nodes and the dishes you cook, for this character."
            )
        )
        cursorY = cursorY - height
        _, height = W:DualRow(
            parent,
            cursorY,
            Tog(
                "nearby",
                "Nearby Book Alert",
                "A ping and a chat line when you come within range of a book you still need."
            ),
            {
                type = "slider",
                text = "Alert Range (yards)",
                tooltip = "How close a book has to be for the alert.",
                min = 10,
                max = 100,
                step = 5,
                isPercent = false,
                disabled = dOff,
                disabledTooltip = "Discovery",
                getValue = function() return DC.Get("nearbyRange") end,
                setValue = function(val) Set("nearbyRange", math.floor(val + 0.5)) end,
            }
        )
        cursorY = cursorY - height
        _, height = W:DualRow(
            parent,
            cursorY,
            Tog("nearbyPing", "Alert Sound", "The map ping sound with the alert."),
            Tog("nearbyChat", "Alert Chat Line", "A chat line with the book's name and how far it is.")
        )
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "slider",
            text = "Map Pin Size",
            min = 12,
            max = 36,
            step = 1,
            isPercent = false,
            disabled = dOff,
            disabledTooltip = "Discovery",
            getValue = function() return DC.Get("pinSize") end,
            setValue = function(val) Set("pinSize", math.floor(val + 0.5)) end,
        }, { type = "label", text = "" })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  QUEST LIST AND RARES (Discovery's last two tabs)
    ---------------------------------------------------------------------------
    local QL = CUI._QuestList
    if QL and DC then
        local function qOff() return not DC.Get("enabled") end
        local function Set(key, val)
            QL.Cfg()[key] = val
            QL.Apply()
        end
        local function Tog(key, text, tipText)
            return {
                type = "toggle",
                text = text,
                tooltip = tipText,
                disabled = qOff,
                disabledTooltip = "Discovery",
                getValue = function() return QL.Get(key) end,
                setValue = function(val) Set(key, val and true or false) end,
            }
        end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        heading, height = W:SectionHeader(parent, "QUEST LIST AND RARES", cursorY)
        cursorY = cursorY - height
        CUI.BuildSectionUnlockJump(heading, {
            key = "CUI_RareAlert",
            disabled = function() return qOff() or not QL.Get("rareAlert") end,
            disabledTooltip = "Rare Alert",
        })
        _, height = W:DualRow(
            parent,
            cursorY,
            Tog(
                "questPins",
                "Quest Giver Pins",
                "A ! on the world map at each quest giver with a quest you can take now. Green for dungeon quests, blue for repeatable ones."
            ),
            Tog("pinGrey", "Low Level Quests", "Includes quest givers whose quests are gray to you.")
        )
        cursorY = cursorY - height
        _, height = W:DualRow(
            parent,
            cursorY,
            Tog("chainsOnly", "Chains Only", "Pins only quests that are part of a chain, and dungeon quests."),
            Tog("rarePins", "Rare Pins", "A star on the world map where each rare spawns.")
        )
        cursorY = cursorY - height
        _, height = W:DualRow(
            parent,
            cursorY,
            Tog(
                "rarePinsKilled",
                "Pins for Killed Rares",
                "Keeps the stars of rares you have killed, grayed out."
            ),
            {
                type = "slider",
                text = "Quest and Rare Pin Size",
                min = 12,
                max = 36,
                step = 1,
                isPercent = false,
                disabled = qOff,
                disabledTooltip = "Discovery",
                getValue = function() return QL.Get("pinSize") end,
                setValue = function(val) Set("pinSize", math.floor(val + 0.5)) end,
            }
        )
        cursorY = cursorY - height
        _, height = W:DualRow(
            parent,
            cursorY,
            Tog(
                "rareAlert",
                "Rare Alerts",
                "A card and a sound when a rare's nameplate, your target, your mouseover or the minimap shows one. Left-click the card to target it, right-click to close it. Move it in Edit Layout."
            ),
            Tog("rareAlertKilled", "Alert for Killed Rares", "Alerts for rares you have killed before.")
        )
        cursorY = cursorY - height
        _, height = W:DualRow(
            parent,
            cursorY,
            Tog("rareSound", "Alert Sound", "The Gruntling Horn with each alert."),
            Tog(
                "rareAlertSkull",
                "Skull on Click",
                "Clicking the card also puts a skull on the rare. Your whole group sees the mark."
            )
        )
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "slider",
            text = "Alert Time (seconds)",
            tooltip = "How long the rare card stays up.",
            min = 5,
            max = 60,
            step = 1,
            isPercent = false,
            disabled = qOff,
            disabledTooltip = "Discovery",
            getValue = function() return QL.Get("rareAlertTime") end,
            setValue = function(val) Set("rareAlertTime", math.floor(val + 0.5)) end,
        }, {
            type = "labeledButton",
            text = "Test the Alert",
            buttonText = "Test",
            width = 90,
            disabled = qOff,
            disabledTooltip = "Discovery",
            tooltip = "Shows the card for your target, or a sample rare.",
            onClick = function() QL.TestAlert() end,
        })
        cursorY = cursorY - height
    end

    -- GUIDE WINDOW (CludesUIForeverEssentials_GuideWindow.lua).
    local GUIDE = CUI._GuideWindow
    if GUIDE then
        local function gwOff() return not GUIDE.Get("enabled") end
        local function GWSet(key, val, refresh)
            GUIDE.Cfg()[key] = val
            GUIDE.Apply()
            if refresh then CUI:RefreshPage() end
        end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        local gwHeading
        gwHeading, height = W:SectionHeader(parent, "GUIDE WINDOW", cursorY)
        cursorY = cursorY - height
        CUI.BuildSectionUnlockJump(gwHeading, { key = "CUI_GuideWindow", disabled = gwOff, disabledTooltip = "Guide Window" })
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "RestedXP Guide Window",
            tooltip = "Shows your RestedXP leveling guide in a CludesUI window in place of RestedXP's own: the guide and its progress, the active steps with their objectives, and the next steps. Shift-click a step to skip it or go to it; right-click for RestedXP's menu. Needs RestedXP with Enable V2 Interface turned on in its settings.",
            getValue = function() return GUIDE.Get("enabled") end,
            setValue = function(val)
                GWSet("enabled", val and true or false, true)
                if val and GUIDE.Explain then GUIDE.Explain() end
            end,
        }, {
            type = "dropdown",
            text = "Skipping Steps",
            tooltip = "How you skip a guide step or go to it: Shift-click, a plain click, or not at all.",
            disabled = gwOff,
            disabledTooltip = "RestedXP Guide Window",
            values = { shift = "Shift-click", click = "Click", off = "Off" },
            order = { "shift", "click", "off" },
            getValue = function() return GUIDE.Get("skip") end,
            setValue = function(val) GWSet("skip", val) end,
        })
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "slider",
            text = "Width",
            min = 260,
            max = 640,
            step = 10,
            isPercent = false,
            disabled = gwOff,
            disabledTooltip = "RestedXP Guide Window",
            getValue = function() return GUIDE.Get("width") end,
            setValue = function(val) GWSet("width", math.floor(val + 0.5)) end,
        }, {
            type = "slider",
            text = "Next Steps Shown",
            tooltip = "How many upcoming steps the window lists.",
            min = 0,
            max = 12,
            step = 1,
            isPercent = false,
            disabled = gwOff,
            disabledTooltip = "RestedXP Guide Window",
            getValue = function() return GUIDE.Get("steps") end,
            setValue = function(val) GWSet("steps", math.floor(val + 0.5)) end,
        })
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Lock Window",
            tooltip = "Stops the window from being dragged.",
            disabled = gwOff,
            disabledTooltip = "RestedXP Guide Window",
            getValue = function() return GUIDE.Get("lock") == true end,
            setValue = function(val) GWSet("lock", val and true or false) end,
        }, { type = "label", text = "" })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  XP PER HOUR AND GROUP XP
    ---------------------------------------------------------------------------
    local XP = CUI._XP
    if XP then
        local xt, gx = XP.ticker, XP.group
        local function Set(f, key, val)
            f.Cfg()[key] = val
            f.Apply()
        end
        local function Tog(f, key, text, tipText, off)
            return {
                type = "toggle",
                text = text,
                tooltip = tipText,
                disabled = off,
                disabledTooltip = off and (f == gx and "Group XP" or "XP per Hour") or nil,
                getValue = function() return f.Get(key) end,
                setValue = function(val) Set(f, key, val and true or false) end,
            }
        end
        local function Num(f, key, text, min, max, step, off)
            return {
                type = "slider",
                text = text,
                min = min,
                max = max,
                step = step,
                isPercent = false,
                disabled = off,
                disabledTooltip = off and (f == gx and "Group XP" or "XP per Hour") or nil,
                getValue = function() return f.Get(key) end,
                setValue = function(val) Set(f, key, math.floor(val + 0.5)) end,
            }
        end
        local function xOff() return not xt.Get("enabled") end
        local function gOff() return not gx.Get("enabled") end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        heading, height = W:SectionHeader(parent, "XP PER HOUR", cursorY)
        cursorY = cursorY - height
        CUI.BuildSectionUnlockJump(
            heading,
            { key = "CUI_XPTicker", disabled = xOff, disabledTooltip = "XP per Hour" }
        )
        _, height = W:DualRow(
            parent,
            cursorY,
            Tog(
                xt,
                "enabled",
                "XP per Hour",
                "This session's XP per hour, the time to your next level, the session's time and how long your last levels took. Pause and reset on the card, or /cxp start, pause, reset."
            ),
            Tog(xt, "hideResting", "Hide While Resting", "Hides the card in inns and cities.", xOff)
        )
        cursorY = cursorY - height
        _, height = W:DualRow(
            parent,
            cursorY,
            Tog(xt, "splits", "Show Level Times", "Lists how long your last levels took on the card.", xOff),
            Num(xt, "history", "Levels Shown", 1, 10, 1, xOff)
        )
        cursorY = cursorY - height
        _, height = W:DualRow(
            parent,
            cursorY,
            Num(xt, "size", "Text Size", 10, 28, 1, xOff),
            Tog(xt, "kills", "Kills to Level", "How many kills like your last ten are left to your next level, on the card.", xOff)
        )
        cursorY = cursorY - height
        _, height = W:DualRow(
            parent,
            cursorY,
            Tog(xt, "ding", "Level-Up Summary", "On each new level, a chat line says how long the level took and how many kills and quests it needed.", xOff),
            CUI._KillXP and {
                type = "toggle",
                text = "Kill XP on Tooltips",
                tooltip = "A creature's tooltip says the experience you got the last time you killed one at your level, and about how many like it are left to your next level.",
                getValue = function() return CUI._KillXP.Get("enabled") end,
                setValue = function(val)
                    CUI._KillXP.Cfg().enabled = val and true or false
                    CUI._KillXP.Apply()
                end,
            } or { type = "label", text = "" }
        )
        cursorY = cursorY - height
        if CUI._LevelShot then
            _, height = W:DualRow(parent, cursorY, {
                type = "toggle",
                text = "Level-Up Screenshot",
                tooltip = "A moment after each new level, a screenshot is taken while the level-up glow is on screen. It is saved in your Screenshots folder.",
                getValue = function() return CUI._LevelShot.Get("enabled") end,
                setValue = function(val)
                    CUI._LevelShot.Cfg().enabled = val and true or false
                    CUI._LevelShot.Apply()
                end,
            }, {
                type = "toggle",
                text = "Boss Kill Screenshot",
                tooltip = "The first time this character kills each dungeon or raid boss, a screenshot is taken a moment later. It is saved in your Screenshots folder.",
                getValue = function() return CUI._LevelShot.Get("bossKills") end,
                setValue = function(val)
                    CUI._LevelShot.Cfg().bossKills = val and true or false
                    CUI._LevelShot.Apply()
                end,
            })
            cursorY = cursorY - height
        end
        if CUI._QuestXPNote then
            _, height = W:DualRow(parent, cursorY, {
                type = "toggle",
                text = "Quest XP Share",
                tooltip = "After you hand in a quest that gives experience, a chat line says how much of a level it was.",
                getValue = function() return CUI._QuestXPNote.Get("enabled") end,
                setValue = function(val)
                    CUI._QuestXPNote.Cfg().enabled = val and true or false
                    CUI._QuestXPNote.Apply()
                end,
            }, { type = "label", text = "" })
            cursorY = cursorY - height
        end

        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        heading, height = W:SectionHeader(parent, "GROUP XP", cursorY)
        cursorY = cursorY - height
        CUI.BuildSectionUnlockJump(
            heading,
            { key = "CUI_GroupXP", disabled = gOff, disabledTooltip = "Group XP" }
        )
        _, height = W:DualRow(
            parent,
            cursorY,
            Tog(
                gx,
                "enabled",
                "Group XP",
                "A bar per group member with their level and XP. They need CludesUI (or another addon that shares group XP)."
            ),
            Tog(gx, "showSelf", "Show Yourself", "Includes your own bar.", gOff)
        )
        cursorY = cursorY - height
        _, height = W:DualRow(
            parent,
            cursorY,
            Tog(gx, "raid", "Show in Raids", "Keeps the bars in a raid group. When off, they show only in a party.", gOff),
            Num(gx, "width", "Width", 160, 500, 10, gOff)
        )
        cursorY = cursorY - height
        _, height = W:DualRow(
            parent,
            cursorY,
            Num(gx, "size", "Text Size", 8, 20, 1, gOff),
            { type = "label", text = "" }
        )
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  ALT RESTED XP
    ---------------------------------------------------------------------------
    local AR = CUI._AltRested
    if AR then
        local function arOff() return not AR.Get("enabled") end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        _, height = W:SectionHeader(parent, "ALT RESTED XP", cursorY)
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Alt Rested XP",
            tooltip = "Remembers each character's rested XP as you log out, so /calts can show how rested your other characters are now and when they will be full (estimated: 5% of a level per 8 hours at an inn, a quarter of that elsewhere, up to a level and a half).",
            getValue = function() return not arOff() end,
            setValue = function(val)
                AR.Cfg().enabled = val and true or false
                AR.Apply()
            end,
        }, {
            type = "labeledButton",
            text = "Your Characters",
            buttonText = "Show",
            width = 90,
            disabled = arOff,
            disabledTooltip = "Alt Rested XP",
            tooltip = "Lists your other characters' rested XP in chat. Slash command: /calts.",
            onClick = function() AR.Show() end,
        })
        cursorY = cursorY - height
    end

    local RW = CUI._RestWarning
    if RW then
        if not AR then
            _, height = W:Spacer(parent, cursorY, 20)
            cursorY = cursorY - height
            _, height = W:SectionHeader(parent, "ALT RESTED XP", cursorY)
            cursorY = cursorY - height
        end
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Logout Rest Warning",
            tooltip = "Starting to log out or exit the game away from an inn or a city, while still leveling, warns you during the countdown: rested XP builds four times slower out there, so you can cancel and walk to an inn. Silent once your rested XP is full.",
            getValue = function() return RW.Get("enabled") end,
            setValue = function(val)
                RW.Cfg().enabled = val and true or false
                RW.Apply()
            end,
        }, CUI._AutoRep and {
            type = "toggle",
            text = "Auto Watch Reputation",
            tooltip = "Gaining reputation with a faction makes it the one your reputation bar follows, so the bar shows what you are working on. Losing reputation never changes it.",
            getValue = function() return CUI._AutoRep.Get("enabled") end,
            setValue = function(val)
                CUI._AutoRep.Cfg().enabled = val and true or false
                CUI._AutoRep.Apply()
            end,
        } or { type = "label", text = "" })
        cursorY = cursorY - height
        if CUI._AutoRep then
            _, height = W:DualRow(parent, cursorY, {
                type = "toggle",
                text = "Reputation to Next Standing",
                tooltip = "The reputation gain line in chat says how much is left to the next standing and about how many more gains like it that takes, for example (1,250 to Honored, about 17 more).",
                getValue = function() return CUI._AutoRep.Get("toNext") end,
                setValue = function(val)
                    CUI._AutoRep.Cfg().toNext = val and true or false
                    CUI._AutoRep.Apply()
                end,
            }, CUI._RestedFull and {
                type = "toggle",
                text = "Rested XP Full Note",
                tooltip = "While you rest at an inn or in a city, a chat line says once when your rested experience reaches its cap of a level and a half.",
                getValue = function() return CUI._RestedFull.Get("enabled") end,
                setValue = function(val)
                    CUI._RestedFull.Cfg().enabled = val and true or false
                    CUI._RestedFull.Apply()
                end,
            } or { type = "label", text = "" })
            cursorY = cursorY - height
        end
    end

    return math.abs(cursorY)
end
