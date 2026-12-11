if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_AutoGreed.lua  (WoW Forever only)
--  Auto Greed on Greens (off by default): in a group, every green item that
--  comes up for a roll gets Greed for you, and chat says which. Blue and
--  better are always left to you, and so is a green recipe, a green on your
--  BiS list or one Upgrades on Tooltips rates as an upgrade for you. A bind-on-pickup green
--  still asks: the game's own confirmation comes up and is never clicked.
-------------------------------------------------------------------------------
local THIS_ADDON, module = ...

local F = module.Feature("autoGreed", { enabled = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local GREEN = 2
local GREED = 2

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local function Say(text) CUI.Print("|cff4cc9f0" .. CUI.L("Auto Greed:") .. "|r " .. text) end

-- Why you may want to Need a green: the line chat gives, or nil to Greed it.
local function WantedByYou(link)
    local itemID = link and tonumber(link:match("item:(%d+)"))
    if not itemID then return nil end
    -- A recipe or pattern may be one you can learn: your call, not a Greed.
    local classID = select(6, C_Item.GetItemInfoInstant(itemID))
    if classID == Enum.ItemClass.Recipe then
        return CUI.Lf("%s is a recipe, so the roll is yours.", link)
    end
    local bis = CUI._BiS
    if bis and bis.Get("enabled") and module.BisSlotOf and module.BisSlotOf(itemID) then
        return CUI.Lf("%s is on your BiS list, so the roll is yours.", link)
    end
    if module.ItemGain and module.ItemGain(itemID, link) ~= nil then
        return CUI.Lf("%s is an upgrade for you, so the roll is yours.", link)
    end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, _, rollID)
    rollID = Plain(rollID)
    if not rollID then return end
    local _, _, _, quality = GetLootRollItemInfo(rollID)
    if Plain(quality) ~= GREEN then return end
    local link = GetLootRollItemLink and Plain(GetLootRollItemLink(rollID))
    local yours = WantedByYou(link)
    if yours then
        Say(yours)
        return
    end
    RollOnLoot(rollID, GREED)
    Say(CUI.Lf("Rolled Greed on %s.", link or CUI.L("a green item")))
end)

local Apply

-- If the game will not let addons roll, Auto Greed turns itself off and says
-- so once, rather than failing on every roll.
local blockWatch = CreateFrame("Frame")
blockWatch:SetScript("OnEvent", function(_, _, addon, func)
    if addon ~= THIS_ADDON or type(func) ~= "string" or not func:find("RollOnLoot", 1, true) then return end
    Cfg().enabled = false
    Apply()
    CUI.Print("|cff4cc9f0" .. CUI.L("Auto Greed:") .. "|r " .. CUI.L("The game does not let addons roll on loot, so it has been turned off."))
end)

function Apply()
    events:UnregisterAllEvents()
    blockWatch:UnregisterAllEvents()
    if not Enabled() then return end
    events:RegisterEvent("START_LOOT_ROLL")
    blockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
    blockWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
end

CUI._AutoGreed = { Get = Get, Cfg = Cfg, Apply = Apply }

F.Start(Apply)
