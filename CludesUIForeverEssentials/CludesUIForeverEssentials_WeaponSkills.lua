if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_WeaponSkills.lua  (WoW Forever only)
--  Weapon Skills: /cskills lists your weapon skills and Defense that are
--  below their cap, with how far behind. Logging in, leveling up and
--  equipping a weapon, chat warns when the weapon in your hands has a skill
--  well behind (20 points by default): a low weapon skill misses more and is
--  glanced more. Equipping warns once a session per skill, so swapping
--  weapons back and forth stays quiet.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("weaponSkills", { enabled = true, behind = 20 })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

-- Skill lines of the weapon skills and Defense.
local SKILLS = { 43, 55, 44, 172, 54, 160, 173, 136, 229, 473, 162, 45, 46, 226, 176, 228, 95 }
-- Weapon item subclass -> its skill line.
local SKILL_OF_SUBCLASS = {
    [0] = 44, [1] = 172, [2] = 45, [3] = 46, [4] = 54, [5] = 160, [6] = 229, [7] = 43,
    [8] = 55, [10] = 136, [13] = 473, [15] = 173, [16] = 176, [18] = 226, [19] = 228,
}
local WEAPON_CLASS = 2
local SLOTS = { 16, 17, 18 } -- main hand, off hand, ranged

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

-- A known skill: name, rank and cap (rank includes the modifier), or nil.
local function Skill(id)
    local info = C_SkillInfo.GetSkillLineInfoByID(id)
    local rank, cap = info and Plain(info.rank), info and Plain(info.maxRank)
    if not (rank and cap and cap > 0 and info.name and info.name ~= "") then return nil end
    return info.name, rank + (Plain(info.modifier) or 0), cap
end

-- Skills below their cap: { name, rank, cap, gap }, furthest behind first.
local function Behind()
    local list = {}
    for _, id in ipairs(SKILLS) do
        local name, rank, cap = Skill(id)
        if name and rank < cap then list[#list + 1] = { name = name, rank = rank, cap = cap, gap = cap - rank } end
    end
    table.sort(list, function(a, b) return a.gap > b.gap end)
    return list
end

-- The skills of the weapons you hold, well behind: { name, gap }.
local function HeldBehind(limit)
    local out, seen = {}, {}
    for _, slot in ipairs(SLOTS) do
        local link = GetInventoryItemLink("player", slot)
        if link then
            local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(link)
            local id = classID == WEAPON_CLASS and SKILL_OF_SUBCLASS[subclassID]
            if id and not seen[id] then
                seen[id] = true
                local name, rank, cap = Skill(id)
                if name and cap - rank >= limit then out[#out + 1] = { name = name, gap = cap - rank } end
            end
        end
    end
    return out
end

local function Show()
    local list = Behind()
    if #list == 0 then
        CUI.Print("|cff4cc9f0" .. CUI.L("Weapon Skills:") .. "|r " .. CUI.L("All at their cap."))
        return
    end
    local parts = {}
    for _, s in ipairs(list) do
        parts[#parts + 1] = ("%s %d/%d"):format(s.name, s.rank, s.cap)
    end
    CUI.Print("|cff4cc9f0" .. CUI.L("Weapon Skills:") .. "|r " .. CUI.L("Below their cap:") .. " " .. table.concat(parts, ", ") .. ".")
end

local warnedSkills = {} -- [skill name] = true once warned this session

-- onlyNew: an equip, which skips skills already warned about this session.
local function Warn(onlyNew)
    local held = HeldBehind(Get("behind"))
    local parts = {}
    for _, s in ipairs(held) do
        if not (onlyNew and warnedSkills[s.name]) then
            warnedSkills[s.name] = true
            parts[#parts + 1] = CUI.Lf("%1$s is %2$d behind", s.name, s.gap)
        end
    end
    if #parts == 0 then return end
    CUI.Print("|cff4cc9f0" .. CUI.L("Weapon Skills:") .. "|r " .. table.concat(parts, ", ") .. ". " .. CUI.L("You will miss more until you train it up on easier mobs."))
end

SLASH_CUIWEAPONSKILLS1 = "/cskills"
SlashCmdList.CUIWEAPONSKILLS = Show

local events = CreateFrame("Frame")
local warnedLogin = false
local WEAPON_SLOT = { [16] = true, [17] = true, [18] = true }
local equipQueued = false
events:SetScript("OnEvent", function(_, event, slot)
    if event == "PLAYER_EQUIPMENT_CHANGED" then
        if not WEAPON_SLOT[slot] or equipQueued then return end
        -- One check once a weapon set swap has settled.
        equipQueued = true
        C_Timer.After(1, function()
            equipQueued = false
            Warn(true)
        end)
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then
        if warnedLogin then return end
        warnedLogin = true
    end
    -- After the skills update for the new level (or the login has settled).
    C_Timer.After(3, function() Warn(false) end)
end)

local function Apply()
    events:UnregisterAllEvents()
    if not Enabled() then return end
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("PLAYER_LEVEL_UP")
    events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
end

CUI._WeaponSkills = { Get = Get, Cfg = Cfg, Apply = Apply, Show = Show, Warn = Warn, Behind = Behind, HeldBehind = HeldBehind }

F.Start(Apply)
