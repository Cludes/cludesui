if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_InstanceReset.lua  (WoW Forever only)
--  Reset Dungeons (/creset, a button on the Dungeons page and in the Forever
--  Tools menu): resets your dungeons when you can, and when you cannot says
--  why in plain words (leave the dungeon first, or only the leader can). The
--  game itself then says which dungeons were reset. With the instance cap in
--  mind, it also says how many you have entered this hour when Instance
--  Tracker is on.
-------------------------------------------------------------------------------
local THIS_ADDON = ...

local function Say(text) CUI.Print("|cff4cc9f0" .. CUI.L("Reset Dungeons:") .. "|r " .. CUI.SentenceCase(text)) end

-- Why a reset cannot happen now, or nil when it can.
local function Blocker()
    local inside, kind = IsInInstance()
    if inside and (kind == "party" or kind == "raid") then return CUI.L("Leave the dungeon first.") end
    if IsInGroup() and not UnitIsGroupLeader("player") then return CUI.L("Only the group leader can reset dungeons.") end
    return nil
end

local function Reset()
    local why = Blocker()
    if why then return Say(why) end
    ResetInstances()
    local IT = CUI._InstanceTracker
    if IT and IT.Get and IT.Get("enabled") and IT.Count then
        local count, freeIn = IT.Count()
        local cap = IT.Get("cap") or 10
        local text = CUI.Lf("Reset sent. You have entered %1$d of %2$d dungeons this hour.", count, cap)
        -- At the cap a fresh copy cannot be entered yet: say when one frees.
        if count >= cap and freeIn and freeIn > 0 then
            text = text .. " " .. CUI.Lf("You can enter another in %d min.", math.max(1, math.ceil(freeIn / 60)))
        end
        Say(text)
    end
end

SLASH_CUIRESET1 = "/creset"
SlashCmdList.CUIRESET = Reset

-- If the game will not let addons reset, say so (the slash command and the
-- button are the only callers, so there is nothing to switch off).
local blockWatch = CreateFrame("Frame")
blockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
blockWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
blockWatch:SetScript("OnEvent", function(_, _, addon, func)
    if addon ~= THIS_ADDON or type(func) ~= "string" or not func:find("ResetInstances", 1, true) then return end
    Say(CUI.L("The game does not let addons reset dungeons. Use the reset option on your portrait instead."))
end)

CUI._InstanceReset = { Reset = Reset, Blocker = Blocker }
