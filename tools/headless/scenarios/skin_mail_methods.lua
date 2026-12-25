-- The mail window as 12.1.5 built it (InboxFrame:Update, OpenMailFrame:Update,
-- page buttons as keys on InboxFrame): the Mail skin and the Alt List hook the
-- methods, the skin reaches the unnamed page buttons, the list still paints.
local CUI = rawget(_G, "CludesUI")
if CUI.IS_FOREVER then
    OUT:write("retail only\n")
    return
end
local mod = CUI._ModuleNS["CludesUIBlizzardSkin"]
for _, gone in ipairs({ "InboxFrame_Update", "OpenMail_Update", "InboxPrevPageButton", "InboxNextPageButton" }) do
    rawset(_G, gone, false)
end
local function Frame(name, parent)
    local f = CreateFrame("Frame", name, parent or UIParent)
    f:SetSize(300, 300)
    f:SetPoint("CENTER")
    f.NineSlice, f.Inset, f.CloseButton, f.TitleContainer, f.ClosePanelButton = false, false, false, false, false
    rawset(_G, name .. "CloseButton", false)
    rawset(_G, name, f)
    return f
end
local mail = Frame("MailFrame")
local inbox = Frame("InboxFrame", mail)
local letter = Frame("OpenMailFrame")
local send = Frame("SendMailFrame", mail)
letter:Hide()
local function Original() end
inbox.Update, letter.Update = Original, Original
rawset(_G, "MailFrameTab_OnClick", function() end)
for _, key in ipairs({ "PrevPageButton", "NextPageButton" }) do
    local b = CreateFrame("Button", nil, inbox)
    b:SetSize(32, 32)
    b:SetPoint("BOTTOMLEFT", inbox, "BOTTOMLEFT", 20, 20)
    inbox[key] = b
end
-- The rest of the window's art is left out: stand-ins would recurse in the sweeps.
local names = { "MailFrameBg", "InboxFrameBg", "OpenAllMail", "InboxCurrentPage", "SendMailNameEditBox",
    "SendMailSubjectEditBox", "SendMailMoneyInset", "SendMailMoneyBg", "SendMailMailButton", "SendMailCancelButton",
    "MailFrameTab1", "MailFrameTab2", "OpenMailFrameBg", "OpenMailLetterButton", "OpenMailMoneyButton",
    "OpenMailSubject", "OpenMailSender", "OpenMailBodyText", "OpenMailArithmeticLine", "ConsortiumMailFrame" }
for i = 1, 16 do
    names[#names + 1] = "MailItem" .. i
    names[#names + 1] = "SendMailAttachment" .. i
    names[#names + 1] = "OpenMailAttachmentButton" .. i
end
for _, name in ipairs(names) do
    rawset(_G, name, false)
end
-- The window-wide sweeps walk real Blizzard art; only the mail pack is on trial.
for _, sweep in ipairs({ "Shell", "RemovePortrait", "CommonChrome", "ScrollBarsIn", "NormalizeTabRow", "HookShow",
    "Restrip", "UpdateAllTabs" }) do
    mod.WSkin[sweep] = function() end
end
rawset(_G, "geterrorhandler", function() return function(e) OUT:write("skin error " .. tostring(e) .. "\n") end end)
HARNESS_FIRE_EVENT("ADDON_LOADED", "Blizzard_MailFrame")
OUT:write("skin hooks inbox " .. tostring(inbox.Update ~= Original) .. " letter " .. tostring(letter.Update ~= Original) .. "\n")
OUT:write("prev button width " .. inbox.PrevPageButton:GetWidth() .. " next " .. inbox.NextPageButton:GetWidth() .. "\n")
local skinned = inbox.Update
CludesUIDB.mailAltList = true
C_AddOns.IsAddOnLoaded = function() return true end
mod.MailAlts.Refresh()
OUT:write("alt list hooks inbox " .. tostring(inbox.Update ~= skinned) .. "\n")
local panel = _G.CludesUIMailAltList
OUT:write("alt list panel " .. tostring(panel ~= nil and panel:IsShown()) .. "\n")
local ok, err = pcall(function()
    inbox:Update()
    letter:Update()
end)
OUT:write("updates run " .. tostring(ok) .. " " .. tostring(err) .. "\n")
