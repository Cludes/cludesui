-- Group Finder expressions: a mistake is reported in the words that were typed,
-- and expressions that work keep working.
local CUI = rawget(_G, "CludesUI")
local mod = CUI._ModuleNS.CludesUIGroupFinder
if not (mod and mod.ExtraExprActive) then OUT:write("no group finder\n") return end
local function Upvalue(fn, name)
    for i = 1, 60 do
        local n, v = debug.getupvalue(fn, i)
        if n == name then return v end
        if not n then return nil end
    end
end
local Compile = Upvalue(Upvalue(mod.ExtraExprActive, "Current"), "Compile")
for _, text in ipairs({ "tank 2", "tank Healer", "dps >= 1 AND", "tank = = 2", "(tank", "tank )", "healer && && dps", "* 2", "bogus > 1", "tank 1.5" }) do
    local fn, err = Compile(text)
    OUT:write(("%s -> %s\n"):format(text, fn and "works" or tostring(err)))
end
local group = { tanks = 1, healers = 0, dps = 2, members = 3, score = 2600, hasBL = 1, hasBR = 0, voice = 0 }
for _, text in ipairs({ "tank == 1 and healer == 1", "5 - members >= 2", "hasBL or hasBR", "not hasBR", "!voice && score >= 2500", "-(dps) + 3 = 1" }) do
    OUT:write(("%s = %s\n"):format(text, tostring(Compile(text)(group))))
end
