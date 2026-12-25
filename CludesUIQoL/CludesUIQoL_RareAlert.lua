if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
if CludesUI and CludesUI.IS_FOREVER then return end -- retail only; no frame, no events, no options section there
-------------------------------------------------------------------------------
--  CludesUIQoL_RareAlert.lua - says when the game puts a rare, a treasure or
--  an event on your minimap (CludesUIDB.rareAlert, off by default).
--
--  A small card names it, with its spot on the map; a click has the game track
--  it (the arrow over the world and the minimap), a right-click closes it. The
--  card goes on its own when the thing is gone or after half a minute. Drag it
--  anywhere. Nothing is said inside dungeons, raids, delves or battlegrounds.
--
--  Everything comes from C_VignetteInfo, the game's own minimap markers, so no
--  list of rares is kept and new ones work on the day they are added.
-------------------------------------------------------------------------------
local CUI = CludesUI
local Pix = CUI.PP

local CARD_W, CARD_H, ICON_SIZE = 240, 46, 30
local SHOW_SECONDS = 30
local REPEAT_AFTER = 600 -- the same name is announced again after this long
local SOUND_GAP = 5

local DEFAULTS = { rares = true, treasures = true, events = false, sound = true, chat = true, scale = 1 }
local HEADINGS = { rares = "Rare", treasures = "Treasure", events = "Event" }

local eventFrame = CreateFrame("Frame")
local card, iconTex, nameText, detailText, hideTimer
local shownGuid
local said = {} -- name -> GetTime() of its last announcement
local lastSound = -SOUND_GAP

local function Get(key)
    local saved = CludesUIDB and CludesUIDB.rareAlert
    local val = saved and saved[key]
    if val == nil then return DEFAULTS[key] end
    return val
end

local function Cfg()
    CludesUIDB.rareAlert = CludesUIDB.rareAlert or {}
    return CludesUIDB.rareAlert
end

local function Enabled() return CludesUIDB and CludesUIDB.rareAlert and CludesUIDB.rareAlert.enabled == true end

-- Which switch a marker belongs to, from the art the game gives it; nil for
-- the markers that are none of the three (flight masters, delve entrances...).
local function KindOf(info)
    local atlas = (info.atlasName or ""):lower()
    local treasureType = Enum.VignetteType and Enum.VignetteType.Treasure
    if atlas:find("loot", 1, true) or (treasureType and info.type == treasureType) then return "treasures" end
    if atlas:find("event", 1, true) then return "events" end
    if atlas:find("kill", 1, true) then return "rares" end
end

local function SpotOf(guid)
    local mapID = C_Map.GetBestMapForUnit("player")
    if not mapID then return nil end
    local spot = C_VignetteInfo.GetVignettePosition(guid, mapID)
    if not spot then return nil end
    local x, y = spot:GetXY()
    if not (x and y) then return nil end
    return ("%.1f, %.1f"):format(x * 100, y * 100)
end

local function HideCard()
    shownGuid = nil
    if hideTimer then
        hideTimer:Cancel()
        hideTimer = nil
    end
    if card then card:Hide() end
end

local function SavePosition()
    local point, _, relPoint, x, y = card:GetPoint()
    if point then Cfg().pos = { p = point, rp = relPoint, x = x, y = y } end
end

local function PlaceCard()
    card:ClearAllPoints()
    local pos = Get("pos")
    if pos and pos.p then
        card:SetPoint(pos.p, UIParent, pos.rp or pos.p, pos.x or 0, pos.y or 0)
    else
        card:SetPoint("TOP", UIParent, "TOP", 0, -180)
    end
    card:SetScale(Get("scale"))
end

local function BuildCard()
    card = CreateFrame("Button", "CludesUIRareAlert", UIParent)
    card:SetSize(CARD_W, CARD_H)
    card:SetFrameStrata("HIGH")
    card:SetClampedToScreen(true)
    card:SetMovable(true)
    card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    card:RegisterForDrag("LeftButton")
    card:SetScript("OnDragStart", card.StartMoving)
    card:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition()
    end)
    card:SetScript("OnClick", function(_, button)
        if button == "LeftButton" and shownGuid and shownGuid ~= "preview" then
            C_SuperTrack.SetSuperTrackedVignette(shownGuid)
        end
        HideCard()
    end)
    card:SetScript(
        "OnEnter",
        function(self)
            CUI.ShowWidgetTooltip(self, CUI.L("Click to track it, right-click to close, drag to move."))
        end
    )
    card:SetScript("OnLeave", function() CUI.HideWidgetTooltip() end)

    local backdrop = card:CreateTexture(nil, "BACKGROUND")
    backdrop:SetAllPoints()
    backdrop:SetColorTexture(0.05, 0.05, 0.05, 0.92)
    if Pix and Pix.CreateBorder then Pix.CreateBorder(card, 0.1, 0.1, 0.1, 1, 1, "OVERLAY", 7) end
    local hover = card:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.08)

    iconTex = card:CreateTexture(nil, "ARTWORK")
    iconTex:SetSize(ICON_SIZE, ICON_SIZE)
    iconTex:SetPoint("LEFT", 8, 0)

    local path = CUI.GetFontPath("extras") or "Fonts\\FRIZQT__.TTF"
    local flags = CUI.GetFontOutlineFlag("extras") or ""
    local function Line(size, y, red, green, blue)
        local line = card:CreateFontString(nil, "OVERLAY")
        CUI.PrimeFontShadow(line, flags == "")
        line:SetFont(path, size, flags)
        line:SetTextColor(red, green, blue, 1)
        line:SetPoint("TOPLEFT", card, "TOPLEFT", ICON_SIZE + 16, y)
        line:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, y)
        line:SetJustifyH("LEFT")
        line:SetWordWrap(false)
        return line
    end
    nameText = Line(13, -9, 1, 1, 1)
    detailText = Line(11, -27, 0.65, 0.65, 0.65)
    card:Hide()
end

local function ShowCard(guid, atlas, name, detail)
    if not card then BuildCard() end
    PlaceCard()
    shownGuid = guid
    iconTex:SetAtlas(atlas)
    nameText:SetText(name)
    detailText:SetText(detail)
    card:Show()
    if hideTimer then hideTimer:Cancel() end
    hideTimer = C_Timer.NewTimer(SHOW_SECONDS, HideCard)
end

local function Announce(guid, info, kind)
    local now = GetTime()
    if said[info.name] and now - said[info.name] < REPEAT_AFTER then return end
    said[info.name] = now
    local spot = SpotOf(guid)
    local heading = CUI.L(HEADINGS[kind])
    ShowCard(guid, info.atlasName, info.name, spot and (heading .. "  -  " .. spot) or heading)
    if Get("chat") then
        local line = heading .. ": " .. info.name
        if spot then line = line .. " (" .. spot .. ")" end
        CUI.Print(CUI.COLOR_CODES.BRAND .. "CludesUI:|r " .. line)
    end
    if Get("sound") and now - lastSound >= SOUND_GAP then
        lastSound = now
        PlaySound(SOUNDKIT.RAID_WARNING, "Master")
    end
end

local function Look(guid)
    local info = guid and C_VignetteInfo.GetVignetteInfo(guid)
    if not info or info.isDead or not info.onMinimap or not info.name or info.name == "" then return end
    local kind = KindOf(info)
    if kind and Get(kind) then Announce(guid, info, kind) end
end

-- The card's own marker: gone from the game's list, or killed, closes it.
local function CheckShown()
    if not shownGuid or shownGuid == "preview" then return end
    local info = C_VignetteInfo.GetVignetteInfo(shownGuid)
    if not info or info.isDead then HideCard() end
end

local function ScanAll()
    for _, guid in ipairs(C_VignetteInfo.GetVignettes()) do
        Look(guid)
    end
end

eventFrame:SetScript("OnEvent", function(_, event, guid, onMinimap)
    if IsInInstance() then
        HideCard()
        return
    end
    if event == "VIGNETTE_MINIMAP_UPDATED" then
        if onMinimap then Look(guid) end
        CheckShown()
    else
        CheckShown()
        ScanAll()
    end
end)

local function Apply()
    eventFrame:UnregisterAllEvents()
    if not Enabled() then
        HideCard()
        return
    end
    eventFrame:RegisterEvent("VIGNETTE_MINIMAP_UPDATED")
    eventFrame:RegisterEvent("VIGNETTES_UPDATED")
    if card then PlaceCard() end
end

local function Preview()
    ShowCard("preview", "VignetteKill", CUI.L("Example Rare"), CUI.L("Rare") .. "  -  48.2, 61.7")
end

CUI._RareAlert = { Get = Get, Cfg = Cfg, Apply = Apply, Preview = Preview }

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    Apply()
end)
