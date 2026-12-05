if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_LootFeed.lua  (WoW Forever only)
--  A stack of short-lived rows for what the player gains: looted items, money,
--  reputation, currencies and skill ups. Each row fades out after a while; a
--  repeat gain of the same thing adds to its row instead of opening another.
--  The Gold per Hour Tracker pins one row that adds up the session's loot.
--  Chat lines are matched against the client's own localized format strings,
--  so this works in every client language.
-------------------------------------------------------------------------------
local _, module = ...
-- The options page pool's table (made by the core, filled in place when the
-- options addon loads): the settings preview reads a dress generation from
-- it at call time.
local POOL = CUI._Pool

local FADE_IN = 0.35
local FADE_OUT = 0.8
local SLIDE = 24 -- px a new row glides in from the left
local CALLOUT_GAP = 6 -- Icon Tray: space between the name row and the tiles
local MONEY_ICON = "Interface\\Icons\\INV_Misc_Coin_02"
local REP_ICON = "Interface\\Icons\\INV_Misc_Note_02"
local SKILL_ICON = "Interface\\Icons\\INV_Misc_Book_08"
local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local RATE_FLOOR = 60 -- seconds: the shortest session the hourly rate divides by
local RATE_TICK = 60 -- seconds between repaints of the hourly rate

-- Settings live in CludesUIDB.lootFeed; unset keys read these.
local DEFAULTS = {
    enabled = false,
    items = true,
    money = true,
    reputation = true,
    currency = true,
    skills = true,
    rolls = false,
    minQuality = 0,
    showIlvl = true,
    showPrice = true,
    tracker = false,
    auctionPrices = false,
    -- BOX: bordered rows, BAR: accent bar on a fading background, TRAY: icon
    -- tiles with a name row, TOAST: framed plates.
    style = "BAR",
    width = 300,
    rowHeight = 36,
    spacing = 2,
    maxRows = 6,
    duration = 5,
    grow = "UP",
    textSize = 13,
    barWidth = 3,
    bgTexture = "none",
    bgR = 0.05,
    bgG = 0.05,
    bgB = 0.05,
    bgA = 0.3,
    borderSize = 1,
    borderR = 0,
    borderG = 0,
    borderB = 0,
    qualityBorder = true,
    -- An unset borderTexture keeps the original pixel borders.
    borderBehind = false,
    separator = false,
}
local F = module.Feature(
    "lootFeed",
    DEFAULTS,
    { point = "BOTTOMRIGHT", relPoint = "BOTTOMRIGHT", x = -320, y = 260 }
)
local Get, Cfg, Enabled = F.Get, F.Cfg, F.Enabled

local anchor, events
local isActive = {} -- shown rows, newest first
local pool = {}
-- A row set: the frame its rows are laid out in, its rows (newest first) and
-- the Icon Tray name row. The live feed and the options preview are one each.
local feed = { rows = isActive }

-- v when it is a readable value of type kind (never a secret one).
local function Plain(val, kind)
    if not issecretvalue(val) and type(val) == kind then return val end
end

-------------------------------------------------------------------------------
--  Chat line matching
-------------------------------------------------------------------------------
-- A Blizzard format string as a Lua pattern with one capture per %s / %d.
-- swap marks a format that puts its second argument first (%2$d before %1$s);
-- the formats read here have at most two.
local function Compile(fmt, anchored)
    local parts, index, first = {}, 1, nil
    while true do
        local s, e, place, kind = fmt:find("%%(%d?)%$?([sd])", index)
        parts[#parts + 1] = (fmt:sub(index, s and s - 1):gsub("[%^%$%(%)%.%[%]%*%+%-%?%%]", "%%%0"))
        if not s then break end
        first = first or tonumber(place)
        parts[#parts + 1] = kind == "d" and "(%d+)" or "(.-)"
        index = e + 1
    end
    local p = table.concat(parts)
    return { pat = anchored and "^" .. p .. "$" or p, swap = first == 2 }
end

-- The captures of text against the global format string key, in argument
-- order: the whole line, or anywhere in it when loose. Compiled once per key;
-- a key the client lacks never matches.
local compiled = {}
local function Match(key, text, loose)
    local c = compiled[key]
    if c == nil then
        local fmt = _G[key]
        c = type(fmt) == "string" and fmt ~= "" and Compile(fmt, not loose) or false
        compiled[key] = c
    end
    if not c then return end
    local a, b = text:match(c.pat)
    if c.swap then return b, a end
    return a, b
end

-------------------------------------------------------------------------------
--  Rows
-------------------------------------------------------------------------------
local function StyleFont(fontStr, size) CUI.ApplyModuleFont(fontStr, nil, size, "essentials") end

-- Toast plates draw a frame 1 px outside the row, so they need more space.
local function Gap() return Get("spacing") + (Get("style") == "TOAST" and 2 or 0) end

-- Space the pinned tracker row takes at the anchor end of the feed.
local function Pin()
    if not Get("tracker") then return 0 end
    return Get("rowHeight") + (Get("style") == "TRAY" and CALLOUT_GAP or Gap())
end

-- Icon Tray: tiles per line and lines needed for n tiles.
local function TrayGrid(num)
    local gap = Get("spacing")
    local step = Get("rowHeight") + gap
    local cols = math.max(1, math.floor((Get("width") + gap) / step))
    return cols, math.ceil(num / cols)
end

-- Height of a set with n rows (Max Rows when nil) plus the tracker row.
local function AnchorHeight(num)
    local hgt = Get("rowHeight")
    local pin = Pin()
    num = num or Get("maxRows")
    if Get("style") == "TRAY" then
        local _, lines = TrayGrid(num)
        local gap = Get("spacing")
        return pin + hgt + CALLOUT_GAP + lines * (hgt + gap) - gap
    end
    local gap = Gap()
    return pin + num * (hgt + gap) - gap
end

local function Accent()
    local color = CUI.CLUDES_GREEN
    if color then return color.r, color.g, color.b end
    return 0.30, 0.79, 0.94
end

-- Gradient end colors, refilled for each paint (SetGradient copies them).
local gradFrom, gradTo = CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, 0)

local backgroundTextures
local function SetBackgroundTexture(texture)
    local key = Get("bgTexture")
    if key == "none" then
        texture:SetColorTexture(1, 1, 1, 1)
        return
    end
    if not backgroundTextures then backgroundTextures = CUI.BuildBarTextureTables() end
    texture:SetTexture(CUI.ResolveTexturePath(backgroundTextures, key, "Interface\\Buttons\\WHITE8x8"))
    texture:SetVertexColor(1, 1, 1, 1)
end

-- Solid, or a two-color fade to transparent (BAR).
local function PaintBackground(texture, fade)
    local red, green, blue, a = Get("bgR"), Get("bgG"), Get("bgB"), Get("bgA")
    SetBackgroundTexture(texture)
    gradFrom:SetRGBA(red, green, blue, a)
    gradTo:SetRGBA(red, green, blue, fade and 0 or a)
    texture:SetGradient("HORIZONTAL", gradFrom, gradTo)
end

-- Item rows take their quality color when quality coloring is on;
-- everything else the accent (BAR, the Icon Tray name row) or the border color.
local function RowColor(info, accent)
    if info.border and Get("qualityBorder") then
        return info.border.r, info.border.g, info.border.b
    end
    if accent then return Accent() end
    return Get("borderR"), Get("borderG"), Get("borderB")
end

local TOAST_GOLD = { 0.69, 0.54, 0.23 }
local TOAST_EDGE = { 0.35, 0.27, 0.14 } -- icon frame of rows without a quality
local TOAST_TOP = { 0.19, 0.14, 0.09 }
local TOAST_BOTTOM = { 0.055, 0.04, 0.024 }

-- TOAST: a black 1 px frame around the gold one, with a gold stud at each
-- end. Made the first time a row is drawn as a toast.
local function ToastChrome(row)
    if row.outer then return row.outer end
    local o = CreateFrame("Frame", nil, row)
    o:SetPoint("TOPLEFT", -1, 1)
    o:SetPoint("BOTTOMRIGHT", 1, -1)
    CUI.PP.CreateBorder(o, 0, 0, 0, 1, 1, "OVERLAY", 1)
    for _, side in ipairs({ "LEFT", "RIGHT" }) do
        local edge = o:CreateTexture(nil, "OVERLAY", nil, 3)
        edge:SetColorTexture(0, 0, 0, 1)
        edge:SetSize(8, 8)
        edge:SetRotation(math.rad(45))
        edge:SetPoint("CENTER", o, side)
        local stud = o:CreateTexture(nil, "OVERLAY", nil, 4)
        stud:SetColorTexture(0.85, 0.70, 0.34, 1)
        stud:SetSize(6, 6)
        stud:SetRotation(math.rad(45))
        stud:SetPoint("CENTER", edge)
    end
    row.outer = o
    return o
end

-- The tracker row is never a tile: the Icon Tray draws it as an accent bar.
local function RowStyle(row)
    local style = Get("style")
    return row.pinned and style == "TRAY" and "BAR" or style
end

local function LayoutSeparator(sep)
    CUI.PlaceBorderDividerV(
        sep.tex,
        sep,
        sep.right,
        true,
        sep.key,
        sep.size,
        sep.px,
        sep:GetEffectiveScale()
    )
end

local function StyleSeparator(row, style, size, texture, px)
    local sep = row.separator
    local callout = style == "CALLOUT"
    if
        (style ~= "BOX" and not callout)
        or not Get("separator")
        or size <= 0
        or (callout and Get("barWidth") <= 0)
        or not CUI.GetBorderCompanion(texture, "sepV")
    then
        if sep then
            sep:Hide()
            CUI.RegisterPxReapply(sep, nil)
        end
        return
    end
    if not sep then
        sep = CreateFrame("Frame", nil, row)
        sep.tex = sep:CreateTexture(nil, "OVERLAY")
        row.separator = sep
    end
    sep:ClearAllPoints()
    sep:SetAllPoints(callout and row.bar or row.icon)
    sep:SetFrameLevel(row:GetFrameLevel() + 3)
    sep.key, sep.size, sep.px, sep.right = texture, size, px, callout
    sep.tex:SetVertexColor(RowColor(row.data, false))
    LayoutSeparator(sep)
    sep:Show()
    CUI.RegisterPxReapply(sep, px and LayoutSeparator or nil)
end

local function StyleBorder(row, style)
    local Pix = CUI.PP
    local size, texture, owner = Get("borderSize"), Get("borderTexture"), row.lootBorder
    local px = texture and CUI.BorderPx(Get("borderSizePx"), size, texture)
    -- The white Pixels artwork takes the item's quality color without a baked-in tint.
    if texture == "pixels-textured" and row.data.border and Get("qualityBorder") then
        texture = "pixels"
    end
    if Get("separator") or row.separator then StyleSeparator(row, style, size, texture, px) end
    if size <= 0 or ((style == "BAR" or style == "CALLOUT") and not texture) then
        Pix.HideBorder(row)
        if owner then
            CUI.HideBorderStyle(owner)
            owner:Hide()
        end
        return
    end
    local red, green, blue
    if style == "TOAST" then
        red, green, blue = TOAST_GOLD[1], TOAST_GOLD[2], TOAST_GOLD[3]
    else
        red, green, blue = RowColor(row.data, false)
    end
    if not texture or style == "TOAST" then
        if owner then
            CUI.HideBorderStyle(owner)
            owner:Hide()
        end
        Pix.UpdateBorder(row, size, red, green, blue, 1)
        Pix.ShowBorder(row)
        return
    end
    Pix.HideBorder(row)
    if not owner then
        owner = CreateFrame("Frame", nil, row)
        row.lootBorder = owner
    end
    owner:ClearAllPoints()
    owner:SetAllPoints(style == "BAR" and row.icon or row)
    owner:SetFrameLevel(
        Get("borderBehind") and math.max(0, row:GetFrameLevel() - 1) or row:GetFrameLevel() + 1
    )
    CUI.ApplyBorderStyle(
        owner,
        size,
        red,
        green,
        blue,
        1,
        texture,
        Get("borderTextureOffset"),
        Get("borderTextureOffsetY"),
        Get("borderTextureShiftX"),
        Get("borderTextureShiftY"),
        nil,
        nil,
        nil,
        px
    )
end

local function StyleRow(row)
    local hgt, size, style = Get("rowHeight"), Get("textSize"), RowStyle(row)
    local tray, bar, toast = style == "TRAY", style == "BAR", style == "TOAST"
    row:SetSize(tray and hgt or Get("width"), hgt)
    row.icon:ClearAllPoints()
    if bar then
        local bw = Get("barWidth")
        row.bar:SetWidth(math.max(bw, 1))
        row.bar:SetShown(bw > 0)
        row.icon:SetSize(hgt - 8, hgt - 8)
        row.icon:SetPoint("LEFT", bw > 0 and bw + 5 or 4, 0)
    elseif toast then
        row.bar:Hide()
        row.icon:SetSize(hgt - 10, hgt - 10)
        row.icon:SetPoint("LEFT", 6, 0)
    else
        row.bar:Hide()
        row.icon:SetSize(hgt, hgt)
        row.icon:SetPoint("LEFT")
    end
    -- Legacy BAR icon: 1 px black; TOAST: 2 px quality color (set by Fill).
    local edge = toast and 2 or 1
    row.iconBg:ClearAllPoints()
    row.iconBg:SetPoint("TOPLEFT", row.icon, "TOPLEFT", -edge, edge)
    row.iconBg:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", edge, -edge)
    if bar then row.iconBg:SetColorTexture(0, 0, 0, 1) end
    row.iconBg:SetShown((bar and not Get("borderTexture")) or toast)
    if toast then
        ToastChrome(row):SetShown(Get("borderSize") > 0)
        local a = Get("bgA")
        SetBackgroundTexture(row.bg)
        gradFrom:SetRGBA(TOAST_BOTTOM[1], TOAST_BOTTOM[2], TOAST_BOTTOM[3], a)
        gradTo:SetRGBA(TOAST_TOP[1], TOAST_TOP[2], TOAST_TOP[3], a)
        row.bg:SetGradient("VERTICAL", gradFrom, gradTo)
    else
        if row.outer then row.outer:Hide() end
        if not tray then PaintBackground(row.bg, bar) end
    end
    row.bg:SetShown(not tray)
    row.name:SetShown(not tray)
    row.value:SetShown(not tray)
    row.badge:SetShown(tray)
    -- Second line: game gold on toasts, a quiet gray on bars.
    if toast then
        row.sub:SetTextColor(1, 0.82, 0)
    elseif bar then
        row.sub:SetTextColor(0.7, 0.7, 0.7)
    else
        row.sub:SetTextColor(1, 1, 1)
    end
    StyleFont(row.name, size)
    StyleFont(row.value, size)
    StyleFont(row.sub, size - 2)
    StyleFont(row.badge, size - 1)
    row.fade.alpha:SetStartDelay(Get("duration"))
end

local function Text(row)
    local fontStr = row:CreateFontString(nil, "OVERLAY")
    fontStr:SetJustifyH("LEFT")
    fontStr:SetWordWrap(false)
    return fontStr
end

-- Icon Tray: the newest gain's name row above the tiles (on top with grow
-- Down). It is a child of that gain's tile, so it fades with it.
local function ShowCallout(set)
    local c = set.callout
    if not c then
        c = CreateFrame("Frame", nil, set.frame)
        c.bg = c:CreateTexture(nil, "BACKGROUND")
        c.bg:SetAllPoints()
        c.bar = c:CreateTexture(nil, "ARTWORK")
        c.bar:SetPoint("TOPRIGHT")
        c.bar:SetPoint("BOTTOMRIGHT")
        c.name, c.sub, c.value = Text(c), Text(c), Text(c)
        c.value:SetJustifyH("RIGHT")
        set.callout = c
    end
    local row = set.rows[1]
    local info = row.data
    local hgt, bw, size = Get("rowHeight"), Get("barWidth"), Get("textSize")
    local pin = Pin()
    c:SetParent(row)
    c:SetSize(Get("width"), hgt)
    c:ClearAllPoints()
    if Get("grow") == "UP" then
        local _, lines = TrayGrid(#set.rows)
        local gap = Get("spacing")
        c:SetPoint("BOTTOMRIGHT", set.frame, "BOTTOMRIGHT", 0, pin + lines * (hgt + gap) - gap + CALLOUT_GAP)
    else
        c:SetPoint("TOPRIGHT", set.frame, "TOPRIGHT", 0, -pin)
    end
    PaintBackground(c.bg, false)
    c.bar:SetWidth(math.max(bw, 1))
    c.bar:SetShown(bw > 0)
    c.bar:SetColorTexture(RowColor(info, true))
    if Get("borderTexture") or c.lootBorder then
        c.data = info
        StyleBorder(c, "CALLOUT")
    end
    StyleFont(c.name, size)
    StyleFont(c.value, size)
    StyleFont(c.sub, size - 2)
    c.name:SetText(info.text)
    c.value:SetText(info.value or "")
    c.sub:SetText(info.sub or "")
    c.sub:SetShown(info.sub ~= nil)
    c.name:ClearAllPoints()
    c.sub:ClearAllPoints()
    c.value:ClearAllPoints()
    local right = -(bw + 8)
    if info.sub then
        -- Name across the top, progress and value below it.
        c.name:SetPoint("BOTTOMLEFT", c, "LEFT", 8, 1)
        c.name:SetPoint("RIGHT", c, "RIGHT", right, 0)
        c.value:SetPoint("TOPRIGHT", c, "RIGHT", right, -1)
        c.sub:SetPoint("TOPLEFT", c, "LEFT", 8, -1)
        c.sub:SetPoint("RIGHT", c.value, "LEFT", -8, 0)
    else
        c.value:SetPoint("RIGHT", c, "RIGHT", right, 0)
        c.name:SetPoint("LEFT", c, "LEFT", 8, 0)
        c.name:SetPoint("RIGHT", c.value, "LEFT", -8, 0)
    end
    c:Show()
end

local function Layout(set)
    set = set or feed
    local widget = set.frame
    local up = Get("grow") == "UP"
    local tray = Get("style") == "TRAY"
    local step = Get("rowHeight") + (tray and Get("spacing") or Gap())
    local cols = TrayGrid(1)
    local below = Get("rowHeight") + CALLOUT_GAP -- grow Down: tiles start under the name row
    local pin = Pin() -- the rows start past the tracker row
    for index, row in ipairs(set.rows) do
        row:ClearAllPoints()
        if tray then
            local col, line = (index - 1) % cols, math.floor((index - 1) / cols)
            if up then
                row:SetPoint("BOTTOMRIGHT", widget, "BOTTOMRIGHT", -col * step, pin + line * step)
            else
                row:SetPoint("TOPRIGHT", widget, "TOPRIGHT", -col * step, -(pin + below + line * step))
            end
        elseif up then
            row:SetPoint("BOTTOMLEFT", widget, "BOTTOMLEFT", 0, pin + (index - 1) * step)
        else
            row:SetPoint("TOPLEFT", widget, "TOPLEFT", 0, -(pin + (index - 1) * step))
        end
    end
    if tray and set.rows[1] then
        ShowCallout(set)
    elseif set.callout then
        set.callout:Hide()
    end
end

local function Unlist(row)
    for index = #isActive, 1, -1 do
        if isActive[index] == row then table.remove(isActive, index) end
    end
end

local function Release(row)
    Unlist(row)
    row.show:Stop()
    row.fade:Stop()
    row:Hide()
    row.key, row.data = nil, nil
    pool[#pool + 1] = row
    Layout()
end

-- Starts the wait-then-fade-out, unless the row is still fading in (its
-- end starts it) or hovered (leaving starts it).
-- Preview rows never fade.
local function ArmFade(row)
    if row.preview or row.show:IsPlaying() then return end
    row.fade:Stop()
    row:SetAlpha(1)
    if not row:IsMouseOver() then row.fade:Play() end
end

-- Hover shows the item tooltip and holds the fade. Icon Tray tiles show no
-- text, so for them the tooltip carries it.
local function RowEnter(row)
    if not row.show:IsPlaying() then
        row.fade:Stop()
        row:SetAlpha(1)
    end
    local info = row.data
    if not info then return end
    if info.link then
        GameTooltip:SetOwner(row, "ANCHOR_LEFT")
        GameTooltip:SetHyperlink(info.link)
        GameTooltip:Show()
    elseif Get("style") == "TRAY" then
        local text = info.text
        if info.sub then
            text = text .. "\n" .. CUI.COLOR_CODES.DIM .. info.sub .. "|r"
        end
        if info.value then text = text .. "\n" .. info.value end
        row.tip = true
        CUI.ShowWidgetTooltip(row, text, { anchor = "left" })
    end
end

local function RowLeave(row)
    if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
    if row.tip then
        row.tip = nil
        CUI.HideWidgetTooltip()
    end
    ArmFade(row)
end

local function ShowDone(g) ArmFade(g:GetParent()) end
local function FadeDone(g) Release(g:GetParent()) end

-- One animation of group g: step order, seconds, easing.
local function Anim(g, kind, sequence, secs, smoothing)
    local a = g:CreateAnimation(kind)
    a:SetOrder(sequence)
    a:SetDuration(secs)
    if smoothing then a:SetSmoothing(smoothing) end
    return a
end

local function NewRow(parent)
    local row = CreateFrame("Frame", nil, parent or anchor)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.bar = row:CreateTexture(nil, "ARTWORK")
    row.bar:SetPoint("TOPLEFT")
    row.bar:SetPoint("BOTTOMLEFT")
    row.icon = row:CreateTexture(nil, "ARTWORK", nil, 1)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- trim the icon frame
    row.iconBg = row:CreateTexture(nil, "ARTWORK")
    row.badge = row:CreateFontString(nil, "OVERLAY")
    row.badge:SetPoint("BOTTOMRIGHT", -2, 2)
    row.name, row.sub, row.value = Text(row), Text(row), Text(row)
    row.value:SetJustifyH("RIGHT")
    row.value:SetPoint("RIGHT", -6, 0)
    row.sub:SetPoint("TOPLEFT", row.icon, "RIGHT", 6, -1)
    row.sub:SetPoint("RIGHT", row.value, "LEFT", -8, 0)
    CUI.PP.CreateBorder(row, 0, 0, 0, 1, 1, "OVERLAY", 2)
    -- Hover only: clicks pass through.
    row:EnableMouseMotion(true)
    row:SetScript("OnEnter", RowEnter)
    row:SetScript("OnLeave", RowLeave)
    -- Fade in while gliding in: a zero-length jump left, then the way back.
    row.show = row:CreateAnimationGroup()
    Anim(row.show, "Translation", 1, 0):SetOffset(-SLIDE, 0)
    Anim(row.show, "Translation", 2, FADE_IN, "OUT"):SetOffset(SLIDE, 0)
    local appear = Anim(row.show, "Alpha", 2, FADE_IN, "OUT")
    appear:SetFromAlpha(0)
    appear:SetToAlpha(1)
    row.show:SetScript("OnFinished", ShowDone)
    -- Wait (the start delay, set by StyleRow), fade out, free the row.
    row.fade = row:CreateAnimationGroup()
    row.fade.alpha = Anim(row.fade, "Alpha", 1, FADE_OUT, "IN_OUT")
    row.fade.alpha:SetFromAlpha(1)
    row.fade.alpha:SetToAlpha(0)
    row.fade:SetScript("OnFinished", FadeDone)
    return row
end

-- Fills a row from its data: icon, text (first line), sub (second line,
-- optional), value (right side, optional), badge (Icon Tray tile text),
-- border (quality color, optional). Box rows keep their one-line form
-- (flat) and show no quest line.
local function Fill(row)
    local info, style = row.data, RowStyle(row)
    local text, sub, value = info.text, info.sub or info.questSub, info.value
    if style == "BOX" then
        sub = not info.flat and info.sub or nil
        if info.flat then
            text, value = info.flat, nil
        end
    elseif style == "TRAY" then
        sub = nil
    end
    row.icon:SetTexture(info.icon)
    row.name:SetText(text)
    row.sub:SetText(sub or "")
    row.sub:SetShown(sub ~= nil)
    row.value:SetText(value or "")
    row.badge:SetText(info.badge or "")
    row.name:ClearAllPoints()
    row.name:SetPoint("RIGHT", row.value, "LEFT", -8, 0)
    if sub then
        row.name:SetPoint("BOTTOMLEFT", row.icon, "RIGHT", 6, 1)
    else
        row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    end
    if style == "BAR" then row.bar:SetColorTexture(RowColor(info, true)) end
    if style == "TOAST" then
        if info.border and Get("qualityBorder") then
            row.iconBg:SetColorTexture(info.border.r, info.border.g, info.border.b, 1)
        else
            row.iconBg:SetColorTexture(TOAST_EDGE[1], TOAST_EDGE[2], TOAST_EDGE[3], 1)
        end
    end
    StyleBorder(row, style)
end

local function FindRow(key)
    for _, row in ipairs(isActive) do
        if row.key == key then return row end
    end
end

-- While the options preview collects its samples, the Show functions add
-- their rows to this list (newest first) instead of the feed.
local collect

-- amount plus what the row showing key already adds up to.
local function Total(key, amount)
    if collect then return amount end
    local row = FindRow(key)
    return amount + (row and row.data.amount or 0)
end

-- Shows data under key: the row already showing key is refilled, moved to the
-- front and its fade restarted; otherwise a row is taken (the oldest one when
-- all maxRows are in use) and fades in.
local function Push(key, data)
    local row = FindRow(key)
    local fresh = not row
    if row then
        Unlist(row)
    else
        while #isActive >= Get("maxRows") do
            Release(isActive[#isActive])
        end
        row = table.remove(pool) or NewRow()
        StyleRow(row)
    end
    table.insert(isActive, 1, row)
    row.key, row.data = key, data
    Fill(row)
    Layout()
    if fresh then
        row.fade:Stop()
        row:SetAlpha(0)
        row:Show()
        row.show:Play()
    else
        ArmFade(row)
    end
end

local function Emit(key, data)
    if collect then
        collect[#collect + 1] = data
    else
        Push(key, data)
    end
end

-------------------------------------------------------------------------------
--  Sources
-------------------------------------------------------------------------------
local function Money(copper) return C_CurrencyInfo.GetCoinTextureString(copper, Get("textSize")) end

-- The largest coin only, for an Icon Tray badge.
local function ShortMoney(copper)
    local coin = copper >= 10000 and 10000 or copper >= 100 and 100 or 1
    return Money(copper - copper % coin)
end

-------------------------------------------------------------------------------
--  Gold per Hour Tracker: looted coin plus the value of looted items, since
--  the first loot of the session (a reload starts a new one). One pinned row
--  shows the hourly rate, the total and the session's length; Ctrl + Click on
--  its Reset Session button clears it.
-------------------------------------------------------------------------------
local session = { coin = 0, items = 0 } -- copper; start: GetTime() of the first loot
local summary, clock

-- 23m, 1h 5m: started minutes, so a session that has begun never reads 0m
local function Duration(seconds)
    local minutes = math.ceil(seconds / 60)
    if minutes < 60 then return string.format(CUI.L("%dm"), minutes) end
    return string.format(CUI.L("%dh %dm"), math.floor(minutes / 60), minutes % 60)
end

-- The hourly rate leads; the session's total and length follow, dimmed.
-- elapsed: seconds since the first loot (0 before it).
local function PaintSummary(row, sum, elapsed)
    local info = row.data
    info.text = CUI.Lf("%s / hr", Money(math.floor(sum / math.max(elapsed, RATE_FLOOR) * 3600)))
    info.sub = CUI.Lf("%s in %s", Money(sum), Duration(elapsed))
    Fill(row)
end

local function FillSummary()
    PaintSummary(summary, session.coin + session.items, session.start and GetTime() - session.start or 0)
end

-- The rate falls while nothing is looted, so the row is repainted once a
-- minute while it is on screen with a running session.
local function SyncSessionClock()
    local run = session.start and summary and summary:IsVisible()
    if run and not clock then
        clock = C_Timer.NewTicker(RATE_TICK, FillSummary)
    elseif not run and clock then
        clock:Cancel()
        clock = nil
    end
end

local function Earn(kind, copper)
    session.start = session.start or GetTime()
    session[kind] = session[kind] + copper
    if summary then FillSummary() end
    SyncSessionClock()
end

local AuctionPrice = module.AuctionPrice

-- What one of the item counts for: nothing for a quest-bound item, the vendor
-- price for one that binds when picked up (it cannot be auctioned) and for
-- every item with Use Auctionator Prices off.
local function ItemValue(itemLink, sellPrice, bindType)
    if bindType == Enum.ItemBind.Quest then return 0 end
    if bindType == Enum.ItemBind.OnAcquire then return sellPrice or 0 end
    return Get("auctionPrices") and AuctionPrice(itemLink) or sellPrice or 0
end

local RESET_DIM = 0.7

local function ResetEnter(b)
    b.tip = true
    CUI.ShowWidgetTooltip(b, CUI.L("Ctrl + Click to reset the session."), { anchor = "left" })
end

local function ResetLeave(b)
    if not b.tip then return end
    b.tip = nil
    CUI.HideWidgetTooltip()
end

-- The button takes the mouse only while Ctrl is held (and lights up), so the
-- row never blocks a click or a camera drag. Only a change of Ctrl (not Shift
-- or Alt) repaints it.
local function ResetArm(button)
    local on = IsControlKeyDown()
    if on == button.armed then return end
    button.armed = on
    local c = on and 1 or RESET_DIM
    button:EnableMouse(on)
    button.text:SetTextColor(c, c, c)
    if not on then ResetLeave(button) end
end

-- The button shows and hides with the row: Ctrl is watched, and the minute
-- clock runs, only while the row is on screen.
local function ResetShow(button)
    button:RegisterEvent("MODIFIER_STATE_CHANGED")
    ResetArm(button)
    if summary and session.start then FillSummary() end
    SyncSessionClock()
end

local function ResetHide(button)
    button:UnregisterEvent("MODIFIER_STATE_CHANGED")
    ResetLeave(button)
    SyncSessionClock()
end

local function ResetClick()
    if not IsControlKeyDown() then return end
    session.coin, session.items, session.start = 0, 0, nil
    FillSummary()
    SyncSessionClock()
end

-- The Reset Session button ends the second line. The row takes no mouse. With
-- a parent it is the options preview's sample, whose button never does either.
local function NewSummary(parent)
    local row = NewRow(parent)
    row.pinned = true
    row.data = { icon = MONEY_ICON }
    local reset = CreateFrame("Button", nil, row)
    reset:SetPoint("TOPRIGHT", row, "RIGHT", -6, -1)
    reset.text = Text(reset)
    reset.text:SetPoint("RIGHT")
    reset.text:SetTextColor(RESET_DIM, RESET_DIM, RESET_DIM)
    row:SetScript("OnEnter", nil)
    row:SetScript("OnLeave", nil)
    row:EnableMouse(false)
    reset:EnableMouse(false)
    if not parent then
        reset:SetScript("OnEnter", ResetEnter)
        reset:SetScript("OnLeave", ResetLeave)
        reset:SetScript("OnClick", ResetClick)
        reset:SetScript("OnEvent", ResetArm)
        reset:SetScript("OnShow", ResetShow)
        reset:SetScript("OnHide", ResetHide)
        ResetShow(reset)
    end
    row.reset = reset
    row.sub:ClearAllPoints()
    row.sub:SetPoint("TOPLEFT", row.icon, "RIGHT", 6, -1)
    row.sub:SetPoint("RIGHT", reset, "LEFT", -8, 0)
    return row
end

-- Styles a tracker row and pins it to the anchor end of its set.
local function PlaceSummary(row)
    StyleRow(row)
    -- One text size: the second line is set apart by its tone alone.
    local reset, size = row.reset, Get("textSize")
    StyleFont(row.sub, size)
    row.sub:SetTextColor(RESET_DIM, RESET_DIM, RESET_DIM)
    StyleFont(reset.text, size)
    reset.text:SetText(CUI.L("Reset Session"))
    reset:SetSize(reset.text:GetStringWidth(), reset.text:GetStringHeight())
    row:ClearAllPoints()
    row:SetPoint(Get("grow") == "UP" and "BOTTOMLEFT" or "TOPLEFT")
    row:Show()
end

-- Built the first time the tracker is on.
local function UpdateSummary()
    if not Get("tracker") then
        if summary then summary:Hide() end
        SyncSessionClock()
        return
    end
    summary = summary or NewSummary()
    PlaceSummary(summary)
    FillSummary()
    SyncSessionClock()
end

-- Group loot by item name: links from the loot history, and the roll behind each of your wins.
local rollLinks, wins = {}, {}

-- looted: a real loot line (not a preview sample). earned: one the tracker
-- counts (looted or won, not bought or a quest reward), even when item rows
-- are off or the item is below Minimum Quality.
local function ShowItem(itemLink, count, retried, looted, earned)
    local name, _, quality, itemLevel, _, _, _, _, _, iconTex, sellPrice, classID, _, bindType =
        C_Item.GetItemInfo(itemLink)
    if not name then
        -- Not cached yet: try again once the client has it. Only once: the
        -- client also calls back when the item fails to load.
        if not retried then
            Item:CreateFromItemLink(itemLink)
                :ContinueOnItemLoad(function() ShowItem(itemLink, count, true, looted, earned) end)
        end
        return
    end
    local won = looted and wins[name]
    if won then wins[name] = nil end
    local each -- what one counts for, priced only when the tracker or the row needs it
    if looted then
        if earned and Get("tracker") then
            each = ItemValue(itemLink, sellPrice, bindType)
            Earn("items", each * count)
        end
        if not Get("items") then return end
    end
    if (quality or 0) < Get("minQuality") then return end
    local key = "item:" .. itemLink
    count = Total(key, count)
    local color = ITEM_QUALITY_COLORS[quality or 1] or ITEM_QUALITY_COLORS[1]
    local text = color.hex .. name .. "|r"
    if count > 1 then text = count .. "x " .. text end
    local sub, questSub
    if Get("showIlvl") and (classID == Enum.ItemClass.Weapon or classID == Enum.ItemClass.Armor) then
        local ilvl = C_Item.GetDetailedItemLevelInfo(itemLink) or itemLevel
        if ilvl and ilvl > 0 then sub = CUI.Lf("Item Level %d", ilvl) end
    elseif classID == Enum.ItemClass.Questitem and ITEM_BIND_QUEST then
        questSub = "|cffffd100" .. ITEM_BIND_QUEST .. "|r"
    end
    if won then
        won = CUI.Lf("Won: %s", won)
        sub = sub and (won .. "  " .. sub) or won
    end
    -- The row shows the tracker's price; the plain vendor one with Use Auctionator Prices off.
    local value
    if Get("showPrice") then
        local price = Get("auctionPrices") and (each or ItemValue(itemLink, sellPrice, bindType))
            or sellPrice
            or 0
        if price > 0 then value = Money(price * count) end
    end
    Emit(key, {
        icon = iconTex,
        text = text,
        sub = sub,
        questSub = questSub,
        value = value,
        border = color,
        link = itemLink,
        amount = count,
        badge = count > 1 and count or nil,
    })
end

local function ShowMoney(copper)
    copper = Total("money", copper)
    Emit("money", {
        icon = MONEY_ICON,
        text = CUI.L("Money"),
        value = Money(copper),
        amount = copper,
        badge = ShortMoney(copper),
    })
end

-- A faction's or skill line's data by name. ids keeps the id a scan of the
-- (expanded) list found, so later lookups go straight to it.
local factionIDs, skillIDs = {}, {}
local function Lookup(ids, name, byID, count, byIndex, idKey)
    local id = ids[name]
    if id then return byID(id) end
    for index = 1, count() do
        local info = byIndex(index)
        if info and info.name == name then
            ids[name] = info[idKey]
            return info
        end
    end
end

-- With the progress within the current standing.
local function ShowReputation(faction, delta)
    local key = "rep:" .. faction
    delta = Total(key, delta)
    local change = (delta >= 0 and "|cff00ff00+" or "|cffff4040") .. delta .. "|r"
    local flat = change .. " " .. faction
    local info = Lookup(
        factionIDs,
        faction,
        C_Reputation.GetFactionDataByID,
        C_Reputation.GetNumFactions,
        C_Reputation.GetFactionDataByIndex,
        "factionID"
    )
    local progress
    if info then
        progress = string.format(
            "%s / %s",
            BreakUpLargeNumbers(info.currentStanding - info.currentReactionThreshold),
            BreakUpLargeNumbers(info.nextReactionThreshold - info.currentReactionThreshold)
        )
        flat = flat .. " (" .. progress .. ")"
    end
    Emit(key, {
        icon = REP_ICON,
        text = faction,
        sub = progress,
        value = change,
        flat = flat,
        badge = change,
        amount = delta,
    })
end

-- With the total held, red at the cap.
local function ShowCurrency(currencyID, change)
    local details = C_CurrencyInfo.GetCurrencyInfo(currencyID)
    if not (details and details.name) then return end
    local key = "currency:" .. currencyID
    change = Total(key, change)
    local sum = BreakUpLargeNumbers(details.quantity)
    if details.maxQuantity > 0 then
        sum = sum .. " / " .. BreakUpLargeNumbers(details.maxQuantity)
        if details.quantity >= details.maxQuantity then sum = "|cffff4040" .. sum .. "|r" end
    end
    local text = change .. "x " .. details.name
    Emit(key, {
        icon = details.iconFileID,
        text = text,
        sub = sum,
        flat = text .. " (" .. sum .. ")",
        badge = change,
        amount = change,
    })
end

local function ShowSkill(skill, rank)
    local info = Lookup(
        skillIDs,
        skill,
        C_SkillInfo.GetSkillLineInfoByID,
        C_SkillInfo.GetNumSkillLines,
        C_SkillInfo.GetSkillLineInfo,
        "skillID"
    )
    local max = info and info.maxRank > 0 and (" / " .. info.maxRank) or ""
    Emit("skill:" .. skill, {
        icon = SKILL_ICON,
        text = skill,
        value = rank .. max,
        badge = rank,
        flat = skill .. " " .. CUI.COLOR_CODES.WHITE .. rank .. max .. "|r",
    })
end

-- Own loot only: the *_SELF lines, the multiple-item formats (link and count)
-- first, since the single-item ones match their lines too. The flag: the
-- tracker counts it (a pushed item, bought or a quest reward, and a crafted one
-- show but are no gain).
local ITEM_KEYS = {
    { "LOOT_ITEM_SELF_MULTIPLE", true },
    { "LOOT_ITEM_SELF", true },
    { "LOOT_ITEM_PUSHED_SELF_MULTIPLE", false },
    { "LOOT_ITEM_PUSHED_SELF", false },
    { "LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE", true },
    { "LOOT_ITEM_BONUS_ROLL_SELF", true },
    { "LOOT_ITEM_CREATED_SELF_MULTIPLE", false },
    { "LOOT_ITEM_CREATED_SELF", false },
}

-- Forever sends some loot lines, like fishing and crafting, with a plain [Name] instead of a link.
local function ItemString(text)
    if text:find("|Hitem:", 1, true) then return text end
    local name = text:match("^%[(.-)%]$")
    if not name then return end
    if rollLinks[name] then return rollLinks[name] end
    local itemID = C_Item.GetItemInfoInstant(name)
    return itemID and "item:" .. itemID
end

local function OnLoot(text)
    for _, k in ipairs(ITEM_KEYS) do
        local entry, count = Match(k[1], text)
        if entry then
            local itemLink = ItemString(entry)
            if itemLink then ShowItem(itemLink, tonumber(count) or 1, nil, true, k[2]) end
            return
        end
    end
end

-- The game's own words for each Enum.EncounterLootDropRollState, English when it lacks one.
local ROLL_LABELS = {
    NeedMainSpec = { "NEED", "Need" },
    NeedOffSpec = { "NEED", "Need" },
    Transmog = { "TRANSMOGRIFY", "Transmog" },
    Greed = { "GREED", "Greed" },
}

local function RollText(details)
    local roll = details and Plain(details.roll, "number")
    if not roll then return end
    local status = Plain(details.state, "number")
    for key, value in pairs(Enum.EncounterLootDropRollState or {}) do
        local label = value == status and ROLL_LABELS[key]
        if label then return (_G[label[1]] or label[2]) .. " " .. roll end
    end
    return tostring(roll)
end

-- A nil winner means everyone passed.
local function ShowRoll(key, itemLink, itemName, winner, class, roll, retried)
    local name, quality, iconTex, _
    if itemLink then
        name, _, quality, _, _, _, _, _, _, iconTex = C_Item.GetItemInfo(itemLink)
        if not name and not retried then
            Item:CreateFromItemLink(itemLink)
                :ContinueOnItemLoad(
                    function() ShowRoll(key, itemLink, itemName, winner, class, roll, true) end
                )
            return
        end
    end
    local color = ITEM_QUALITY_COLORS[quality or 1] or ITEM_QUALITY_COLORS[1]
    local entry = color.hex .. (name or itemName or "?") .. "|r"
    local text
    if winner then
        -- The suite's class color (custom class colors included); an unknown class stays uncolored.
        local classColor = class and RAID_CLASS_COLORS[class] and CUI.GetClassColor(class)
        if classColor then winner = CUI.HexColor(classColor.r, classColor.g, classColor.b) .. winner .. "|r" end
        text = CUI.Lf("%s won %s", winner, entry)
    else
        text = CUI.Lf("Everyone passed on %s", entry)
    end
    Emit(key, {
        icon = iconTex or UNKNOWN_ICON,
        text = text,
        sub = roll,
        border = color,
        link = itemLink,
        flat = roll and (text .. " (" .. roll .. ")") or text,
        badge = roll and roll:match("%d+"),
    })
end

-- The history updates a drop on every pick; it is shown once, when it has a winner or everyone passed.
local shownDrops = {}
local function OnDrop(encounterID, lootListID)
    local key = "roll:" .. encounterID .. ":" .. lootListID
    if shownDrops[key] then return end
    local drop = C_LootHistory.GetSortedInfoForDrop(encounterID, lootListID)
    local winner = drop and drop.winner
    if not (winner or (drop and drop.allPassed == true)) then return end
    shownDrops[key] = true
    local raw = Plain(drop.itemHyperlink, "string")
    local name = raw and raw:match("%[(.-)%]")
    local itemLink = raw and raw:find("|Hitem:", 1, true) and raw or nil
    if itemLink and name then rollLinks[name] = itemLink end
    local roll = RollText(winner)
    if winner and winner.isSelf == true then
        if name and roll then wins[name] = roll end
        return
    end
    ShowRoll(
        key,
        itemLink,
        name,
        winner and Plain(winner.playerName, "string"),
        winner and Plain(winner.playerClass, "string"),
        roll
    )
end

-- Money lines spell out each coin with the client's own "%d Gold" etc.
local COIN_KEYS = { GOLD_AMOUNT = 10000, SILVER_AMOUNT = 100, COPPER_AMOUNT = 1 }
local function OnMoney(text)
    local copper = 0
    for key, mult in pairs(COIN_KEYS) do
        local num = Match(key, text, true)
        if num then copper = copper + tonumber(num) * mult end
    end
    if copper <= 0 then return end
    if Get("tracker") then Earn("coin", copper) end
    if Get("money") then ShowMoney(copper) end
end

local function OnFaction(text)
    local faction, amount = Match("FACTION_STANDING_INCREASED", text)
    if faction then return ShowReputation(faction, tonumber(amount)) end
    faction, amount = Match("FACTION_STANDING_DECREASED", text)
    if faction then return ShowReputation(faction, -tonumber(amount)) end
end

local function OnSkill(text)
    local skill, rank = Match("SKILL_RANK_UP", text)
    if skill then ShowSkill(skill, tonumber(rank)) end
end

-- tracked: the tracker counts these, so it listens while their rows are off.
local CHAT_EVENTS = {
    CHAT_MSG_LOOT = { setting = "items", handler = OnLoot, tracked = true },
    CHAT_MSG_MONEY = { setting = "money", handler = OnMoney, tracked = true },
    CHAT_MSG_COMBAT_FACTION_CHANGE = { setting = "reputation", handler = OnFaction },
    CHAT_MSG_SKILL = { setting = "skills", handler = OnSkill },
}

local function OnEvent(_, evt, ...)
    local chat = CHAT_EVENTS[evt]
    if chat then
        local text = Plain((...), "string")
        if text then chat.handler(text) end
    elseif evt == "CURRENCY_DISPLAY_UPDATE" then
        local currencyID, _, change = ...
        currencyID, change = Plain(currencyID, "number"), Plain(change, "number")
        if currencyID and change and change > 0 then ShowCurrency(currencyID, change) end
    elseif evt == "LOOT_HISTORY_UPDATE_DROP" then
        local encounterID, lootListID = ...
        encounterID, lootListID = Plain(encounterID, "number"), Plain(lootListID, "number")
        if encounterID and lootListID then OnDrop(encounterID, lootListID) end
    end
end

-------------------------------------------------------------------------------
--  Setup
-------------------------------------------------------------------------------
local RefreshPreview

local function ApplyStyle()
    RefreshPreview()
    if not anchor then return end
    anchor:SetSize(Get("width"), AnchorHeight())
    -- Pooled rows are styled when Push takes them.
    for _, row in ipairs(isActive) do
        StyleRow(row)
        Fill(row)
    end
    while #isActive > Get("maxRows") do
        Release(isActive[#isActive])
    end
    UpdateSummary()
    Layout()
end

local function CreateAnchor()
    if anchor then return end
    anchor = CreateFrame("Frame", nil, UIParent)
    anchor:SetFrameStrata("MEDIUM")
    feed.frame = anchor
    ApplyStyle()
    F.Place(anchor)
end

local function ClearRows()
    while isActive[1] do
        Release(isActive[1])
    end
end

local function Apply()
    if events then events:UnregisterAllEvents() end
    if not Enabled() then
        ClearRows()
        if summary then summary:Hide() end
        SyncSessionClock()
        return
    end
    CreateAnchor()
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    for evt, chat in pairs(CHAT_EVENTS) do
        if Get(chat.setting) or (chat.tracked and Get("tracker")) then events:RegisterEvent(evt) end
    end
    if Get("currency") then events:RegisterEvent("CURRENCY_DISPLAY_UPDATE") end
    if Get("rolls") and C_LootHistory then events:RegisterEvent("LOOT_HISTORY_UPDATE_DROP") end
end

-- A sample of every enabled source: the player's capital for reputation and
-- classic items of three qualities (item id / count pairs). The rows fade like
-- real ones.
local PREVIEW_ITEMS = { 19019, 1, 4306, 5, 14047, 12 }
local function PreviewRoll()
    local _, itemLink = C_Item.GetItemInfo(PREVIEW_ITEMS[1])
    if itemLink then
        ShowRoll("roll:preview", itemLink, nil, "Thrall", "SHAMAN", (GREED or "Greed") .. " 87")
    end
end

local function Preview()
    if not Enabled() then return end
    CreateAnchor()
    ClearRows()
    if Get("skills") then ShowSkill(CUI.L("Swords"), 42) end
    if Get("reputation") then
        local capital = C_Reputation.GetFactionDataByID(UnitFactionGroup("player") == "Horde" and 76 or 72)
        if capital then ShowReputation(capital.name, 250) end
    end
    if Get("money") then ShowMoney(12345) end
    if Get("items") then
        for index = 1, #PREVIEW_ITEMS, 2 do
            ShowItem("item:" .. PREVIEW_ITEMS[index], PREVIEW_ITEMS[index + 1])
        end
    end
    if Get("rolls") then PreviewRoll() end
end

-------------------------------------------------------------------------------
--  Options preview: the same rows with a sample of every enabled source,
--  drawn in the options content header. Built when the Loot page first
--  opens; it never fades and listens to no events.
-------------------------------------------------------------------------------
local preview -- row set plus its view and every row frame made so far

local SAMPLE_TOTAL, SAMPLE_TIME = 61400, 1200 -- the sample tracker row: copper, seconds

local requested = {} -- preview items asked of the client, once each

-- The Preview samples, newest first, as data. An item the client has not
-- cached yet is asked for once a session and redraws the preview when its
-- load ends; the client also calls back when the load fails, so asking again
-- from the redraw would never stop.
local function PreviewSamples()
    local entries, showItems = {}, Get("items")
    collect = entries
    if Get("rolls") then PreviewRoll() end
    if showItems then
        for index = 1, #PREVIEW_ITEMS, 2 do
            local itemLink = "item:" .. PREVIEW_ITEMS[index]
            if C_Item.GetItemInfo(itemLink) then ShowItem(itemLink, PREVIEW_ITEMS[index + 1]) end
        end
    end
    if Get("money") then ShowMoney(12345) end
    if Get("reputation") then
        local capital = C_Reputation.GetFactionDataByID(UnitFactionGroup("player") == "Horde" and 76 or 72)
        if capital then ShowReputation(capital.name, 250) end
    end
    if Get("skills") then ShowSkill(CUI.L("Swords"), 42) end
    collect = nil
    -- Asked for once the samples are in: the callback can run right away.
    if showItems or Get("rolls") then
        for index = 1, #PREVIEW_ITEMS, 2 do
            local itemID = PREVIEW_ITEMS[index]
            if not requested[itemID] and not C_Item.GetItemInfo(itemID) then
                requested[itemID] = true
                Item:CreateFromItemID(itemID):ContinueOnItemLoad(function() RefreshPreview() end)
            end
        end
    end
    return entries
end

-- force: draw while the header is still being built (not shown yet).
RefreshPreview = function(force)
    local set = preview
    if not (set and (force or set.view:IsVisible())) then return end
    local samples = PreviewSamples()
    local num = math.min(#samples, Get("maxRows"))
    for index = 1, num do
        local row = set.all[index]
        if not row then
            row = NewRow(set.frame)
            row.preview = true
            set.all[index] = row
        end
        row.data = samples[index]
        StyleRow(row)
        Fill(row)
        row:SetAlpha(1)
        row:Show()
        set.rows[index] = row
    end
    for index = num + 1, #set.all do
        set.all[index]:Hide()
        set.rows[index] = nil
    end
    if Get("tracker") then
        set.summary = set.summary or NewSummary(set.frame)
        PlaceSummary(set.summary)
        PaintSummary(set.summary, SAMPLE_TOTAL, SAMPLE_TIME)
    elseif set.summary then
        set.summary:Hide()
    end
    local wid = Get("width")
    local hgt = num > 0 and AnchorHeight(num) or Get("rowHeight")
    local pw = set.view:GetParent():GetWidth()
    local available = (pw > 0 and pw) or set.availableWidth or wid + 40
    local scale = math.min(1, math.max(100, available - 40) / wid)
    set.frame:SetSize(wid, hgt)
    set.frame:SetScale(scale)
    Layout(set)
    set.previewHeight = hgt * scale + 30
    set.view:SetHeight(set.previewHeight)
    if set.onHeightChanged then set.onHeightChanged(set.previewHeight) end
end

-- parent -> the dress its size hook was made for: the options page pool
-- (CludesUI_FramePool.lua) resets a kept header root before each build,
-- which drops the hook, so a new dress (Pool.Gen) hooks again; a plain frame
-- (no Gen) is hooked once.
local hookedParents = setmetatable({}, { __mode = "k" })
local function CreateSettingsPreview(parent, availableWidth, onHeightChanged)
    local set = preview
    if not set then
        set = { rows = {}, all = {} }
        set.view = CreateFrame("Frame", nil, parent)
        set.frame = CreateFrame("Frame", nil, set.view)
        set.frame:SetPoint("CENTER")
        set.view:SetScript("OnShow", function() RefreshPreview() end)
        preview = set
    end
    -- Frames outlive a page rebuild, so the view is reused.
    set.availableWidth, set.onHeightChanged = availableWidth, onHeightChanged
    set.view:SetParent(parent)
    set.view:ClearAllPoints()
    set.view:SetPoint("TOPLEFT")
    set.view:SetPoint("TOPRIGHT")
    local dress = POOL.Gen and POOL.Gen(parent) or true
    if hookedParents[parent] ~= dress then
        hookedParents[parent] = dress
        local lastWidth
        parent:HookScript("OnSizeChanged", function(_, width)
            if width == lastWidth then return end
            lastWidth = width
            if set.view:GetParent() == parent then RefreshPreview() end
        end)
    end
    set.view:Show()
    RefreshPreview(true)
    return set
end

-- Options-page entry points.
CUI._LootFeed = {
    Get = Get,
    Cfg = Cfg,
    Apply = Apply,
    ApplyStyle = ApplyStyle,
    ApplyPosition = function() F.Place(anchor) end,
    Preview = Preview,
    CreateSettingsPreview = CreateSettingsPreview,
    RefreshPreview = function() RefreshPreview() end,
}

F.Start(Apply, {
    key = "CUI_LootFeed",
    label = "Loot Feed",
    order = 732,
    minWidth = 150,
    frame = function(build)
        if build then CreateAnchor() end
        return anchor
    end,
    -- Follows Max Rows and Row Height.
    height = AnchorHeight,
    applyStyle = ApplyStyle,
})
