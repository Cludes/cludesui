if CUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (CludesUI_ClientGate.lua)
local CUI = CludesUI
if not (CUI and CUI.IS_FOREVER) then return end
-------------------------------------------------------------------------------
--  CludesUIForeverEssentials_Professions.lua  (WoW Forever only)
--  Professions (/cprof): a page for each of your professions with
--    Next rank      the rank your skill is ready for, and where to get it
--                   (a trainer and its cost, a book and who sells it, or the
--                   quest and its giver), nearest first.
--    Skill-ups      the recipes you know that still give skill, colored as
--                   the game colors them: orange, yellow, green.
--    Recipe Finder  every recipe you have not learned, the skill it needs,
--                   and where it comes from: the trainer and its cost, the
--                   vendors that sell it, the mobs that drop it with their
--                   odds, or the quest that gives it.
--  Rank Alert: a chat line once when a profession is ready for its next rank.
--  What you know is read from the profession window when it opens (and
--  the spellbook), kept per character. Click a row to link the nearest
--  NPC's map pin in chat. Data: CludesUIForeverEssentials_RecipeData.lua.
-------------------------------------------------------------------------------
local _, module = ...

local F =
    module.Feature("professions", {
        enabled = false,
        rankAlert = true,
        showLater = true,
        craftWindow = true,
        skillUpChances = true,
        skillThresholds = true,
        sortSkillUps = false,
        altProfessions = true,
        craftOrders = true,
        skillUpPlan = true,
        craftProfit = true,
        disenchant = true,
        disenchantTooltip = true,
        tradeEnchants = true,
    })
local Get, On = F.Get, F.Enabled

local NPC_ID, NPC_NAME, NPC_FACTION, NPC_MAP, NPC_X, NPC_Y, NPC_PRICE = 1, 2, 3, 4, 5, 6, 7
local RANK_LEVEL = { [150] = 10, [225] = 20, [300] = 35 }
local RANK_TITLE = { [150] = "Journeyman", [225] = "Expert", [300] = "Artisan" }
local GATHERING = { [182] = "Herbalism Trainer", [393] = "Skinning Trainer" }
local MINING = 186
local ACCENT, MUTED, GOLD = CUI.Kit.SyncAccent({}), { 0.6, 0.65, 0.7 }, { 1, 0.82, 0 }
local ORANGE, YELLOW, GREEN, GREY = { 1, 0.5, 0.25 }, { 1, 1, 0 }, { 0.25, 0.75, 0.25 }, { 0.5, 0.5, 0.5 }
local function Grey(text) return "|cff9aa6b2" .. text .. "|r" end
local function Print(message) CUI.Print("|cff4cc9f0Professions:|r " .. CUI.SentenceCase(message)) end

local RD
local function RecipeData()
    if not RD then
        RD = module.RecipeData()
        module.RecipeData = nil
    end
    return RD
end

local function Faction() return UnitFactionGroup("player") == "Horde" and "H" or "A" end
local function ForMe(fac) return fac == "-" or (fac or ""):find(Faction(), 1, true) ~= nil end
local function Money(copper)
    if not copper or copper <= 0 then return "free" end
    return C_CurrencyInfo.GetCoinTextureString(copper, 12)
end
local function ZoneName(map)
    local details = map and map > 0 and C_Map.GetMapInfo(map)
    return details and details.name or "?"
end
local function AreaName(areaID) return areaID and C_Map.GetAreaInfo(areaID) or "?" end
local function ItemName(itemID, fallback)
    local name = itemID and C_Item.GetItemNameByID(itemID)
    if name then return name end
    if itemID then C_Item.RequestLoadItemDataByID(itemID) end
    return fallback or "its recipe"
end

local function CharacterStore(key)
    local conf = F.Cfg()
    conf[key] = conf[key] or {}
    local char = (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
    conf[key][char] = conf[key][char] or {}
    return conf[key][char]
end

-------------------------------------------------------------------------------
--  What you know: read from the profession window, kept per character
-------------------------------------------------------------------------------
local function Learned(spell)
    if CharacterStore("known")[spell] then return true end
    return C_SpellBook.IsSpellKnown(spell)
end

local function ReadTradeSkill()
    if not (C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs) then return end
    if C_TradeSkillUI.IsTradeSkillLinked and C_TradeSkillUI.IsTradeSkillLinked() then return end
    if C_TradeSkillUI.IsTradeSkillGuild and C_TradeSkillUI.IsTradeSkillGuild() then return end
    if C_TradeSkillUI.IsNPCCrafting and C_TradeSkillUI.IsNPCCrafting() then return end
    local known = CharacterStore("known")
    for _, recipeID in ipairs(C_TradeSkillUI.GetAllRecipeIDs() or {}) do
        local details = C_TradeSkillUI.GetRecipeInfo(recipeID)
        if details and details.learned then known[recipeID] = true end
    end
end

-- A trainer's own skill and cost for a recipe beat the data's (Forever moved some).
local function ScanTrainerList()
    if not (IsTradeskillTrainer and IsTradeskillTrainer()) then return end
    local byName, lineOf = {}, {}
    for line, data in pairs(RecipeData()) do
        lineOf[C_Spell.GetSpellName(data.skillSpell) or ""] = line
        for _, recipe in ipairs(data.recipes) do
            local name = C_Spell.GetSpellName(recipe.spell)
            if name then
                byName[name] = byName[name] or {}
                byName[name][#byName[name] + 1] = { r = recipe, line = line }
            end
        end
    end
    local overrides = F.Cfg()
    overrides.trainer = overrides.trainer or {}
    for idx = 1, GetNumTrainerServices() do
        local name, _, category = GetTrainerServiceInfo(idx)
        local skillName, rank = GetTrainerServiceSkillReq(idx)
        if name and category ~= "header" and rank and byName[name] then
            local line = lineOf[skillName or ""]
            for _, m in ipairs(byName[name]) do
                if not line or m.line == line then
                    overrides.trainer[m.r.spell] = { rank, GetTrainerServiceCost(idx) }
                end
            end
        end
    end
end

local function Skill(recipe)
    local o = F.Read().trainer and F.Read().trainer[recipe.spell]
    return o and o[1] or recipe.skill
end
local function Cost(recipe)
    local o = F.Read().trainer and F.Read().trainer[recipe.spell]
    return o and o[2] or recipe.cost
end

-------------------------------------------------------------------------------
--  Where things are: nearest first
-------------------------------------------------------------------------------
local function WorldPos(map, posX, posY)
    local ok, cont, place = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(posX, posY))
    if ok and cont and place then return cont, place end
end

local function Nearest(npcs, num)
    local map = C_Map.GetBestMapForUnit("player")
    local here = map and C_Map.GetPlayerMapPosition(map, "player")
    local cont, place
    if here and not (issecretvalue and issecretvalue(here)) then
        cont, place = WorldPos(map, here:GetXY())
    end
    local result = {}
    for _, npc in ipairs(npcs or {}) do
        if ForMe(npc[NPC_FACTION]) then
            local dist = math.huge
            if cont and npc[NPC_MAP] > 0 then
                local c, p = WorldPos(npc[NPC_MAP], npc[NPC_X] / 100, npc[NPC_Y] / 100)
                if c == cont then
                    local x1, y1 = place:GetXY()
                    local x2, y2 = p:GetXY()
                    dist = (x1 - x2) ^ 2 + (y1 - y2) ^ 2
                end
            end
            result[#result + 1] = { npc = npc, dist = dist }
        end
    end
    table.sort(result, function(a, b)
        if a.dist ~= b.dist then return a.dist < b.dist end
        return a.npc[NPC_NAME] < b.npc[NPC_NAME]
    end)
    local picked = {}
    for idx = 1, math.min(num or #result, #result) do
        picked[idx] = result[idx].npc
    end
    return picked
end

local function LinkNpc(npc)
    if npc and npc[NPC_MAP] and npc[NPC_MAP] > 0 and module.DiscoveryLink then
        module.DiscoveryLink(npc[NPC_NAME], npc[NPC_MAP], npc[NPC_X], npc[NPC_Y])
    elseif npc then
        Print(npc[NPC_NAME] .. (npc[NPC_MAP] and npc[NPC_MAP] > 0 and (", " .. ZoneName(npc[NPC_MAP])) or ""))
    end
end

local function NpcText(npc, extra)
    return ("%s - %s %.1f, %.1f%s"):format(
        npc[NPC_NAME],
        ZoneName(npc[NPC_MAP]),
        npc[NPC_X],
        npc[NPC_Y],
        extra or ""
    )
end

local function Rows(indices, data)
    if not indices or type(indices[1]) ~= "number" then return indices or {} end
    local list = {}
    for idx, index in ipairs(indices) do
        list[idx] = data.trainers[index]
    end
    return list
end

-------------------------------------------------------------------------------
--  Ranks, and gathering professions' trainers from the town map
-------------------------------------------------------------------------------
local gathered = {}
local function ProfData(line)
    local all = RecipeData()
    if all[line] then return all[line] end
    local title, mining = GATHERING[line], all[MINING]
    if not (title and mining and module.TownNPCList) then return end
    if not gathered[line] then
        local trainers = {}
        for map, npcs in pairs(module.TownNPCList()) do
            for _, entry in ipairs(npcs) do
                if entry[3] == "profession" and entry[5] == title then
                    trainers[#trainers + 1] = { entry[8] or 0, entry[4], entry[7] or "AH", map, entry[1], entry[2] }
                end
            end
        end
        local ranks = {}
        for idx, rank in ipairs(mining.ranks) do
            ranks[idx] = { cap = rank.cap, skill = rank.skill, cost = rank.cost }
        end
        gathered[line] = { trainers = trainers, ranks = ranks, recipes = {} }
    end
    return gathered[line]
end

local function NextRank(data, max)
    for _, rank in ipairs(data.ranks or {}) do
        if rank.cap > max then return rank end
    end
end

local function RankName(rank, prof)
    if rank.name then return rank.name end
    if RANK_TITLE[rank.cap] then return RANK_TITLE[rank.cap] .. " " .. prof end
    return CUI.Lf("the next rank of %s (cap %d)", prof, rank.cap)
end

-- How to get a rank: a line of text and the nearest NPC for it.
local function RankWhere(data, rank)
    if rank.item then
        local npc = Nearest(rank.vendors, 1)[1]
        return npc,
            CUI.Lf("Buy and read %s (%s)", ItemName(rank.item, "its book"), Money(npc and npc[NPC_PRICE]))
    elseif rank.quest then
        local questID = rank.quest[Faction()]
        local title = questID and C_QuestLog.GetTitleForQuestID(questID) or rank.questName or "its quest"
        return Nearest(rank.teachers, 1)[1], CUI.Lf("Do the quest %s", title)
    end
    return Nearest(rank.t and Rows(rank.t, data) or data.trainers, 1)[1],
        CUI.Lf("Train it for %s", Money(rank.cost))
end

local function RankReady(line, skill, max, prof)
    local data = ProfData(line)
    local rank = data and (max or 0) > 0 and NextRank(data, max)
    if not rank or (skill or 0) < rank.skill then return end
    if UnitLevel("player") < (rank.level or RANK_LEVEL[rank.cap] or 0) then return end
    local npc, how = RankWhere(data, rank)
    return { rankName = RankName(rank, prof or ""), how = how, npc = npc, cap = rank.cap }
end

local function Professions()
    local entries = {}
    for _, index in pairs({ GetProfessions() }) do
        if index then
            local name, iconTex, skill, max, _, _, line = GetProfessionInfo(index)
            if name and line then
                entries[#entries + 1] =
                    { name = name, icon = iconTex, skill = skill or 0, max = max or 0, line = line }
            end
        end
    end
    table.sort(entries, function(a, b) return a.name < b.name end)
    return entries
end

local function CheckRanks(force)
    local announced = CharacterStore("rankAlerted")
    local any = false
    for _, p in ipairs(Professions()) do
        local a = RankReady(p.line, p.skill, p.max, p.name)
        if a and (force or announced[p.line] ~= a.cap) then
            announced[p.line] = a.cap
            Print(
                CUI.Lf("%s is ready for |cff4cc9f0%s|r. %s%s. Type /cprof to see where.", 
                    p.name,
                    a.rankName,
                    a.how,
                    a.npc and (" from " .. a.npc[NPC_NAME]) or ""
                )
            )
            any = true
        end
    end
    if any then
        pcall(PlaySound, SOUNDKIT.IG_QUEST_LIST_OPEN)
    elseif force then
        Print(CUI.L("no profession is ready for its next rank yet."))
    end
end

-------------------------------------------------------------------------------
--  A recipe's source, as tooltip lines and its nearest NPC
-------------------------------------------------------------------------------
local SOURCE_TAG = {
    trainer = "Trainer",
    teacher = "Trainer",
    vendor = "Vendor",
    drop = "Drop",
    quest = "Quest",
    unknown = "?",
}

local function Describe(recipe, data, tooltip)
    local function Line(text, c)
        tooltip:AddLine(text, (c or MUTED)[1], (c or MUTED)[2], (c or MUTED)[3], true)
    end
    local npc
    if recipe.source == "trainer" then
        Line(
            CUI.Lf("Trainer: %s.%s", 
                Money(Cost(recipe)),
                recipe.quest and (" Also a reward from the quest " .. recipe.quest .. ".") or ""
            ),
            { 1, 1, 1 }
        )
        local entries = Nearest(recipe.t and Rows(recipe.t, data) or data.trainers, 3)
        npc = entries[1]
        for _, npc2 in ipairs(entries) do
            Line(NpcText(npc2))
        end
    elseif recipe.source == "teacher" then
        Line(CUI.L("Taught for free by the Artisan doctor:"), { 1, 1, 1 })
        for _, rank in ipairs(data.ranks) do
            if rank.teachers then
                local npc2 = Nearest(rank.teachers, 1)[1]
                if npc2 then
                    npc = npc or npc2
                    Line(NpcText(npc2))
                end
            end
        end
    elseif recipe.source == "vendor" then
        local sellers = Nearest(recipe.vendors)
        local unplaced = {}
        for _, s in ipairs(recipe.sellers or {}) do
            if ForMe(s[2]) then unplaced[#unplaced + 1] = s end
        end
        if #sellers == 0 and #unplaced == 0 then
            Line(
                ItemName(recipe.recipe, "Recipe")
                    .. ": only the other faction sells it; try the Auction House.",
                { 1, 1, 1 }
            )
        else
            local price = sellers[1] and sellers[1][NPC_PRICE] or unplaced[1] and unplaced[1][4]
            Line(
                CUI.Lf("%s, sold for %s%s by:", 
                    ItemName(recipe.recipe, "Recipe"),
                    Money(price),
                    recipe.rep and (" (needs " .. recipe.rep .. ")") or ""
                ),
                { 1, 1, 1 }
            )
            npc = sellers[1]
            for idx = 1, math.min(3, #sellers) do
                Line(NpcText(sellers[idx]))
            end
            for _, s in ipairs(unplaced) do
                Line(("%s - %s"):format(s[1], AreaName(s[3])))
            end
        end
    elseif recipe.source == "drop" and recipe.bosses then
        Line(ItemName(recipe.recipe, "Recipe") .. " drops from:", { 1, 1, 1 })
        for _, b in ipairs(recipe.bosses) do
            Line(("%s - %s"):format(b[1], b[2] and AreaName(b[2]) or "?"))
        end
    elseif recipe.source == "drop" and recipe.world then
        Line(
            CUI.Lf("%s: a world drop%s. Also try the Auction House.", 
                ItemName(recipe.recipe, "Recipe"),
                recipe.world > 1 and (", from mobs around level " .. recipe.world) or ""
            ),
            { 1, 1, 1 }
        )
    elseif recipe.source == "drop" then
        local extra = {}
        if recipe.chests then extra[#extra + 1] = "chests and lockboxes" end
        if recipe.fished then extra[#extra + 1] = "fishing" end
        if recipe.pickpocket then extra[#extra + 1] = "pickpocketing" end
        local kinds = #extra > 0 and table.concat(extra, ", ") or nil
        local from = (recipe.mobs or 0) > 0
                and (CUI.Lf("a world drop from %d kinds of mob", recipe.mobs) .. (kinds and (", " .. kinds) or ""))
            or (kinds and ("found through " .. kinds) or "found")
        Line(
            ("%s: %s.%s"):format(
                ItemName(recipe.recipe, "Recipe"),
                from,
                #(recipe.drops or {}) > 0 and " Best odds:" or ""
            ),
            { 1, 1, 1 }
        )
        for _, drop in ipairs(recipe.drops or {}) do
            local level = drop[3] == drop[4] and tostring(drop[3])
                or (drop[3] .. "-" .. drop[4])
            Line(("%s (%s) - %s, %.1f%%"):format(drop[1], level, AreaName(drop[2]), drop[5]))
        end
    elseif recipe.source == "quest" then
        local mine = {}
        for _, q in ipairs(recipe.quests or {}) do
            if ForMe(q.side or "AH") then mine[#mine + 1] = q end
        end
        if #mine == 0 then
            Line(
                ItemName(recipe.recipe, "Recipe")
                    .. ": a quest reward for the other faction; try the Auction House.",
                { 1, 1, 1 }
            )
        else
            local nameList = {}
            for idx, q in ipairs(mine) do
                nameList[idx] = (q.id and C_QuestLog.GetTitleForQuestID(q.id)) or q.name or "?"
            end
            Line(
                ItemName(recipe.recipe, "Recipe")
                    .. ": a reward from the quest "
                    .. table.concat(nameList, " or ")
                    .. ".",
                { 1, 1, 1 }
            )
            for _, q in ipairs(mine) do
                if q.npc then
                    npc = npc or q.npc
                    Line(NpcText(q.npc, "  (quest giver)"))
                end
            end
        end
    else
        Line(
            ItemName(recipe.recipe, "Recipe")
                .. ": where it comes from is not recorded yet; try the Auction House.",
            { 1, 1, 1 }
        )
    end
    return npc
end

local function NearestFor(recipe, data)
    local sink = setmetatable({}, {
        __index = function()
            return function() end
        end,
    })
    return Describe(recipe, data, sink)
end

-------------------------------------------------------------------------------
--  Window
-------------------------------------------------------------------------------
local WIN_W, WIN_H = 600, 520
local window, contentFrame, rows, tabButtons = nil, nil, nil, {}
local currentLine

local function Color(recipe, skill)
    local yellow, grey = recipe.yellow or recipe.skill, recipe.grey or (recipe.skill + 40)
    local green = math.floor((yellow + grey) / 2)
    if skill < yellow then return ORANGE, "orange" end
    if skill < green then return YELLOW, "yellow" end
    if skill < grey then return GREEN, "green" end
    return GREY, "grey"
end

local function RecipeNameOf(recipe)
    return C_Spell.GetSpellName(recipe.spell) or ItemName(recipe.item, CUI.Lf("recipe %d", recipe.spell))
end

local function RecipeIconOf(recipe)
    return (recipe.item and C_Item.GetItemIconByID(recipe.item))
        or C_Spell.GetSpellTexture(recipe.spell)
        or 134400
end

local function DrawList()
    if not (window and window:IsShown()) then return end
    CUI.Kit.SyncAccent(ACCENT)
    rows:Reset()
    local profs = Professions()
    local posX = 0
    for idx, p in ipairs(profs) do
        local tab = tabButtons[idx]
        if not tab then
            tab = CUI.Kit.Button(window.tabBar, "", 90, 22, nil, { key = "essentials" })
            tab:SetHeight(22)
            tabButtons[idx] = tab
        end
        tab:SetText(p.name)
        tab:SetWidth(math.max(80, tab:GetTextWidth() + 24))
        tab:ClearAllPoints()
        tab:SetPoint("LEFT", window.tabBar, "LEFT", posX, 0)
        tab:SetScript("OnClick", function()
            currentLine = p.line
            DrawList()
        end)
        tab:Show()
        posX = posX + tab:GetWidth() + 4
    end
    for idx = #profs + 1, #tabButtons do
        tabButtons[idx]:Hide()
    end
    local prof
    for _, p in ipairs(profs) do
        if p.line == currentLine then prof = p end
    end
    prof = prof or profs[1]
    for idx, p in ipairs(profs) do
        if p == prof then
            tabButtons[idx]:SetActive(true)
        else
            tabButtons[idx]:SetActive(false)
        end
    end
    if not prof then
        rows:Line(CUI.L("You have no professions yet."), { colour = MUTED })
        contentFrame:SetHeight(rows:Height() + 10)
        return
    end
    currentLine = prof.line
    local data = ProfData(prof.line)
    rows:Line(
        ("%s  %s"):format(prof.name, Grey(("%d / %d"):format(prof.skill, prof.max))),
        { size = 16, colour = ACCENT, icon = prof.icon }
    )
    if not data then
        rows:Line(CUI.L("No recipe data for this profession."), { colour = MUTED })
        contentFrame:SetHeight(rows:Height() + 10)
        return
    end
    -- Next rank.
    local rank = NextRank(data, prof.max)
    if rank then
        local npc, how = RankWhere(data, rank)
        local ready = prof.skill >= rank.skill
            and UnitLevel("player") >= (rank.level or RANK_LEVEL[rank.cap] or 0)
        rows:Gap(4)
        rows:Line(CUI.Lf("Next rank: %s", RankName(rank, prof.name)), {
            size = 13,
            colour = GOLD,
            right = ready and "Ready" or CUI.Lf("At skill %d", rank.skill),
            rightColour = ready and { 0.38, 0.85, 0.5 } or MUTED,
        })
        rows:Line(how .. (npc and (Grey("\n" .. NpcText(npc))) or ""), {
            indent = 14,
            onClick = npc and function() LinkNpc(npc) end,
            tip = npc and function(tooltip)
                tooltip:SetText(npc[NPC_NAME], 1, 1, 1)
                tooltip:AddLine(CUI.L("Click to link its map pin in chat."), unpack(MUTED))
            end,
        })
    end
    -- Skill-ups from what you know.
    local ups = {}
    for _, recipe in ipairs(data.recipes) do
        if Learned(recipe.spell) and prof.skill < (recipe.grey or 0) and prof.skill < prof.max then
            ups[#ups + 1] = recipe
        end
    end
    table.sort(ups, function(a, b) return (a.grey or 0) < (b.grey or 0) end)
    if #ups > 0 then
        rows:Gap(6)
        rows:Line(CUI.L("Skill-ups"), { size = 13, colour = GOLD })
        for _, recipe in ipairs(ups) do
            local c = Color(recipe, prof.skill)
            rows:Line(RecipeNameOf(recipe), {
                icon = RecipeIconOf(recipe),
                colour = c,
                right = ("%d / %d / %d"):format(
                    recipe.yellow or recipe.skill,
                    math.floor(((recipe.yellow or recipe.skill) + (recipe.grey or 0)) / 2),
                    recipe.grey or 0
                ),
                tip = function(tooltip)
                    if recipe.item then
                        tooltip:SetItemByID(recipe.item)
                    else
                        tooltip:SetSpellByID(recipe.spell)
                    end
                    tooltip:AddLine(
                        CUI.Lf("Yellow at %d, green at %d, gray at %d.", 
                            recipe.yellow or recipe.skill,
                            math.floor(((recipe.yellow or recipe.skill) + (recipe.grey or 0)) / 2),
                            recipe.grey or 0
                        ),
                        unpack(ACCENT)
                    )
                end,
            })
        end
    end
    -- Recipe Finder.
    local canLearn, later = {}, {}
    for _, recipe in ipairs(data.recipes) do
        if not Learned(recipe.spell) then
            if prof.skill >= Skill(recipe) then
                canLearn[#canLearn + 1] = recipe
            elseif Get("showLater") then
                later[#later + 1] = recipe
            end
        end
    end
    local function BySkill(a, b)
        if Skill(a) ~= Skill(b) then return Skill(a) < Skill(b) end
        return a.spell < b.spell
    end
    table.sort(canLearn, BySkill)
    table.sort(later, BySkill)
    local function FinderRow(recipe, ready)
        local tag = SOURCE_TAG[recipe.source] or "?"
        rows:Line(
            RecipeNameOf(recipe)
                .. "\n"
                .. Grey(tag .. (recipe.source == "trainer" and (" " .. Money(Cost(recipe))) or "")),
            {
                icon = RecipeIconOf(recipe),
                colour = ready and { 0.38, 0.85, 0.5 }
                    or (prof.max < Skill(recipe) and { 1, 0.5, 0.25 } or { 1, 1, 1 }),
                right = ("%d"):format(Skill(recipe)),
                tip = function(tooltip)
                    tooltip:SetText(RecipeNameOf(recipe), 1, 1, 1)
                    tooltip:AddLine(
                        CUI.Lf("Requires %s %d (you: %d/%d)", prof.name, Skill(recipe), prof.skill, prof.max),
                        unpack(GOLD)
                    )
                    if recipe.yellow and recipe.grey then
                        tooltip:AddLine(
                            CUI.Lf("Yellow at %d, green at %d, gray at %d.", 
                                recipe.yellow,
                                math.floor((recipe.yellow + recipe.grey) / 2),
                                recipe.grey
                            ),
                            unpack(ACCENT)
                        )
                    end
                    Describe(recipe, data, tooltip)
                    tooltip:AddLine(CUI.L("Click to link the nearest one's map pin in chat."), unpack(MUTED))
                end,
                onClick = function()
                    local npc = NearestFor(recipe, data)
                    if npc then LinkNpc(npc) end
                end,
            }
        )
    end
    if #canLearn > 0 then
        rows:Gap(6)
        rows:Line(CUI.Lf("You can learn now  %s", Grey(#canLearn)), { size = 13, colour = GOLD })
        for _, recipe in ipairs(canLearn) do
            FinderRow(recipe, true)
        end
    end
    if #later > 0 then
        rows:Gap(6)
        rows:Line(CUI.Lf("Later  %s", Grey(#later)), { size = 13, colour = GOLD })
        for _, recipe in ipairs(later) do
            FinderRow(recipe, false)
        end
    end
    if #canLearn == 0 and #later == 0 and #data.recipes > 0 then
        rows:Gap(6)
        rows:Line(CUI.L("You know every recipe the data has for this profession."), { colour = MUTED })
    end
    contentFrame:SetHeight(rows:Height() + 10)
end

local function BuildTrainerWindow()
    window = CreateFrame("Frame", "CludesUIProfessions", UIParent)
    window:SetSize(WIN_W, WIN_H)
    window:SetPoint("CENTER", 0, 30)
    CUI.Kit.Panel(window, 0.96)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:SetFrameStrata("HIGH")
    window:SetClampedToScreen(true)
    CUI.Kit.Header(window, CUI.L("Professions"), function() window:Hide() end, { key = "essentials" })
    window.tabBar = CreateFrame("Frame", nil, window)
    window.tabBar:SetPoint("TOPLEFT", 10, -32)
    window.tabBar:SetSize(WIN_W - 20, 22)
    local scroll = (CUI.Kit.Scroll(window))
    scroll:SetPoint("TOPLEFT", 10, -60)
    scroll:SetPoint("BOTTOMRIGHT", -30, 10)
    contentFrame = CreateFrame("Frame", nil, scroll)
    contentFrame:SetSize(WIN_W - 44, 10)
    scroll:SetScrollChild(contentFrame)
    rows = module.DiscoveryRows(contentFrame)
    window:Hide()
    tinsert(UISpecialFrames, "CludesUIProfessions")
end

local function ShowWindow(line)
    if not window then BuildTrainerWindow() end
    if line then currentLine = line end
    window:Show()
    DrawList()
end

-------------------------------------------------------------------------------
--  Events and apply
-------------------------------------------------------------------------------
local queued
local eventFrame = CreateFrame("Frame")
eventFrame:SetScript("OnEvent", function(_, evt)
    if evt == "TRADE_SKILL_SHOW" or evt == "TRADE_SKILL_LIST_UPDATE" or evt == "NEW_RECIPE_LEARNED" then
        ReadTradeSkill()
    elseif evt == "TRAINER_SHOW" or evt == "TRAINER_UPDATE" then
        C_Timer.After(0.2, ScanTrainerList)
    end
    if queued then return end
    queued = true
    C_Timer.After(1, function()
        queued = false
        if Get("rankAlert") and On() then CheckRanks(false) end
        DrawList()
    end)
end)

local function Apply()
    eventFrame:UnregisterAllEvents()
    if CUI._RecipeWindow then CUI._RecipeWindow.Apply() end
    if CUI._Disenchant then CUI._Disenchant.Apply() end
    if CUI._TradeEnchants then CUI._TradeEnchants.Apply() end
    if not On() then
        if window then window:Hide() end
        return
    end
    for _, event in ipairs({
        "SKILL_LINES_CHANGED",
        "PLAYER_LEVEL_UP",
        "TRADE_SKILL_SHOW",
        "TRADE_SKILL_LIST_UPDATE",
        "NEW_RECIPE_LEARNED",
        "TRAINER_SHOW",
        "TRAINER_UPDATE",
        "LEARNED_SPELL_IN_TAB",
    }) do
        pcall(eventFrame.RegisterEvent, eventFrame, event)
    end
    if Get("rankAlert") then
        C_Timer.After(5, function()
            if On() then CheckRanks(false) end
        end)
    end
end

SLASH_CUIPROF1 = "/cprof"
SlashCmdList.CUIPROF = function(message)
    if not On() then
        Print(CUI.L("turn on Professions in CludesUI Forever Tools first."))
        return
    end
    if (message or ""):lower():find("rank") then return CheckRanks(true) end
    if window and window:IsShown() then
        window:Hide()
    else
        ShowWindow()
    end
end

CUI._Professions = {
    Get = Get,
    Cfg = F.Cfg,
    Apply = Apply,
    Open = function() ShowWindow() end,
    CheckRanks = function() CheckRanks(true) end,
}

-- What the recipe window (CludesUIForeverEssentials_CraftWindow.lua) shares with /cprof.
module.Prof = {
    F = F,
    RecipeData = RecipeData,
    ProfData = ProfData,
    Learned = Learned,
    Skill = Skill,
    Cost = Cost,
    Describe = Describe,
    NearestFor = NearestFor,
    LinkNpc = LinkNpc,
    NpcText = NpcText,
    RankReady = RankReady,
    CharStore = CharacterStore,
    Money = Money,
    SOURCE_TAG = SOURCE_TAG,
}

F.Start(Apply)
