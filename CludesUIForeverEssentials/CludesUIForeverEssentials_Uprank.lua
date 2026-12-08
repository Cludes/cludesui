if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_Uprank.lua  (WoW Forever only)
--  When you or your pet get a higher rank of a spell, swaps every lower rank
--  of that spell on the action bars for the new one and reports it in chat
--  (the pet bar follows the pet's spellbook by itself). The highest rank of
--  each spell is remembered per character and per pet, so a rank learned
--  while the option was off or the pet was away is caught at the next check.
--  A character's first check upranks everything; after that a lower rank
--  placed on purpose stays. Each spec has its own bars, so the highest ranks
--  are remembered per spec, and swapping spec upranks everything on the new
--  spec's bars (ranks are often bought while the other spec is active).
--
--  Cost: nothing while off. While on, every event only marks what to read and
--  one check per frame reads it: the player's whole spellbook at the first
--  check after login and when the option is turned on, otherwise just the
--  spells LEARNED_SPELL_IN_SKILL_LINE names; the pet's spellbook (a few slots)
--  on SPELLS_CHANGED (the only event a pet learning a rank fires), UNIT_PET and
--  PET_BAR_UPDATE. The 180 action slots are walked only when a rank went up.
-------------------------------------------------------------------------------
local _, module = ...

local MAX_ACTION_SLOT = 180
local PLAYER, PET = Enum.SpellBookSpellBank.Player, Enum.SpellBookSpellBank.Pet

-- Settings live in CludesUIDB.spellUprank; unset keys read these.
local F = module.Feature("spellUprank", { enabled = false })

local events, flusher
local booted -- the login apply has run
local firstScan -- the first SPELLS_CHANGED after login reads the player's spellbook whole
local wantPlayer, wantPet = false, false -- what the next check reads
local wantAll = false -- after a spec swap: every lower rank on the bars goes up
local learned = {} -- spell IDs learned since the last check
local pending = { player = {}, pet = {} } -- spell names to uprank once out of combat with an empty cursor
-- Read tables, reused by every read
local playerTop, petTop, petSlots, counts = {}, {}, {}, {}

local function Plain(val, kind)
    if not issecretvalue(val) and type(val) == (kind or "number") then return val end
end

-------------------------------------------------------------------------------
--  Spellbooks: the highest rank per spell name
-------------------------------------------------------------------------------
local function ReadPlayerTop()
    wipe(playerTop)
    for line = 1, (C_SpellBook.GetNumSpellBookSkillLines() or 0) do
        local li = C_SpellBook.GetSpellBookSkillLineInfo(line)
        if li and not li.offSpecID then
            for slot = li.itemIndexOffset + 1, li.itemIndexOffset + li.numSpellBookItems do
                if
                    C_SpellBook.GetSpellBookItemType(slot, PLAYER) == Enum.SpellBookItemType.Spell
                    and not C_SpellBook.IsSpellBookItemPassive(slot, PLAYER)
                    and not C_SpellBook.IsSpellBookItemLowRank(slot, PLAYER)
                then
                    local details = C_SpellBook.GetSpellBookItemInfo(slot, PLAYER)
                    if details and details.spellID and details.name then
                        playerTop[details.name] = details.spellID
                    end
                end
            end
        end
    end
    return playerTop
end
-- The player's highest rank per spell name, for other features (Action Bar
-- Profiles). The table is reused by the next read: use it straight away.
module.PlayerTopRanks = ReadPlayerTop

-- The pet's highest rank per name, and the spellbook slot of every rank it
-- knows; false when the pet has no spells (none out, or not loaded yet).
local function ReadPetTop()
    wipe(petTop)
    wipe(petSlots)
    local num = C_SpellBook.HasPetSpells()
    if not num or num == 0 then return false end
    for slot = 1, num do
        -- Pet spells are PetAction items; the stances and commands among them carry no spell ID.
        local details = C_SpellBook.GetSpellBookItemInfo(slot, PET)
        if details and details.spellID and details.name and not details.isPassive then
            petSlots[details.spellID] = slot
            if not C_SpellBook.IsSpellBookItemLowRank(slot, PET) then
                petTop[details.name] = details.spellID
            end
        end
    end
    return true
end

-- Family and name: a hunter's two cats stay apart, a warlock's demon keeps its own.
local function PetKey()
    local family, name = Plain(UnitCreatureFamily("pet"), "string"), Plain(UnitName("pet"), "string")
    if name == UNKNOWNOBJECT then return end -- the name loads a moment after the pet
    return family and name and (family .. ":" .. name)
end

-- The highest ranks seen, per character (by GUID: a WoW Forever first name is
-- not unique) and per pet: account data outside the settings, kept out of
-- full exports (CludesUI_Profiles.lua's FULL_EXPORT_EXCLUDED).
local function Known()
    local all = CludesUIDB.spellUprankChars
    if type(all) ~= "table" then
        all = {}
        CludesUIDB.spellUprankChars = all
    end
    local unitGuid = UnitGUID("player")
    local mine = all[unitGuid]
    if not mine then
        mine = { player = {}, pets = {} }
        all[unitGuid] = mine
    end
    return mine
end

-- The active spec's remembered ranks (dual spec: each spec has its own bars).
-- Without a spec, the character's own list.
local function SpecRanks(known)
    local index = C_SpecializationInfo and C_SpecializationInfo.GetSpecialization and C_SpecializationInfo.GetSpecialization()
    index = Plain(index)
    if not index then return known.player end
    known.specs = known.specs or {}
    local ranks = known.specs[index]
    if not ranks then
        ranks = {}
        known.specs[index] = ranks
    end
    return ranks
end

-- Marks every name whose highest rank is not the remembered one, then remembers it.
local function Diff(current, was, into)
    for name, spellID in pairs(current) do
        if was[name] ~= spellID then
            into[name] = true
            was[name] = spellID
        end
    end
end

-- The spells learned since the last check, each on its own; false when one is
-- not in the spellbook yet, so the check reads the whole book instead.
local function ProbeLearned(ranks)
    for spellID in pairs(learned) do
        local name = C_Spell.GetSpellName(spellID)
        local slot, bank = C_SpellBook.FindSpellBookSlotForSpell(spellID)
        if not (name and slot) then return false end
        if
            bank == PLAYER
            and not C_SpellBook.IsSpellBookItemPassive(slot, PLAYER)
            and not C_SpellBook.IsSpellBookItemLowRank(slot, PLAYER)
            and ranks[name] ~= spellID
        then
            ranks[name] = spellID
            pending.player[name] = true
        end
    end
    return true
end

-------------------------------------------------------------------------------
--  Swapping
-------------------------------------------------------------------------------
local function Report()
    for spellID, total in pairs(counts) do
        local name = C_Spell.GetSpellName(spellID)
        local rank = C_Spell.GetSpellSubtext(spellID)
        local spell = (C_Spell.GetSpellLink(spellID) or name or "?")
            .. (rank and rank ~= "" and " (" .. rank .. ")" or "")
        local message = total == 1 and CUI.Lf("Upranked %s on 1 action slot.", spell)
            or CUI.Lf("Upranked %1$s on %2$d action slots.", spell, total)
        CUI.Print(CUI.COLOR_CODES.BRAND .. "CludesUI:|r " .. message)
    end
end

-- A pet keeps only its highest rank, so any other rank of its spell is an old
-- one. A bar spell the player knows is the player's (a lower rank still reads
-- known); a pet spell reads unknown.
local function UprankPending()
    local hasPlayer = next(pending.player) ~= nil
    local hasPet = next(pending.pet) ~= nil and ReadPetTop()
    if hasPlayer then ReadPlayerTop() end
    wipe(counts)

    for action = 1, MAX_ACTION_SLOT do
        local kind, id = GetActionInfo(action)
        id = kind == "spell" and Plain(id)
        local name = id and C_Spell.GetSpellName(id)
        if name then
            local petNew = hasPet and pending.pet[name] and petTop[name]
            local playerNew = hasPlayer and pending.player[name] and playerTop[name]
            if petNew and petNew ~= id and not C_SpellBook.IsSpellKnown(id) then
                C_SpellBook.PickupSpellBookItem(petSlots[petNew], PET)
                PlaceAction(action)
                ClearCursor()
                counts[petNew] = (counts[petNew] or 0) + 1
            elseif playerNew and playerNew ~= id and C_SpellBook.IsSpellKnown(id) then
                C_Spell.PickupSpell(playerNew)
                PlaceAction(action)
                ClearCursor()
                counts[playerNew] = (counts[playerNew] or 0) + 1
            end
        end
    end

    wipe(pending.player)
    wipe(pending.pet)
    Report()
end

-- Placing actions needs no combat and an empty cursor; waits for both.
local function Flush()
    if not (next(pending.player) or next(pending.pet)) then return end
    if InCombatLockdown() then
        CUI.CombatQueue.Defer("SpellUprank", Flush)
        return
    end
    if GetCursorInfo() then
        events:RegisterEvent("CURSOR_CHANGED")
        return
    end
    events:UnregisterEvent("CURSOR_CHANGED")
    UprankPending()
end

-------------------------------------------------------------------------------
--  Checks: one per frame, reading only what the events asked for
-------------------------------------------------------------------------------
local function Check()
    flusher:Hide()
    local known = Known()
    local ranks = SpecRanks(known)
    if next(learned) then
        if not wantPlayer and not ProbeLearned(ranks) then wantPlayer = true end
        wipe(learned)
    end
    if wantAll then
        for name, spellID in pairs(ReadPlayerTop()) do
            ranks[name] = spellID
            pending.player[name] = true
        end
    elseif wantPlayer then
        Diff(ReadPlayerTop(), ranks, pending.player)
    end
    if wantPet then
        local key = PetKey()
        if key and ReadPetTop() then
            local was = known.pets[key]
            if not was then
                was = {}
                known.pets[key] = was
            end
            Diff(petTop, was, pending.pet)
        end
    end
    wantPlayer, wantPet, wantAll = false, false, false
    Flush()
end

-- The next frame runs one check for every event of this one.
local function Queue()
    if not flusher then
        flusher = CreateFrame("Frame")
        flusher:Hide()
        flusher:SetScript("OnUpdate", Check)
    end
    flusher:Show()
end

local function OnEvent(_, evt, spellId)
    if evt == "CURSOR_CHANGED" then
        Flush()
        return
    end
    if evt == "PLAYER_SPECIALIZATION_CHANGED" then
        -- The other spec's bars load a moment after the swap; then every
        -- lower rank on them goes up, not only ranks learned since that spec
        -- was last active (its remembered list could already be up to date
        -- while its bars were not). Checked twice in case they load late.
        for _, delay in ipairs({ 1, 3 }) do
            C_Timer.After(delay, function()
                if not F.Enabled() then return end
                wantAll = true
                Queue()
            end)
        end
        return
    end
    if evt == "LEARNED_SPELL_IN_SKILL_LINE" then
        spellId = Plain(spellId)
        if not spellId then return end
        learned[spellId] = true
    elseif evt == "SPELLS_CHANGED" then
        if firstScan then
            firstScan = false
            wantPlayer = true
        end
        wantPet = true
    else
        -- UNIT_PET, PET_BAR_UPDATE: the pet came, went or filled its bar
        wantPet = true
    end
    Queue()
end

local function Apply()
    if events then events:UnregisterAllEvents() end
    if flusher then flusher:Hide() end
    local login = not booted
    booted = true
    wipe(learned)
    wantPlayer, wantPet, wantAll, firstScan = false, false, false, false
    if not F.Enabled() then
        wipe(pending.player)
        wipe(pending.pet)
        return
    end
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    events:RegisterEvent("LEARNED_SPELL_IN_SKILL_LINE")
    events:RegisterEvent("SPELLS_CHANGED")
    events:RegisterEvent("PET_BAR_UPDATE")
    events:RegisterUnitEvent("UNIT_PET", "player")
    events:RegisterUnitEvent("PLAYER_SPECIALIZATION_CHANGED", "player")
    if login then
        -- At login the spellbook is not ready yet: the SPELLS_CHANGED that follows reads it.
        firstScan = true
    else
        wantPlayer, wantPet = true, true
        Queue()
    end
end

-- Options-page entry points.
CUI._SpellUprank = {
    Get = F.Get,
    Cfg = F.Cfg,
    Apply = Apply,
}

F.Start(Apply)
