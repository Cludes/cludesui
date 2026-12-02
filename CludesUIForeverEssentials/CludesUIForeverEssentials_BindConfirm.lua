if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_BindConfirm.lua  (WoW Forever only)
--  Confirm Bind on Pickup When Solo (off by default): looting an item that
--  binds when picked up skips the game's "are you sure" question while you
--  are not in a group (there is no one else it could go to), and chat names
--  the item. In a group the question stays.
-------------------------------------------------------------------------------
local THIS_ADDON, module = ...

local F = module.Feature("bindConfirm", { enabled = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local function Say(text)
    CUI.Print("|cff4cc9f0" .. CUI.L("Loot:") .. "|r " .. CUI.SentenceCase(text))
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, _, slot)
    slot = not (issecretvalue and issecretvalue(slot)) and tonumber(slot) or nil
    if not slot or IsInGroup() then return end
    local link = GetLootSlotLink and GetLootSlotLink(slot)
    ConfirmLootSlot(slot)
    StaticPopup_Hide("LOOT_BIND")
    if link then Say(CUI.Lf("Took %s, which is now bound to you.", link)) end
end)

local Apply

-- If the game will not let addons confirm loot, the option turns itself off and says so once.
local blockWatch = CreateFrame("Frame")
blockWatch:SetScript("OnEvent", function(_, _, addon, func)
    if addon ~= THIS_ADDON or type(func) ~= "string" or not func:find("ConfirmLootSlot", 1, true) then return end
    Cfg().enabled = false
    Apply()
    Say(CUI.L("The game does not let addons confirm loot, so Confirm Bind on Pickup When Solo has been turned off."))
end)

function Apply()
    events:UnregisterAllEvents()
    blockWatch:UnregisterAllEvents()
    if not Enabled() then return end
    events:RegisterEvent("LOOT_BIND_CONFIRM")
    blockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
    blockWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
end

CUI._BindConfirm = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
