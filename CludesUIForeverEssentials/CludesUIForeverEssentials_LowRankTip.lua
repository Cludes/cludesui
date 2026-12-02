if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_LowRankTip.lua  (WoW Forever only)
--  Low Rank on Tooltips: hovering a spell you know that is not your highest
--  rank of it (on an action bar, in the spellbook) adds an orange line naming
--  the rank you know, so old ranks left on your bars stand out. Ranks you do
--  not know (at a trainer) get nothing.
--  The highest rank per spell name is read from the spellbook once and again
--  only after the spellbook changes (SPELLS_CHANGED marks it stale).
-------------------------------------------------------------------------------
local _, module = ...

local F = module.Feature("lowRankTip", { enabled = true })
local Get, Enabled, Cfg = F.Get, F.Enabled, F.Cfg

local PLAYER = Enum.SpellBookSpellBank.Player
local top, stale = {}, true -- spell name -> highest known rank's spell ID

local function Readable(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end

local function ReadTop()
    wipe(top)
    stale = false
    for line = 1, (C_SpellBook.GetNumSpellBookSkillLines() or 0) do
        local li = C_SpellBook.GetSpellBookSkillLineInfo(line)
        if li and not li.offSpecID then
            for slot = li.itemIndexOffset + 1, li.itemIndexOffset + li.numSpellBookItems do
                if
                    C_SpellBook.GetSpellBookItemType(slot, PLAYER) == Enum.SpellBookItemType.Spell
                    and not C_SpellBook.IsSpellBookItemLowRank(slot, PLAYER)
                then
                    local details = C_SpellBook.GetSpellBookItemInfo(slot, PLAYER)
                    if details and details.spellID and details.name then top[details.name] = details.spellID end
                end
            end
        end
    end
end

-- The line for a spell ID, or nil when it is your highest rank (or unknown).
local function LineFor(ident)
    if not (Readable(ident) and type(ident) == "number") then return nil end
    local name = C_Spell.GetSpellName(ident)
    if not name then return nil end
    if stale then ReadTop() end
    local best = top[name]
    if not best or best == ident or not C_SpellBook.IsSpellKnown(ident) then return nil end
    local rank = C_Spell.GetSpellSubtext(best)
    if type(rank) ~= "string" or rank == "" then return CUI.L("You know a higher rank of this spell.") end
    return CUI.Lf("You know a higher rank: %s.", rank)
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Spell, function(tooltip, payload)
        if not Enabled() or (tooltip.IsForbidden and tooltip:IsForbidden()) then return end
        if tooltip ~= GameTooltip or type(payload) ~= "table" or not Readable(payload) then return end
        local line = LineFor(payload.id)
        if line then tooltip:AddLine(line, 1, 0.5, 0.25, true) end
    end)
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function() stale = true end)

local function Apply()
    events:UnregisterAllEvents()
    stale = true
    if Enabled() then events:RegisterEvent("SPELLS_CHANGED") end
end

CUI._LowRankTip = { Get = Get, Cfg = Cfg, Apply = Apply, LineFor = LineFor }

F.Start(Apply)
