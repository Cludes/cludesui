if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_ActionBarProfiles.lua  (WoW Forever only)
--  Action Bar Profiles: save every action bar slot (spells, items, macros,
--  equipment sets) and, if you like, your keybinds, under a name. Load it on
--  any character of the same class on your account. Out of combat only.
--
--  Loading puts back what the character can use: a spell rank it has not
--  learned goes on as the highest rank of that spell it knows (a profile from
--  a higher-level character); a spell it has no rank of, an item it does not
--  carry or a macro body it has none of are counted and skipped (a missing
--  macro is made, as a character macro). An empty slot in the profile empties
--  that slot.
-------------------------------------------------------------------------------
local _, module = ...

local MAX_SLOT = 180
local F = module.Feature("actionBarProfiles", { enabled = true, bindings = false })
local Get = F.Get

local function Say(textValue) CUI.Print("|cff4cc9f0Action Bars:|r " .. CUI.SentenceCase(textValue)) end
local function Plain(val, kind)
    if not (issecretvalue and issecretvalue(val)) and type(val) == (kind or "number") then return val end
end

local _, CLASS = UnitClass("player")

-- profiles[class][name] = { actions = { [slot] = {...} }, bindings = { {command, key1, key2}, ... } }
local function Profiles()
    local cfg = F.Cfg()
    cfg.profiles = cfg.profiles or {}
    cfg.profiles[CLASS] = cfg.profiles[CLASS] or {}
    return cfg.profiles[CLASS]
end

--- Profile names for this class, sorted.
function module.ActionProfileNames()
    local result = {}
    for name in pairs(Profiles()) do
        result[#result + 1] = name
    end
    table.sort(result)
    return result
end

local function ReadSlot(slot)
    local kind, ident, sub = GetActionInfo(slot)
    if not kind then return nil end
    local row = { kind = kind, id = Plain(ident), sub = sub }
    if kind == "macro" and row.id then
        local name, iconTex, body = GetMacroInfo(row.id)
        row.name, row.icon, row.body = name, iconTex, body
    elseif kind == "equipmentset" then
        row.name = ident
    end
    return row
end

function module.SaveActionProfile(name)
    name = (name or ""):match("^%s*(.-)%s*$")
    if name == "" then return Say(CUI.L("give the profile a name.")) end
    local p = { actions = {}, saved = time() }
    for slot = 1, MAX_SLOT do
        p.actions[slot] = ReadSlot(slot)
    end
    if Get("bindings") then
        p.bindings = {}
        for index = 1, GetNumBindings() do
            local command, _, key1, key2 = GetBinding(index)
            if command and (key1 or key2) then p.bindings[#p.bindings + 1] = { command, key1, key2 } end
        end
    end
    Profiles()[name] = p
    Say(("saved %s."):format(name))
end

function module.DeleteActionProfile(name)
    if Profiles()[name] then
        Profiles()[name] = nil
        Say("deleted " .. name .. ".")
    end
end

-- A saved spell this character can cast: the saved rank when it knows it,
-- else its highest known rank of the same spell (nil when it has none).
local function KnownSpell(spellId, topRanks)
    if C_SpellBook.IsSpellKnown(spellId) then return spellId end
    local name = C_Spell.GetSpellName and C_Spell.GetSpellName(spellId)
    return name and topRanks and topRanks[name] or nil
end

-- Puts one saved row on the cursor; true when something is on it.
local function Pickup(row, topRanks)
    ClearCursor()
    if row.kind == "spell" and row.id then
        local spellId = KnownSpell(row.id, topRanks)
        if not spellId then return false end
        C_Spell.PickupSpell(spellId)
    elseif row.kind == "item" and row.id then
        if (C_Item.GetItemCount(row.id) or 0) == 0 and not C_Item.IsEquippedItem(row.id) then return false end
        C_Item.PickupItem(row.id)
    elseif row.kind == "macro" and row.name then
        local index = GetMacroIndexByName(row.name)
        if (not index or index == 0) and row.body then
            local success, made =
                pcall(CreateMacro, row.name, row.icon or "INV_Misc_QuestionMark", row.body, true)
            index = success and made or 0
        end
        if not index or index == 0 then return false end
        PickupMacro(index)
    elseif row.kind == "equipmentset" and row.name then
        local ident = C_EquipmentSet.GetEquipmentSetID(row.name)
        if not ident then return false end
        C_EquipmentSet.PickupEquipmentSet(ident)
    else
        return false
    end
    return GetCursorInfo() ~= nil
end

function module.LoadActionProfile(name)
    local p = Profiles()[name]
    if not p then return Say("there is no profile called " .. tostring(name) .. ".") end
    if InCombatLockdown() then return Say(CUI.L("action bars cannot change in combat.")) end
    local placed, skipped = 0, 0
    -- Copied: the shared table is read again by the uprank check.
    local topRanks = module.PlayerTopRanks and CopyTable(module.PlayerTopRanks()) or nil
    for slot = 1, MAX_SLOT do
        local row = p.actions[slot]
        local current = ReadSlot(slot)
        local wantId = row and row.kind == "spell" and row.id and KnownSpell(row.id, topRanks) or (row and row.id)
        if not row then
            if current then
                PickupAction(slot)
                ClearCursor()
            end
        elseif
            not (current and current.kind == row.kind and current.id == wantId and current.name == row.name)
        then
            if Pickup(row, topRanks) then
                PlaceAction(slot)
                placed = placed + 1
            else
                skipped = skipped + 1
            end
            ClearCursor()
        end
    end
    if p.bindings and Get("bindings") then
        for index = 1, GetNumBindings() do
            local _, _, key1, key2 = GetBinding(index)
            if key1 then SetBinding(key1) end
            if key2 then SetBinding(key2) end
        end
        for _, bind in ipairs(p.bindings) do
            if bind[2] then SetBinding(bind[2], bind[1]) end
            if bind[3] then SetBinding(bind[3], bind[1]) end
        end
        SaveBindings(GetCurrentBindingSet())
    end
    Say(
        ("loaded %s: %d slot%s changed%s."):format(
            name,
            placed,
            placed == 1 and "" or "s",
            skipped > 0 and (", " .. skipped .. " skipped (not learned or not carried)") or ""
        )
    )
end

CUI._ActionBarProfiles = {
    Get = Get,
    Cfg = F.Cfg,
    Names = module.ActionProfileNames,
    Save = module.SaveActionProfile,
    Load = module.LoadActionProfile,
    Delete = module.DeleteActionProfile,
}

SLASH_CUIABPROFILE1 = "/cbars"
SlashCmdList.CUIABPROFILE = function(message)
    local cmd, rest = (message or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    if cmd == "save" then
        module.SaveActionProfile(rest)
    elseif cmd == "load" then
        module.LoadActionProfile(rest)
    elseif cmd == "delete" then
        module.DeleteActionProfile(rest)
    else
        local nameList = module.ActionProfileNames()
        Say(
            "/cbars save <name>, /cbars load <name>, /cbars delete <name>. Saved for your class: "
                .. (#nameList > 0 and table.concat(nameList, ", ") or "none")
                .. "."
        )
    end
end
