if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
-------------------------------------------------------------------------------
--  CUI_ForeverEssentials_PvP_Options.lua
--  Forever Tools > PvP: enemy detection, Kill on Sight, sharing and extras.
-------------------------------------------------------------------------------
if not CUI._ModuleNS["CludesUIForeverEssentials"] then return end

function _G._CUI_BuildForeverPvPPage(_, parent, yOffset)
    local P = CUI._PvP
    if not P then return 0 end
    local W = CUI.Widgets
    local cursorY = yOffset
    local _, height
    local rowConf = P.Cfg()
    local function Off() return not P.Get("enabled") end
    local function Tog(key, text, tipText, off)
        return {
            type = "toggle",
            text = text,
            tooltip = tipText,
            disabled = off,
            disabledTooltip = off and "Enemy Detection" or nil,
            getValue = function() return P.Get(key) end,
            setValue = function(val)
                rowConf[key] = val and true or false
                P.Apply()
            end,
        }
    end

    CUI:ClearContentHeader()

    _, height = W:SectionHeader(parent, "ENEMY DETECTION", cursorY)
    cursorY = cursorY - height
    _, height = W:DualRow(
        parent,
        cursorY,
        Tog(
            "enabled",
            "Enemy Detection",
            "Keeps a list of enemy players around you, spotted through nameplates, your target, focus and mouseover. Turn on enemy nameplates (Ctrl+V) to spot the most; while this is on, nameplates reach 60 yards. Paused in dungeons, raids and sanctuaries."
        ),
        Tog(
            "autoShow",
            "Open List on a New Enemy",
            "Pops the enemy list open on the Nearby tab when someone new is spotted. It cannot open during combat.",
            Off
        )
    )
    cursorY = cursorY - height
    _, height = W:DualRow(parent, cursorY, {
        type = "labeledButton",
        text = "Enemy List",
        buttonText = "Open",
        width = 90,
        tooltip = "Shows who is nearby, who you saw in the last hour, your Kill on Sight list and your ignore list. Click a name to target them. Slash command: /cpvp.",
        onClick = function() P.Show() end,
    }, {
        type = "labeledButton",
        text = "Statistics",
        buttonText = "Open",
        width = 90,
        tooltip = "Every enemy you have run into, with your wins and losses against each one. Searchable. Slash command: /cpvp stats.",
        onClick = function() P.Stats() end,
    })
    cursorY = cursorY - height
    _, height = W:DualRow(parent, cursorY, {
        type = "slider",
        text = "Keep on Nearby List For (seconds)",
        min = 30,
        max = 300,
        step = 30,
        isPercent = false,
        disabled = Off,
        disabledTooltip = "Enemy Detection",
        tooltip = "Seconds an enemy stays on the Nearby list after you last saw them.",
        getValue = function() return P.Get("removeAfter") end,
        setValue = function(val) rowConf.removeAfter = math.floor(val + 0.5) end,
    }, {
        type = "slider",
        text = "Rows in the List",
        tooltip = "How many enemies the list shows at once.",
        min = 5,
        max = 25,
        step = 1,
        isPercent = false,
        disabled = Off,
        disabledTooltip = "Enemy Detection",
        getValue = function() return P.Get("rows") end,
        setValue = function(val) rowConf.rows = math.floor(val + 0.5) end,
    })
    cursorY = cursorY - height
    _, height = W:DualRow(
        parent,
        cursorY,
        Tog(
            "battlegrounds",
            "Detect in Battlegrounds",
            "Keeps detecting enemies inside battlegrounds too. Off by default.",
            Off
        ),
        { type = "label", text = "" }
    )
    cursorY = cursorY - height

    _, height = W:SectionHeader(parent, "ALERTS", cursorY)
    cursorY = cursorY - height
    _, height = W:DualRow(
        parent,
        cursorY,
        Tog(
            "sound",
            "Play Alert Sounds",
            "A sound when someone new is spotted, and an alarm for Kill on Sight enemies and enemies going into stealth.",
            Off
        ),
        Tog(
            "stealthWarn",
            "Warn When an Enemy Stealths",
            "A warning on screen when an enemy you can see vanishes into Stealth or Prowl.",
            Off
        )
    )
    cursorY = cursorY - height
    _, height = W:DualRow(
        parent,
        cursorY,
        Tog(
            "targetWarn",
            "Warn When an Enemy Targets You",
            "A warning on screen and an alarm when an enemy player you can see targets you. Once per enemy until they have stopped for 10 seconds. Nameplates show the most enemies.",
            Off
        ),
        { type = "label", text = "" }
    )
    cursorY = cursorY - height
    _, height = W:DualRow(
        parent,
        cursorY,
        Tog(
            "kosWarn",
            "Warn on Kill on Sight",
            "A warning on screen when someone on your Kill on Sight list is spotted.",
            Off
        ),
        Tog(
            "kosGuildWarn",
            "Include Their Guildmates",
            "Warns you about members of a Kill on Sight player's guild.",
            Off
        )
    )
    cursorY = cursorY - height
    _, height = W:DualRow(
        parent,
        cursorY,
        Tog(
            "announceKoS",
            "Tell Group About Kill on Sight",
            "Posts a message in party or raid chat when a Kill on Sight enemy is spotted.",
            Off
        ),
        { type = "label", text = "" }
    )
    cursorY = cursorY - height

    _, height = W:SectionHeader(parent, "SHARING AND TOOLS", cursorY)
    cursorY = cursorY - height
    _, height = W:DualRow(
        parent,
        cursorY,
        Tog(
            "share",
            "Share What I Spot",
            "Sends the enemies you spot to your party, raid and guild. Anyone there running CludesUI or Spy in your zone gets them.",
            Off
        ),
        Tog(
            "useShared",
            "Use What Others Spot",
            "Adds enemies your party, raid and guild spot in your zone to your own list.",
            Off
        )
    )
    cursorY = cursorY - height
    _, height = W:DualRow(
        parent,
        cursorY,
        Tog(
            "kosButton",
            "Kill on Sight Button on Target",
            "A small KoS button above your target frame when you target an enemy player. Click to add or remove them; right-click for more.",
            Off
        ),
        Tog(
            "minimapTip",
            "Enemy Details on Minimap",
            "With Track Humanoids on, hovering a player dot on the minimap shows their level and class if you have met them.",
            Off
        )
    )
    cursorY = cursorY - height

    _, height = W:SectionHeader(parent, "WATCH LIST AND MAP", cursorY)
    cursorY = cursorY - height
    _, height = W:DualRow(
        parent,
        cursorY,
        Tog(
            "watchWarn",
            "Warn When a Watched Player Is Near",
            "Your watch list is for players on your own side you want to avoid, like a ninja looter or a griefer. Add someone from their right-click menu or with /cpvp watch First Last: reason, and see the list with /cpvp watchlist.",
            Off
        ),
        Tog(
            "watchGroupWarn",
            "Warn When One Joins My Group",
            "Warns you when someone on your watch list is in your party or raid.",
            Off
        )
    )
    cursorY = cursorY - height
    _, height = W:DualRow(
        parent,
        cursorY,
        Tog(
            "combatMap",
            "Fights on the World Map",
            "Drops a skull on the world map wherever you won (green) or lost (red) a fight.",
            Off
        ),
        {
            type = "input",
            text = "Pause Detection In",
            inputWidth = 160,
            inputStyle = "popup",
            placeholder = "Booty Bay, Gadgetzan",
            tooltip = "Zones or subzones, separated by commas, where enemy detection pauses (a city you idle in, for example).",
            disabled = Off,
            disabledTooltip = "Enemy Detection",
            getValue = function() return P.Get("offZones") end,
            setValue = function(text) rowConf.offZones = text or "" end,
        }
    )
    cursorY = cursorY - height

    ---------------------------------------------------------------------------
    --  DUELS
    ---------------------------------------------------------------------------
    local DD = CUI._DeclineDuels
    if DD then
        local function ddOff() return not DD.Get("enabled") end
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        _, height = W:SectionHeader(parent, "DUELS", cursorY)
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Decline Duels",
            tooltip = "Duel requests are turned down for you, and chat says who asked.",
            getValue = function() return not ddOff() end,
            setValue = function(val)
                DD.Cfg().enabled = val and true or false
                DD.Apply()
            end,
        }, {
            type = "toggle",
            text = "Allow Friends and Guild",
            tooltip = "Duels from your friends (game or Battle.net) and your guild still show the game's prompt.",
            disabled = ddOff,
            disabledTooltip = "Decline Duels",
            getValue = function() return DD.Get("allowFriends") end,
            setValue = function(val) DD.Cfg().allowFriends = val and true or false end,
        })
        cursorY = cursorY - height
    end

    ---------------------------------------------------------------------------
    --  BATTLEGROUNDS
    ---------------------------------------------------------------------------
    local BR = CUI._BGRelease
    if BR then
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        _, height = W:SectionHeader(parent, "BATTLEGROUNDS", cursorY)
        cursorY = cursorY - height
        _, height = W:DualRow(parent, cursorY, {
            type = "toggle",
            text = "Release in Battlegrounds",
            tooltip = "Dying in a battleground releases your spirit straight away, so you make the next graveyard wave. With a soulstone or another way to come back where you fell, the game's own choice stays up.",
            getValue = function() return BR.Get("enabled") end,
            setValue = function(val)
                BR.Cfg().enabled = val and true or false
                BR.Apply()
            end,
        }, CUI._HonorTracker and {
            type = "toggle",
            text = "Honor Tracker",
            tooltip = "Each honorable kill line in chat says how many times you have killed that player today, since repeat kills are worth less. /chonor lists today's kills and honor.",
            getValue = function() return CUI._HonorTracker.Get("enabled") end,
            setValue = function(val)
                CUI._HonorTracker.Cfg().enabled = val and true or false
                CUI._HonorTracker.Apply()
            end,
        } or { type = "label", text = "" })
        cursorY = cursorY - height
        local BH = CUI._BGHistory
        if BH then
            _, height = W:DualRow(parent, cursorY, {
                type = "toggle",
                text = "Battleground History",
                tooltip = "When a battleground ends, chat sums up your game (won or lost, how long, killing blows, honorable kills, deaths, honor) and your record in that battleground. /cbg lists your record in each.",
                getValue = function() return BH.Get("enabled") end,
                setValue = function(val)
                    BH.Cfg().enabled = val and true or false
                    BH.Apply()
                end,
            }, {
                type = "labeledButton",
                text = "Your Record",
                buttonText = "Show",
                width = 90,
                tooltip = "Lists your win and loss record in each battleground in chat. Slash command: /cbg.",
                onClick = function() BH.Show() end,
            })
            cursorY = cursorY - height
        end
        local HM = CUI._BGHealers
        if HM then
            _, height = W:DualRow(parent, cursorY, {
                type = "toggle",
                text = "Healer Marks",
                tooltip = "In battlegrounds, a healer icon above each enemy healer's nameplate. Healers are read from the scoreboard (healing at least twice their damage), so one shows once they have healed.",
                getValue = function() return HM.Get("enabled") end,
                setValue = function(val)
                    HM.Cfg().enabled = val and true or false
                    HM.Apply()
                end,
            }, { type = "label", text = "" })
            cursorY = cursorY - height
        end
    end

    cursorY = _G._CUI_BuildForeverPvPAuras(parent, cursorY)
    return math.abs(cursorY)
end

-- PvP Auras and Battleground Displays (CludesUIForeverEssentials_PvPAuras.lua),
-- after the enemy detection sections. Returns the new cursor.
function _G._CUI_BuildForeverPvPAuras(parent, cursorY)
    local A = CUI._PvPAuras
    if not A then return cursorY end
    local W = CUI.Widgets
    local _, height, heading
    local function Set(key, val, refresh)
        A.Cfg()[key] = val
        A.Apply()
        if refresh then CUI:RefreshPage() end
    end
    local function Off() return not A.Get("enabled") end
    -- The option each Needs(key) row hangs off, for its grayed-out tooltip.
    local NEEDS = { timer = "Show Time Left", buffs = "Short Buffs", cc = "Crowd Control", debuffs = "Debuffs", focus = "Focus Panel" }
    local needOf = {}
    local function Needs(key)
        local fn = function() return Off() or not A.Get(key) end
        needOf[fn] = key
        return fn
    end
    -- What a grayed row needs: PvP Auras, else the option it hangs off.
    local function NeedTip(off)
        if not off then return nil end
        local key = needOf[off]
        if not key then return "PvP Auras" end
        return function() return Off() and "PvP Auras" or NEEDS[key] end
    end
    local function Tog(key, text, tipText, off, refresh)
        return {
            type = "toggle",
            text = text,
            tooltip = tipText,
            disabled = off,
            disabledTooltip = NeedTip(off),
            getValue = function() return A.Get(key) == true end,
            setValue = function(val) Set(key, val and true or false, refresh) end,
        }
    end
    local function Slider(key, text, minV, maxV, step, tipText, off)
        return {
            type = "slider",
            text = text,
            tooltip = tipText,
            min = minV,
            max = maxV,
            step = step,
            isPercent = false,
            disabled = off,
            disabledTooltip = NeedTip(off),
            getValue = function() return A.Get(key) end,
            setValue = function(val) Set(key, math.floor(val + 0.5)) end,
        }
    end
    local function Row(left, right)
        _, height = W:DualRow(parent, cursorY, left, right or { type = "label", text = "" })
        cursorY = cursorY - height
    end
    local function Header(text, unlockKey, label)
        _, height = W:Spacer(parent, cursorY, 20)
        cursorY = cursorY - height
        heading, height = W:SectionHeader(parent, text, cursorY)
        cursorY = cursorY - height
        if unlockKey then
            CUI.BuildSectionUnlockJump(heading, { key = unlockKey, disabled = Off, disabledTooltip = label })
        end
    end
    -- Every spell of a list on or off at once.
    local function SetAll(entries, prefix, val)
        local c = A.Cfg()
        for _, entry in ipairs(entries) do
            c[prefix .. entry.key] = val
        end
        A.Apply()
        CUI:RefreshPage()
    end
    local function SpellGrid(entries, prefix, off)
        for idx = 1, #entries, 2 do
            local function Spell(entry)
                if not entry then return nil end
                return Tog(prefix .. entry.key, entry.label, entry.group, off)
            end
            Row(Spell(entries[idx]), Spell(entries[idx + 1]))
        end
    end

    Header("PVP AURAS", "CUI_PvPAuras", "PvP Auras")
    Row(
        Tog(
            "enabled",
            "PvP Auras",
            "Your target's short buffs, the crowd control on them and the debuffs you pick, as large icons that keep working in combat. Changes apply out of combat.",
            nil,
            true
        ),
        Slider("size", "Icon Size", 24, 64, 1, nil, Off)
    )
    Row(
        Tog("timer", "Show Time Left", nil, Off, true),
        Tog("count", "Show Stacks", nil, Off)
    )
    Row(
        Tog(
            "warn",
            "Warn Before It Ends",
            "The time left turns yellow, then red near the end, so you see crowd control about to break.",
            Needs("timer"),
            true
        ),
        Slider(
            "warnAt",
            "Red Under",
            1,
            10,
            1,
            "The seconds left when the time turns red; it turns yellow at twice that.",
            function() return Off() or not (A.Get("timer") and A.Get("warn")) end
        )
    )
    Row(
        Tog(
            "warnBlink",
            "Blink When Red",
            "The red time left blinks, to catch your eye.",
            function() return Off() or not (A.Get("timer") and A.Get("warn")) end
        ),
        Tog(
            "absorb",
            "Show Absorb",
            "Left of the icons, a shield and in blue how much your target's shields still absorb, while one is up.",
            Off
        )
    )
    Row(
        Tog(
            "buffs",
            "Short Buffs",
            "Your target's buffs that last a short while, like Divine Shield, Evasion or Sprint.",
            Off,
            true
        ),
        Slider(
            "buffLength",
            "Up To (seconds)",
            5,
            120,
            5,
            "The longest a buff can last to show; longer ones like Arcane Intellect stay hidden.",
            Needs("buffs")
        )
    )
    Row(
        Tog("buffMagicOnly", "Only Magic Buffs", "Only buffs a dispel or purge can take off.", Needs("buffs")),
        Slider("buffMax", "Max Buffs", 1, 10, 1, nil, Needs("buffs"))
    )
    Row(
        Tog(
            "cc",
            "Crowd Control",
            "The crowd control on your target; pick which in the Crowd Control section below.",
            Off,
            true
        ),
        Slider("ccMax", "Max Crowd Control", 1, 10, 1, nil, Needs("cc"))
    )
    Row(
        Tog(
            "debuffs",
            "Debuffs",
            "The debuffs on your target you pick in the Debuffs section below, like Mortal Strike.",
            Off,
            true
        ),
        Slider("debuffMax", "Max Debuffs", 1, 10, 1, nil, Needs("debuffs"))
    )
    Row(
        Tog(
            "focus",
            "Focus Panel",
            "A second panel for your focus, to keep Sap or Polymorph's time on one enemy while you fight another. It steps aside while your focus is your target.",
            Off,
            true
        ),
        Tog("focusName", "Focus Name", "Your focus's name, tinted by class, with their class icon above the panel.", Needs("focus"))
    )
    Row(
        Tog("focusBuffs", "Focus Short Buffs", nil, Needs("focus")),
        Tog("focusCC", "Focus Crowd Control", nil, Needs("focus"))
    )
    Row(Tog("focusDebuffs", "Focus Debuffs", nil, Needs("focus")))

    Header("CROWD CONTROL")
    Row(
        Tog(
            "ccOther",
            "Other Crowd Control",
            "Crowd control from creatures and anything not listed below.",
            Off
        ),
        {
            type = "labeledButton",
            text = "Every Spell",
            buttonText = "Show All",
            width = 90,
            tooltip = "Lights every crowd control spell below. Shift-click to dim them all, to light only the few you want.",
            disabled = Off,
            disabledTooltip = "PvP Auras",
            onClick = function() SetAll(A.Spells.crowdControl, A.CC_PREFIX, not IsShiftKeyDown()) end,
        }
    )
    SpellGrid(A.Spells.crowdControl, A.CC_PREFIX, Off)

    Header("DEBUFFS")
    Row({
        type = "input",
        text = "Your Own Spell IDs",
        inputWidth = 160,
        inputStyle = "popup",
        placeholder = "12294, 21551",
        tooltip = "More debuffs to show by spell ID, separated by spaces or commas (Wowhead has the ID).",
        disabled = Off,
        disabledTooltip = "PvP Auras",
        getValue = function() return A.Get("debuffExtra") end,
        setValue = function(text) Set("debuffExtra", text or "") end,
    }, {
        type = "labeledButton",
        text = "Every Debuff",
        buttonText = "Show All",
        width = 90,
        tooltip = "Lights every debuff below. Shift-click to dim them all.",
        disabled = Off,
        disabledTooltip = "PvP Auras",
        onClick = function() SetAll(A.Spells.debuffs, A.DEBUFF_PREFIX, not IsShiftKeyDown()) end,
    })
    SpellGrid(A.Spells.debuffs, A.DEBUFF_PREFIX, Off)

    -- Battleground Countdown: its own switch, apart from PvP Auras.
    _, height = W:Spacer(parent, cursorY, 20)
    cursorY = cursorY - height
    heading, height = W:SectionHeader(parent, "BATTLEGROUND DISPLAYS", cursorY)
    cursorY = cursorY - height
    CUI.BuildSectionUnlockJump(heading, {
        key = "CUI_BGCountdown",
        disabled = function() return not A.CountdownGet("enabled") end,
        disabledTooltip = "Movable Countdown",
    })
    Row({
        type = "toggle",
        text = "Movable Countdown",
        tooltip = "Move the battleground start countdown in Edit Layout. The battleground scores move with Top Bar Event Text (Quality of Life > Window Mover).",
        getValue = function() return A.CountdownGet("enabled") == true end,
        setValue = function(val)
            A.CountdownCfg().enabled = val and true or false
            A.Apply()
            CUI:RefreshPage()
        end,
    })
    return cursorY
end
