if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_PetHappiness.lua  (WoW Forever only)
--  Pet Happiness Alert (hunters): when your pet's mood drops to Unhappy (or,
--  if you like, to Content) a message on screen and a chat line say so, with
--  the damage it is doing now and what it eats, so you feed it before it
--  runs off. At most once every few minutes per mood, so a pet sitting at
--  Content does not nag.
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("petHappiness", { enabled = true, content = false })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local QUIET = 300 -- seconds before the same mood is said again
local lastMood, saidAt = nil, {}

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end

local function Check()
    local _, hunterPet = HasPetUI()
    if not hunterPet then
        lastMood = nil
        return
    end
    local mood, damage = C_PetInfo.GetPetHappiness()
    mood, damage = Plain(mood), Plain(damage)
    if not mood then return end
    local was = lastMood
    lastMood = mood
    -- Only a drop (or a new pet already low), and only the moods asked for.
    if was and mood >= was then return end
    local wanted = mood == 1 or (mood == 2 and Get("content"))
    if not wanted or GetTime() - (saidAt[mood] or -QUIET) < QUIET then return end
    saidAt[mood] = GetTime()
    local name = Plain(UnitName("pet")) or CUI.L("Your pet")
    local text = mood == 1 and CUI.Lf("%s is unhappy: feed it.", name) or CUI.Lf("%s is only content: feed it soon.", name)
    if UIErrorsFrame then UIErrorsFrame:AddMessage(text, 1, 0.6, 0.2) end
    local extra = {}
    if damage then extra[#extra + 1] = CUI.Lf("doing %d%% damage", damage) end
    local diet = C_PetInfo.GetPetFoodTypes and C_PetInfo.GetPetFoodTypes()
    if diet and #diet > 0 then extra[#extra + 1] = CUI.L("eats") .. " " .. table.concat(diet, ", ") end
    CUI.Print("|cff4cc9f0" .. CUI.L("Pet:") .. "|r " .. text .. (#extra > 0 and (" (" .. table.concat(extra, "; ") .. ")") or ""))
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if event == "UNIT_PET" then lastMood = nil end
    Check()
end)

local function Apply()
    events:UnregisterAllEvents()
    lastMood = nil
    local _, class = UnitClass("player")
    if not Enabled() or class ~= "HUNTER" then return end
    events:RegisterUnitEvent("UNIT_HAPPINESS", "pet")
    events:RegisterUnitEvent("UNIT_PET", "player")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
end

CUI._PetHappiness = { Get = Get, Cfg = Cfg, Apply = Apply, Check = Check }

F.Start(Apply)
