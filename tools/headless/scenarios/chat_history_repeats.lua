-- Chat History: the same words said twice stay two lines in the history,
-- while one line shown in several windows at once is stored once.
local observer
local CHAT = {
    DB = function() return { persistChatHistory = true, persistChatHistoryMaxLines = 100 } end,
    EngineSetTailObserver = function(fn) observer = fn end,
}
assert(loadfile("CludesUIChat/CludesUIChat_SessionHistory.lua"))("CludesUIChat", { ECHAT = CHAT })
HARNESS_FIRE_EVENT("PLAYER_ENTERING_WORLD", true, false)
HARNESS_ADVANCE(8)
OUT:write("== capture installed " .. tostring(observer ~= nil) .. "\n")
if not observer then return end
local function Line(window, text) observer(_G["ChatFrame" .. window], text, 1, 1, 1, 1, "CHAT_MSG_PARTY") end
local function Count() return #CludesUIChatScrollDB.sessionLog end
Line(1, "[Party] Anna: inv")
Line(3, "[Party] Anna: inv")
OUT:write("== one line in two windows: " .. Count() .. " stored\n")
HARNESS_ADVANCE(20)
Line(1, "[Party] Anna: inv")
Line(3, "[Party] Anna: inv")
OUT:write("== said again 20 s later: " .. Count() .. " stored\n")
