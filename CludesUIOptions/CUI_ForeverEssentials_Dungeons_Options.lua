if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
-------------------------------------------------------------------------------
--  CUI_ForeverEssentials_Dungeons_Options.lua
--  Forever Tools > Dungeons: everything for dungeons and raids in one place:
--  the Dungeon Journal and Boss Kill History, the CC Marker
--  Bar, Res Helper, Interrupt Tracker, Who Pulled, Looking For Group, Group
--  Inspect, the Instance Tracker, Raid Debuffs and the Co-Tank Panel. Each section reads and writes its own feature's keys (the same
--  ones it had on the General page).
-------------------------------------------------------------------------------
if not CUI._ModuleNS["CludesUIForeverEssentials"] then return end

function _G._CUI_BuildForeverDungeonsPage(_, parent, yOffset)
    local W = CUI.Widgets
    local cursorY = yOffset
    local _, height, heading

    CUI:ClearContentHeader()

    ---------------------------------------------------------------------------
    --  DUNGEON JOURNAL
    ---------------------------------------------------------------------------
    if CUI._Journal then
        _, height = W:SectionHeader(parent, "DUNGEON JOURNAL", cursorY)
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "labeledButton",
            text = "Dungeon Journal",
            buttonText = "Open",
            width = 90,
            tooltip = "Every dungeon and raid: bosses in kill order, their loot and drop chances, a tip per boss, and the quests. It opens on the dungeon you are in. Alt+Shift-click an item to add it to your BiS list. Slash command: /cjournal.",
            onClick = function() CUI._Journal.Show() end,
        }, CUI._Journal.MapKey and {
            type = "toggle",
            text = "Open With the Map Key",
            tooltip = "Inside a dungeon, your world map key (M) opens the Journal on that dungeon: its map with every boss marked. Everywhere else it opens the world map as usual. The key switches over out of combat.",
            getValue = function() return CUI._Journal.MapKey.Get("enabled") end,
            setValue = function(val)
                CUI._Journal.MapKey.Cfg().enabled = val and true or false
                CUI._Journal.MapKey.Apply()
            end,
        } or { type = "label", text = "Opens on the dungeon you are in." })
        cursorY = cursorY - height
        local DS = CUI._DropSource
        if DS then
            _, height = W:DualRow(parent, cursorY, {
                type = "toggle",
                text = "Drop Source on Tooltips",
                tooltip = "An item's tooltip names the boss, chest or trash that drops it, the dungeon or raid, and the drop chance where it is known, from the Dungeon Journal's loot lists.",
                getValue = function() return DS.Get("enabled") end,
                setValue = function(val) DS.Cfg().enabled = val and true or false end,
            }, { type = "label", text = "" })
            cursorY = cursorY - height
        end
        local DQ = CUI._DungeonQuests
        if DQ then
            _, height = W:DualRow(parent, cursorY, {
                type = "toggle",
                text = "Dungeon Quests on Entering",
                tooltip = "A chat line as you enter a dungeon: how many of its quests are in your log, and how many you have not picked up yet (with where the first is given), and which group members are below its level range. Inside the dungeon, the Dungeon Quests button on the quest tracker lists them; click it to share yours with your group.",
                getValue = function() return DQ.Get("summary") end,
                setValue = function(val)
                    DQ.Cfg().summary = val and true or false
                    DQ.Apply()
                end,
            }, {
                type = "toggle",
                text = "Accept Shared Dungeon Quests",
                tooltip = "A dungeon quest a group member shares with you is accepted as it opens. Other quests still ask.",
                getValue = function() return DQ.Get("acceptShared") end,
                setValue = function(val)
                    DQ.Cfg().acceptShared = val and true or false
                    DQ.Apply()
                end,
            })
            cursorY = cursorY - height
            _, height = W:DualRow(parent, cursorY, {
                type = "toggle",
                text = "Turn-In Reminder on Leaving",
                tooltip = "Leaving a dungeon, a chat line names its quests you have now completed and where each was given, so none is forgotten.",
                getValue = function() return DQ.Get("turnIns") end,
                setValue = function(val) DQ.Cfg().turnIns = val and true or false end,
            }, { type = "label", text = "" })
            cursorY = cursorY - height
        end
        local BK = CUI._BossKills
        if BK then
            _, height = W:DualRow(parent, cursorY, {
                type = "toggle",
                text = "Boss Kill History",
                tooltip = "Remembers each boss this character kills: how many times, when, how long the fight took and who was with you. The Journal shows it under each boss, and a fight faster than your best says so in chat.",
                getValue = function() return BK.Get("enabled") end,
                setValue = function(val)
                    BK.Cfg().enabled = val and true or false
                    BK.Apply()
                end,
            }, {
                type = "labeledButton",
                text = "Forget This Character's Kills",
                buttonText = "Forget",
                width = 90,
                onClick = function() BK.Forget() end,
            })
            cursorY = cursorY - height
        end
        if CUI._DungeonProgress then
            _, height = W:DualRow(parent, cursorY, {
                type = "toggle",
                text = "Dungeon Progress Note",
                tooltip = "After each boss kill in a dungeon or raid, a chat line says how many of its bosses are down. A dungeon with wings counts the wing you are in.",
                getValue = function() return CUI._DungeonProgress.Get("enabled") end,
                setValue = function(val)
                    CUI._DungeonProgress.Cfg().enabled = val and true or false
                    CUI._DungeonProgress.Apply()
                end,
            }, { type = "label", text = "" })
            cursorY = cursorY - height
        end
    end

    ---------------------------------------------------------------------------
    --  CC MARKER BAR
    ---------------------------------------------------------------------------
    local CC = CUI._CCMarks
    if CC then
        local function Set(key, val)
            CC.Cfg()[key] = val
            CC.Apply()
        end
        local function cOff() return not CC.Get("enabled") end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        heading, height = W:SectionHeader(parent, "CC MARKER BAR", cursorY)
        cursorY = cursorY - height
        CUI.BuildSectionUnlockJump(heading, { key = "CUIFE_CCMarks", disabled = cOff, disabledTooltip = "CC Marker Bar" })
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "CC Marker Bar",
            tooltip = "A bar with the raid marks, plus CC: target a mob and press it to give it the crowd control that works on it (Polymorph, Sap, Shackle Undead, Hibernate, Banish or Freezing Trap) from someone in your group who can cast it, mark it and say so in chat. Right-click CC to choose the control and player yourself. Shift-drag to move it; /ccmark shows or hides it; key binding under CludesUI CC Marker Bar.",
            getValue = function() return not cOff() end,
            setValue = function(val) Set("enabled", val and true or false) end,
        }, {
            type = "toggle",
            text = "Only in Dungeons and Raids",
            disabled = cOff,
            disabledTooltip = "CC Marker Bar",
            tooltip = "Shows the bar only inside dungeons and raids.",
            getValue = function() return CC.Get("instancesOnly") end,
            setValue = function(val) Set("instancesOnly", val and true or false) end,
        })
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Announce in Chat",
            disabled = cOff,
            disabledTooltip = "CC Marker Bar",
            tooltip = "Each assignment goes to group chat as you make it, for example {Moon} Polymorph: Frostbolt.",
            getValue = function() return CC.Get("announce") end,
            setValue = function(val) Set("announce", val and true or false) end,
        }, {
            type = "toggle",
            text = "Whisper the Player",
            disabled = cOff,
            disabledTooltip = "CC Marker Bar",
            tooltip = "Whispers the player you gave the crowd control to.",
            getValue = function() return CC.Get("whisper") end,
            setValue = function(val) Set("whisper", val and true or false) end,
        })
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Clear After Each Fight",
            disabled = cOff,
            disabledTooltip = "CC Marker Bar",
            tooltip = "Forgets the assignments when combat ends, ready for the next pull.",
            getValue = function() return CC.Get("resetAfterCombat") end,
            setValue = function(val) Set("resetAfterCombat", val and true or false) end,
        }, {
            type = "slider",
            text = "Bar Scale",
            min = 0.6,
            max = 1.6,
            step = 0.05,
            isPercent = false,
            disabled = cOff,
            disabledTooltip = "CC Marker Bar",
            tooltip = "Makes the bar bigger or smaller.",
            getValue = function() return CC.Get("scale") end,
            setValue = function(val) Set("scale", math.floor(val * 100 + 0.5) / 100) end,
        })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  RES HELPER
    ---------------------------------------------------------------------------
    local RH = CUI._ResHelper
    if RH then
        local function rOff() return not RH.Get("enabled") end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        heading, height = W:SectionHeader(parent, "RES HELPER", cursorY)
        cursorY = cursorY - height
        CUI.BuildSectionUnlockJump(heading, { key = "CUIFE_ResHelper", disabled = rOff, disabledTooltip = "Res Helper" })
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Res Helper",
            tooltip = "After a wipe, a list of your dead group members: click a name to cast your resurrection on them. Shows out of combat, in a group, when you know a resurrection (Priest, Paladin, Shaman or Druid). Players already being resurrected are marked.",
            getValue = function() return not rOff() end,
            setValue = function(val)
                RH.Cfg().enabled = val and true or false
                RH.Apply()
            end,
        }, {
            type = "toggle",
            text = "Say Who You Resurrect",
            disabled = rOff,
            disabledTooltip = "Res Helper",
            tooltip = "Says \"Resurrecting <name>\" in group chat as you start, so two healers do not pick the same player.",
            getValue = function() return RH.Get("announce") end,
            setValue = function(val)
                RH.Cfg().announce = val and true or false
                RH.Apply()
            end,
        })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  INTERRUPT TRACKER
    ---------------------------------------------------------------------------
    local KT = CUI._KickTracker
    if KT then
        local function kOff() return not KT.Get("enabled") end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        heading, height = W:SectionHeader(parent, "INTERRUPT TRACKER", cursorY)
        cursorY = cursorY - height
        CUI.BuildSectionUnlockJump(heading, { key = "CUIFE_KickTracker", disabled = kOff, disabledTooltip = "Interrupt Tracker" })
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Interrupt Tracker",
            tooltip = "Your group's interrupts (Kick, Pummel or Shield Bash, Earth Shock, Counterspell) in a small list: ready or how long until it is, the first ready one marked next. Call Order posts a kick order to the group. Read from your group's casts, so it works for everyone.",
            getValue = function() return not kOff() end,
            setValue = function(val)
                KT.Cfg().enabled = val and true or false
                KT.Apply()
            end,
        }, {
            type = "toggle",
            text = "Only in Dungeons and Raids",
            disabled = kOff,
            disabledTooltip = "Interrupt Tracker",
            tooltip = "Shows the list only inside dungeons and raids.",
            getValue = function() return KT.Get("instancesOnly") end,
            setValue = function(val)
                KT.Cfg().instancesOnly = val and true or false
                KT.Apply()
            end,
        })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  REPAIR CHECK
    ---------------------------------------------------------------------------
    local GC = CUI._GearCheck
    if GC then
        local function gcOff() return not GC.Get("enabled") end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        _, height = W:SectionHeader(parent, "REPAIR CHECK", cursorY)
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Repair Check on Entering",
            tooltip = "Walking into a dungeon or raid, chat names any piece of your gear below the durability you choose, broken ones first, so you can repair before the first pull.",
            getValue = function() return not gcOff() end,
            setValue = function(val)
                GC.Cfg().enabled = val and true or false
                GC.Apply()
            end,
        }, {
            type = "slider",
            text = "Warn Below (%)",
            tooltip = "Gear below this durability is named in chat when you walk in.",
            min = 10,
            max = 90,
            step = 5,
            disabled = gcOff,
            disabledTooltip = "Repair Check on Entering",
            getValue = function() return GC.Get("below") end,
            setValue = function(val) GC.Cfg().below = math.floor(val + 0.5) end,
        })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  WHO PULLED
    ---------------------------------------------------------------------------
    local PW = CUI._PullWatch
    if PW then
        local function wOff() return not PW.Get("enabled") end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        _, height = W:SectionHeader(parent, "WHO PULLED", cursorY)
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Who Pulled",
            tooltip = "In a dungeon or raid group, says who was first into each fight, for example Pull: Sneaky on Defias Thug, or Holy was attacked first when a mob came to the group.",
            getValue = function() return not wOff() end,
            setValue = function(val)
                PW.Cfg().enabled = val and true or false
                PW.Apply()
            end,
        }, {
            type = "toggle",
            text = "Say in Group",
            disabled = wOff,
            disabledTooltip = "Who Pulled",
            tooltip = "Says it in group chat, except when the tank pulled. When off, only you see it.",
            getValue = function() return PW.Get("say") end,
            setValue = function(val)
                PW.Cfg().say = val and true or false
                PW.Apply()
            end,
        })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  LOOKING FOR GROUP
    ---------------------------------------------------------------------------
    local LF = CUI._LFG
    if LF then
        local function Set(key, val)
            LF.Cfg()[key] = val
            LF.Apply()
        end
        local function lOff() return not LF.Get("enabled") end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        _, height = W:SectionHeader(parent, "LOOKING FOR GROUP", cursorY)
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "labeledButton",
            text = "Looking for Group",
            buttonText = "Open",
            width = 90,
            tooltip = "A better window for the game's group finder: search in the Group Finder (its button opens it) and every group found shows here with the leader's zone, roles and age, filtered to your level or a dungeon, with sorts and Whisper on each. CludesUI players also see each other's Gear Score, boss kills and quests, and can apply to a group and be invited. /clfg opens it too.",
            onClick = function()
                LF.Show()
                CUI:RefreshPage()
            end,
        }, {
            type = "toggle",
            text = "Looking for Group",
            tooltip = "Turns it on (opening the window does too). While you are listed, CludesUI players can ask for your card and apply.",
            getValue = function() return not lOff() end,
            setValue = function(val) Set("enabled", val and true or false) end,
        })
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Share My Gear Score",
            disabled = lOff,
            disabledTooltip = "Looking for Group",
            tooltip = "Your Gear Score on the card other CludesUI players see.",
            getValue = function() return LF.Get("shareScore") end,
            setValue = function(val) Set("shareScore", val and true or false) end,
        }, {
            type = "toggle",
            text = "Share My Boss Kills",
            disabled = lOff,
            disabledTooltip = "Looking for Group",
            tooltip = "How often you have killed each boss of the dungeon (from Boss Kill History).",
            getValue = function() return LF.Get("shareKills") end,
            setValue = function(val) Set("shareKills", val and true or false) end,
        })
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Share My Quests",
            disabled = lOff,
            disabledTooltip = "Looking for Group",
            tooltip = "The dungeon's quests in your log, and the ones you still need.",
            getValue = function() return LF.Get("shareQuests") end,
            setValue = function(val) Set("shareQuests", val and true or false) end,
        }, { type = "label", text = "" })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  GROUP INSPECT
    ---------------------------------------------------------------------------
    if CUI._GroupInspect then
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        _, height = W:SectionHeader(parent, "GROUP INSPECT", cursorY)
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "labeledButton",
            text = "Group Inspect",
            buttonText = "Open",
            width = 90,
            tooltip = "Everyone in your group with their level, item level and unenchanted slots. Click a name to open the game's inspect window on them. Slash command: /cinspect.",
            onClick = function() CUI._GroupInspect.Show() end,
        }, { type = "label", text = "Players out of range answer when they come closer." })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  INSTANCE TRACKER
    ---------------------------------------------------------------------------
    local IT = CUI._InstanceTracker
    if IT then
        local function itOff() return not IT.Get("enabled") end
        local function ITSet(key, val)
            IT.Cfg()[key] = val
            IT.Apply()
        end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        heading, height = W:SectionHeader(parent, "INSTANCE TRACKER", cursorY)
        cursorY = cursorY - height
        CUI.BuildSectionUnlockJump(
            heading,
            { key = "CUI_InstanceTracker", disabled = itOff, disabledTooltip = "Instance Tracker" }
        )
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Instance Tracker",
            tooltip = "Counts the new dungeons and raids your account enters in a rolling hour against the cap, times your runs, and prints a summary when you leave (time, bosses, XP, gold and the blue and purple items you looted). Re-entering the same copy does not count again.",
            getValue = function() return not itOff() end,
            setValue = function(val) ITSet("enabled", val and true or false) end,
        }, {
            type = "slider",
            text = "Hourly Cap",
            min = 1,
            max = 30,
            step = 1,
            isPercent = false,
            disabled = itOff,
            disabledTooltip = "Instance Tracker",
            tooltip = "WoW Forever allows 10 new instances an hour per account. Change this only if the game does.",
            getValue = function() return IT.Get("cap") end,
            setValue = function(val) ITSet("cap", math.floor(val + 0.5)) end,
        })
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Show the Counter",
            tooltip = "A small counter on screen with how many new instances your account has entered this hour, and inside a dungeon the run: its time from the first pull, bosses, wipes, gold made and your best clear.",
            disabled = itOff,
            disabledTooltip = "Instance Tracker",
            getValue = function() return IT.Get("hud") end,
            setValue = function(val) ITSet("hud", val and true or false) end,
        }, {
            type = "toggle",
            text = "Summary When You Leave",
            tooltip = "Leaving a dungeon, a chat line sums up the run: time, bosses, XP, gold and the blue and purple items you looted.",
            disabled = itOff,
            disabledTooltip = "Instance Tracker",
            getValue = function() return IT.Get("summary") end,
            setValue = function(val) ITSet("summary", val and true or false) end,
        })
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Past Runs When You Enter",
            disabled = itOff,
            disabledTooltip = "Instance Tracker",
            tooltip = "Entering a dungeon you have cleared before, chat says your best time there and your average. Only runs with a boss killed count.",
            getValue = function() return IT.Get("pastRuns") end,
            setValue = function(val) ITSet("pastRuns", val and true or false) end,
        }, CUI._InstanceReset and {
            type = "labeledButton",
            text = "Reset Dungeons",
            buttonText = "Reset",
            width = 90,
            tooltip = "Resets your dungeons, or says why it cannot (leave the dungeon first, or only the group leader can). Slash command: /creset.",
            onClick = function() CUI._InstanceReset.Reset() end,
        } or { type = "label", text = "" })
        cursorY = cursorY - height
        if CUI._RunLog then
            _, height = W:DualRow(parent, cursorY, {
                type = "labeledButton",
                text = "Dungeon Runs",
                buttonText = "Open",
                width = 90,
                tooltip = "Your last runs in one window: time, bosses, deaths and wipes, gold and what the loot is worth. Hover a run for its bosses, party and loot. Slash command: /cruns.",
                onClick = function() CUI._RunLog.Toggle() end,
            }, { type = "label", text = "" })
            cursorY = cursorY - height
        end
        if not itOff() then
            local runs = IT.Runs()
            for idx = 1, math.min(#runs, 6), 2 do
                local function Run(r)
                    if not r then return { type = "label", text = "" } end
                    return {
                        type = "label",
                        text = ("%s  |cff9aa6b2%d:%02d, %d deaths, %d items|r"):format(
                            r.name or "?",
                            math.floor(r.seconds / 60),
                            r.seconds % 60,
                            r.deaths or 0,
                            r.items or 0
                        ),
                    }
                end
                _, height = W:DualRow(parent, cursorY, Run(runs[idx]), Run(runs[idx + 1]))
                cursorY = cursorY - height
            end
        end
    end

    ---------------------------------------------------------------------------
    --  RAID DEBUFFS
    ---------------------------------------------------------------------------
    local RD = CUI._RaidDebuffs
    if RD then
        local function rdOff() return not RD.Get("enabled") end
        local function RDSet(key, val)
            RD.Cfg()[key] = val
            RD.Apply()
        end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        heading, height = W:SectionHeader(parent, "RAID DEBUFFS", cursorY)
        cursorY = cursorY - height
        CUI.BuildSectionUnlockJump(
            heading,
            { key = "CUI_RaidDebuffs", disabled = rdOff, disabledTooltip = "Raid Debuffs" }
        )
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Raid Debuffs",
            tooltip = "Icons on your enemy target for the raid debuffs you pick: bright while up with their time, dim while missing. Changes to the picks apply out of combat.",
            getValue = function() return not rdOff() end,
            setValue = function(val) RDSet("enabled", val and true or false) end,
        }, {
            type = "toggle",
            text = "Only in a Group",
            tooltip = "Shows the icons only while you are in a group.",
            disabled = rdOff,
            disabledTooltip = "Raid Debuffs",
            getValue = function() return RD.Get("groupOnly") end,
            setValue = function(val) RDSet("groupOnly", val and true or false) end,
        })
        cursorY = cursorY - height
        local entries = RD.Debuffs
        for idx = 1, #entries, 2 do
            local function Toggle(d)
                if not d then return { type = "label", text = "" } end
                return {
                    type = "toggle",
                    text = d.label,
                    disabled = rdOff,
                    disabledTooltip = "Raid Debuffs",
                    getValue = function() return RD.Get("pick_" .. d.key) end,
                    setValue = function(val) RDSet("pick_" .. d.key, val and true or false) end,
                }
            end
            _, height = W:DualRow(parent, cursorY, Toggle(entries[idx]), Toggle(entries[idx + 1]))
            cursorY = cursorY - height
        end
        _, height = W:DualRow(parent, cursorY, {
            type = "slider",
            text = "Icon Size",
            min = 16,
            max = 64,
            step = 1,
            isPercent = false,
            disabled = rdOff,
            disabledTooltip = "Raid Debuffs",
            getValue = function() return RD.Get("iconSize") end,
            setValue = function(val) RDSet("iconSize", math.floor(val + 0.5)) end,
        }, { type = "label", text = "" })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  CO-TANK PANEL
    ---------------------------------------------------------------------------
    local CT = CUI._CoTank
    if CT then
        local function ctOff() return not CT.Get("enabled") end
        local function CTSet(key, val)
            CT.Cfg()[key] = val
            CT.Apply()
        end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        heading, height = W:SectionHeader(parent, "CO-TANK PANEL", cursorY)
        cursorY = cursorY - height
        CUI.BuildSectionUnlockJump(
            heading,
            { key = "CUI_CoTank", disabled = ctOff, disabledTooltip = "Co-Tank Panel" }
        )
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Co-Tank Panel",
            tooltip = "The other tank's health and every debuff on them, so a swap is easy to call. Shows in a group with another tank: the name you pin, else the raid's Main Tank, else the player with the Tank role. Changes apply out of combat.",
            getValue = function() return not ctOff() end,
            setValue = function(val) CTSet("enabled", val and true or false) end,
        }, {
            type = "toggle",
            text = "Click to Target",
            tooltip = "Clicking the health bar targets the co-tank.",
            disabled = ctOff,
            disabledTooltip = "Co-Tank Panel",
            getValue = function() return CT.Get("clickTarget") end,
            setValue = function(val) CTSet("clickTarget", val and true or false) end,
        })
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "input",
            text = "Pin Co-Tank",
            inputWidth = 140,
            inputStyle = "popup",
            placeholder = "Player name",
            tooltip = "Always show this player while they are in your group. Leave it empty to find the co-tank by Main Tank or Tank role.",
            disabled = ctOff,
            disabledTooltip = "Co-Tank Panel",
            getValue = function() return CT.Get("pinned") end,
            setValue = function(text) CTSet("pinned", text or "") end,
        }, {
            type = "labeledButton",
            text = "Current Co-Tank",
            buttonText = "Pin",
            width = 90,
            tooltip = "Pins the player the panel shows now.",
            disabled = ctOff,
            disabledTooltip = "Co-Tank Panel",
            onClick = function()
                if CT.PinCurrent() then
                    CT.Apply()
                    if CUI.RefreshPage then CUI:RefreshPage() end
                end
            end,
        })
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "slider",
            text = "Width",
            min = 100,
            max = 320,
            step = 1,
            isPercent = false,
            disabled = ctOff,
            disabledTooltip = "Co-Tank Panel",
            getValue = function() return CT.Get("width") end,
            setValue = function(val) CTSet("width", math.floor(val + 0.5)) end,
        }, {
            type = "slider",
            text = "Health Bar Height",
            min = 12,
            max = 40,
            step = 1,
            isPercent = false,
            disabled = ctOff,
            disabledTooltip = "Co-Tank Panel",
            getValue = function() return CT.Get("barHeight") end,
            setValue = function(val) CTSet("barHeight", math.floor(val + 0.5)) end,
        })
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "slider",
            text = "Debuff Icons",
            tooltip = "How many debuffs show by the health bar. 0 hides the row.",
            min = 0,
            max = 10,
            step = 1,
            isPercent = false,
            disabled = ctOff,
            disabledTooltip = "Co-Tank Panel",
            getValue = function() return CT.Get("debuffMax") end,
            setValue = function(val) CTSet("debuffMax", math.floor(val + 0.5)) end,
        }, {
            type = "slider",
            text = "Icon Size",
            min = 16,
            max = 48,
            step = 1,
            isPercent = false,
            disabled = ctOff,
            disabledTooltip = "Co-Tank Panel",
            getValue = function() return CT.Get("iconSize") end,
            setValue = function(val) CTSet("iconSize", math.floor(val + 0.5)) end,
        })
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "dropdown",
            text = "Debuff Position",
            tooltip = "Where the debuff row sits: below, above, left or right of the health bar.",
            values = { below = "Below", above = "Above", left = "Left", right = "Right" },
            order = { "below", "above", "left", "right" },
            disabled = ctOff,
            disabledTooltip = "Co-Tank Panel",
            getValue = function() return CT.Get("debuffPosition") end,
            setValue = function(val) CTSet("debuffPosition", val) end,
        })
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Time Left",
            tooltip = "The time left on each debuff.",
            disabled = ctOff,
            disabledTooltip = "Co-Tank Panel",
            getValue = function() return CT.Get("timer") end,
            setValue = function(val) CTSet("timer", val and true or false) end,
        }, {
            type = "toggle",
            text = "Stacks",
            tooltip = "The stack count on each debuff.",
            disabled = ctOff,
            disabledTooltip = "Co-Tank Panel",
            getValue = function() return CT.Get("count") end,
            setValue = function(val) CTSet("count", val and true or false) end,
        })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  SUMMONS
    ---------------------------------------------------------------------------
    local AS = CUI._AutoSummon
    if AS then
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        _, height = W:SectionHeader(parent, "SUMMONS", cursorY)
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Auto Accept Summon",
            tooltip = "A warlock's or meeting stone summon is accepted for you after a moment, and chat says who summoned you and where to. Never in combat: the game's own prompt stays up, and the summon is accepted once the fight ends if it is still waiting.",
            getValue = function() return AS.Get("enabled") end,
            setValue = function(val)
                AS.Cfg().enabled = val and true or false
                AS.Apply()
            end,
        }, { type = "label", text = "" })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  GROUP JOINS
    ---------------------------------------------------------------------------
    local GJ = CUI._GroupJoin
    if GJ then
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        _, height = W:SectionHeader(parent, "GROUP JOINS", cursorY)
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Group Join Note",
            tooltip = "When someone joins your party, a chat line gives their level and class. Not in raids.",
            getValue = function() return GJ.Get("enabled") end,
            setValue = function(val)
                GJ.Cfg().enabled = val and true or false
                GJ.Apply()
            end,
        }, CUI._WhisperInvite and {
            type = "toggle",
            text = "Whisper Invite",
            tooltip = "Someone who whispers you just inv or invite gets a party invite, and chat says so. When you cannot invite, chat says why.",
            getValue = function() return CUI._WhisperInvite.Get("enabled") end,
            setValue = function(val)
                CUI._WhisperInvite.Cfg().enabled = val and true or false
                CUI._WhisperInvite.Apply()
            end,
        } or { type = "label", text = "" })
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Group Level-Up Note",
            tooltip = "When a party member gains a level, a chat line says so with their new level.",
            getValue = function() return GJ.Get("levels") end,
            setValue = function(val)
                GJ.Cfg().levels = val and true or false
                GJ.Apply()
            end,
        }, { type = "label", text = "" })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  WEEKLY CHECKLIST
    ---------------------------------------------------------------------------
    local WC = CUI._WeeklyChecklist
    if WC then
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        _, height = W:SectionHeader(parent, "WEEKLY CHECKLIST", cursorY)
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "labeledButton",
            text = "Weekly Checklist",
            buttonText = "Open",
            width = 90,
            tooltip = "What a level 60 does each week: Pix Xizzix's weekly quest in Booty Bay, the PvP season journey tasks, the three raids, the Onyxia attunement and ready profession cooldowns. Ticked by what the game says where it can. Slash command: /cweekly. Any data bar can show it as the CludesUI Weekly data broker (Info Bar > Data Broker block).",
            onClick = function() WC.Toggle() end,
        }, {
            type = "toggle",
            text = "Remind at Login",
            tooltip = "At level 60, logging in says how many weekly items are left.",
            getValue = function() return WC.Get("remind") end,
            setValue = function(val)
                WC.Cfg().remind = val and true or false
                WC.Apply()
            end,
        })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  RAID CHECK
    ---------------------------------------------------------------------------
    local RC = CUI._RaidCheck
    if RC then
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        _, height = W:SectionHeader(parent, "RAID CHECK", cursorY)
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "labeledButton",
            text = "Raid Check",
            buttonText = "Check",
            width = 90,
            tooltip = "Who in your group is offline, in another zone (needs a summon), dead or below level 60, and how many tanks, healers and damage dealers you have. Shown to you only. Slash command: /craidcheck, or /craidcheck post to say it in group chat.",
            onClick = function() RC.Show() end,
        }, {
            type = "toggle",
            text = "Check on Ready Check",
            tooltip = "When you start a ready check, the raid check shows in your chat too.",
            getValue = function() return RC.Get("onReadyCheck") end,
            setValue = function(val)
                RC.Cfg().onReadyCheck = val and true or false
                RC.Apply()
            end,
        })
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Ready Check Summary",
            tooltip = "When a ready check you started ends, one chat line says who was not ready and who did not answer.",
            getValue = function() return RC.Get("readySummary") end,
            setValue = function(val)
                RC.Cfg().readySummary = val and true or false
                RC.Apply()
            end,
        }, {
            type = "toggle",
            text = "Drakefire Amulet Check",
            tooltip = "At level 60, the raid check also asks other CludesUI users in the group whether they carry the Drakefire Amulet for Onyxia's Lair, and says who has it, who does not and who did not answer, plus the group's fire resistance (average and lowest) and the most worn-down gear. Nothing shows in anyone's chat. Your game answers other players' checks the same way.",
            getValue = function() return RC.Get("amulet") end,
            setValue = function(val)
                RC.Cfg().amulet = val and true or false
                RC.Apply()
            end,
        })
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Buffs in the Raid Check",
            tooltip = "The raid check also names who is missing Fortitude, Mark of the Wild or Arcane Intellect (when that class is in the group), who is not Well Fed and, in a raid, who has no flask. It reads buffs out of combat only, from players near you.",
            getValue = function() return RC.Get("buffs") end,
            setValue = function(val) RC.Cfg().buffs = val and true or false end,
        }, { type = "label", text = "" })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  BOSS ALERTS
    ---------------------------------------------------------------------------
    local BA = CUI._BossAlerts
    if BA then
        local function baOff() return not BA.Get("enabled") end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        _, height = W:SectionHeader(parent, "BOSS ALERTS", cursorY)
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Boss Alerts",
            tooltip = "In Onyxia's Lair, her emotes and yells become a big warning in the middle of the screen saying what to do: Deep Breath, when she takes off and when she lands. Read from her own lines, never the combat log.",
            getValue = function() return not baOff() end,
            setValue = function(val)
                BA.Cfg().enabled = val and true or false
                BA.Apply()
            end,
        }, {
            type = "toggle",
            text = "Alert Sound",
            disabled = baOff,
            disabledTooltip = "Boss Alerts",
            tooltip = "Plays the raid warning sound with each alert.",
            getValue = function() return BA.Get("sound") end,
            setValue = function(val) BA.Cfg().sound = val and true or false end,
        })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  UNDERMINE REALS
    ---------------------------------------------------------------------------
    local RR = CUI._RealReminder
    if RR then
        local function rrOff() return not RR.Get("enabled") end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        _, height = W:SectionHeader(parent, "UNDERMINE REALS", cursorY)
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Undermine Real Reminder",
            tooltip = "At level 60, after a boss kill in Blackrock Depths, Blackrock Spire, Dire Maul, Scholomance or Stratholme, a warning to loot the boss if no Tarnished Undermine Real reaches your bags within 30 seconds. Bosses drop one on their first kill of the day, so a boss you already killed today is skipped.",
            getValue = function() return not rrOff() end,
            setValue = function(val)
                RR.Cfg().enabled = val and true or false
                RR.Apply()
            end,
        }, {
            type = "toggle",
            text = "Reminder Sound",
            disabled = rrOff,
            disabledTooltip = "Undermine Real Reminder",
            tooltip = "Plays the raid warning sound with the reminder.",
            getValue = function() return RR.Get("sound") end,
            setValue = function(val) RR.Cfg().sound = val and true or false end,
        })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  LFM BOARD
    ---------------------------------------------------------------------------
    local LB = CUI._LFMBoard
    if LB then
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        _, height = W:SectionHeader(parent, "LFM BOARD", cursorY)
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "LFM Board",
            tooltip = "Gathers group adverts from the public chat channels (LFM Deadmines, LF2M Strat and the like) into one list with the dungeon, who posted it and how long ago. Chat itself is not changed.",
            getValue = function() return LB.Get("enabled") end,
            setValue = function(val)
                LB.Cfg().enabled = val and true or false
                LB.Apply()
            end,
        }, {
            type = "labeledButton",
            text = "Group Adverts",
            buttonText = "Open",
            width = 90,
            tooltip = "Opens the LFM Board. Click an advert to whisper its poster; right-click it to watch its dungeon, so new adverts for it play a sound and put a line in chat. Slash command: /cboard.",
            onClick = function() LB.Toggle() end,
        })
        cursorY = cursorY - height
    end

    return math.abs(cursorY)
end
