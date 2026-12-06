-- Player History: three remembered players (one grouped once, one tagged
-- Great Tank with a note, one grouped many times), the /chistory window's
-- rows and count, then searches by name, by a tag's name, by note text and
-- for nobody.
local CUI = rawget(_G, "CludesUI")
local PH = CUI._PlayerHistory
if not PH then
    OUT:write("== no Player History on this client\n")
    return
end
local cfg = PH.Cfg()
cfg.enabled = true
local now = time()
cfg.players = {
    ["Player-1-0000000A"] = { name = "Tamsin Vale", classFile = "MAGE", groups = 1, dungeons = 1, raids = 0, lastSeen = now - 120, sessions = {}, chats = {} },
    ["Player-1-0000000B"] = { name = "Brom Ashford", classFile = "WARRIOR", groups = 5, dungeons = 3, raids = 1, lastSeen = now - 7200, sessions = {}, chats = {} },
    ["Player-1-0000000C"] = { name = "Ilsa Fenwick", classFile = "PRIEST", groups = 2, dungeons = 0, raids = 2, lastSeen = now - 90000, sessions = {}, chats = {} },
}
cfg.notes = { ["Player-1-0000000B"] = { tag = "tank", text = "Kept aggro in Deadmines", at = now } }
PH.Apply()

local function Rows(label)
    local win = _G.CludesUIPlayerHistory
    local out = {}
    local function Walk(frame)
        for _, region in ipairs({ frame:GetRegions() }) do
            local text = region.GetText and region:IsShown() and region:GetText()
            if text and text ~= "" then out[#out + 1] = (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
        end
        for _, child in ipairs({ frame:GetChildren() }) do
            Walk(child)
        end
    end
    Walk(win)
    OUT:write("== " .. label .. ":\n")
    for _, line in ipairs(out) do
        OUT:write("   " .. line .. "\n")
    end
end

SlashCmdList.CUIHISTORY("")
Rows("all players")
local search
for _, child in ipairs({ _G.CludesUIPlayerHistory:GetChildren() }) do
    if child:GetObjectType() == "EditBox" then search = child end
end
for _, text in ipairs({ "tamsin", "tank", "deadmines", "nobody" }) do
    search:SetText(text)
    local handler = search:GetScript("OnTextChanged")
    if handler then handler(search, true) end
    Rows("search " .. text)
end
