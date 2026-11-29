if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_GearCheck.lua  (WoW Forever only)
--  Repair Check on Entering: walking into a dungeon or raid, if any piece of
--  your gear is below the chosen durability (50% by default) chat says which
--  ones and how worn, so you can repair before the first pull instead of
--  finding out mid-run. Broken pieces (0%) are named first.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("gearCheck", { enabled = true, below = 50 })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local SLOTS = {
    { 1, "Head" }, { 3, "Shoulders" }, { 5, "Chest" }, { 6, "Waist" }, { 7, "Legs" }, { 8, "Feet" },
    { 9, "Wrists" }, { 10, "Hands" }, { 16, "Main Hand" }, { 17, "Off Hand" }, { 18, "Ranged" },
}
local lastInstance -- the instance last checked, so a reload or a floor change inside does not repeat it

-- Worn pieces below the line: { name, pct }, worst first.
local function Worn(line)
    local list = {}
    for _, slot in ipairs(SLOTS) do
        local now, most = GetInventoryItemDurability(slot[1])
        if now and most and most > 0 then
            local pct = math.floor(now / most * 100 + 0.5)
            if pct < line then list[#list + 1] = { name = CUI.L(slot[2]), pct = pct } end
        end
    end
    table.sort(list, function(a, b) return a.pct < b.pct end)
    return list
end

local function Check()
    local worn = Worn(Get("below"))
    if #worn == 0 then return end
    local parts = {}
    for _, piece in ipairs(worn) do
        parts[#parts + 1] = piece.pct == 0 and ("|cffff4040%s broken|r"):format(piece.name) or ("%s %d%%"):format(piece.name, piece.pct)
    end
    CUI.Print("|cff4cc9f0" .. CUI.L("Repair Check:") .. "|r " .. table.concat(parts, ", ") .. ". " .. CUI.L("Repair before the first pull."))
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function()
    local inside, kind = IsInInstance()
    if not (inside and (kind == "party" or kind == "raid")) then
        lastInstance = nil
        return
    end
    local _, _, _, _, _, _, _, id = GetInstanceInfo()
    if id == lastInstance then return end
    lastInstance = id
    -- After the loading screen, once your gear has been read.
    C_Timer.After(2, Check)
end)

local function Apply()
    events:UnregisterAllEvents()
    if Enabled() then events:RegisterEvent("PLAYER_ENTERING_WORLD") end
end

CUI._GearCheck = { Get = Get, Cfg = Cfg, Apply = Apply, Worn = Worn, Check = Check }

F.Start(Apply)
