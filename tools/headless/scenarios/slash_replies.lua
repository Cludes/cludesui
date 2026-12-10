-- Slash command replies (TitleLine Core.lua, Tank Core.lua): runs the
-- toggles, a scale in and out of range, an unknown command, a pin with no
-- co-tank, unpin, and logs every chat line each prints.
local lines = {}
local realPrint = print
print = function(...) lines[#lines + 1] = table.concat({ ... }, " ") end
local function Run(list, label, msg)
    local before = #lines
    local fn = SlashCmdList[list]
    if not fn then OUT:write(label .. ": no command\n") return end
    local ok, err = pcall(fn, msg)
    if not ok then OUT:write(label .. ": ERR " .. tostring(err) .. "\n") end
    for i = before + 1, #lines do
        OUT:write(label .. ": " .. lines[i]:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "\n")
    end
end
Run("TITLELINE", "tl chat", "chat")
Run("TITLELINE", "tl chat again", "chat")
Run("TITLELINE", "tl scale ok", "scale 1.2")
Run("TITLELINE", "tl scale bad", "scale 9")
Run("TITLELINE", "tl alerts", "alerts")
Run("TITLELINE", "tl unknown", "bogus")
Run("TITLELINE", "tl debug", "debug")
Run("COTANKAURAS", "tank pin none", "pin")
Run("COTANKAURAS", "tank unpin", "unpin")
Run("COTANKAURAS", "tank unknown", "bogus")
print = realPrint
