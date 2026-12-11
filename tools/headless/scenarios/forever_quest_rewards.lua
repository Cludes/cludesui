-- Most Valuable Reward (CludesUIForeverEssentials_QuestRewards.lua, Forever):
-- three reward choices (2 gold sword, 50 silver cloak, 5 potions at 30 silver)
-- put the purse on the sword; a quest with a single choice gets no purse.
local CUI = rawget(_G, "CludesUI")
local QR = CUI and CUI._QuestRewards
if not QR then
    OUT:write("== no Most Valuable Reward on this client\n")
    return
end
local PRICES = { ["item:1"] = 20000, ["item:2"] = 5000, ["item:3"] = 3000 }
local TOTALS = { 1, 1, 5 }
-- A real function to hook (the fake client stands in with a non-function).
QuestInfo_Display = function() end
QuestInfoFrame = QuestInfoFrame or CreateFrame("Frame")
QuestInfoFrame.questLog = false
local rewards = CreateFrame("Frame", nil, UIParent)
rewards:Show()
rewards.RewardButtons = {}
for i = 1, 3 do
    local b = CreateFrame("Button", nil, rewards)
    b:SetID(i)
    b.type, b.objectType = "choice", "item"
    b:Show()
    rewards.RewardButtons[i] = b
end
QuestInfoFrame.rewardsFrame = rewards
GetQuestItemInfo = function(_, i) return "x", 0, TOTALS[i], 1, true, i end
GetQuestItemLink = function(_, i) return "item:" .. i end
C_Item.GetItemInfo = function(link) return "x", link, 2, 10, 10, "", "", 1, "", 0, PRICES[link] end

local function Purses(label)
    QuestInfo_Display()
    local on = {}
    for i, b in ipairs(rewards.RewardButtons) do
        for _, child in ipairs({ b:GetChildren() }) do
            for _, region in ipairs({ child:GetRegions() }) do
                if region:IsShown() then on[#on + 1] = tostring(i) end
            end
        end
    end
    OUT:write(("== %s: purse on %s\n"):format(label, #on > 0 and table.concat(on, ", ") or "none"))
end
QR.Cfg().enabled = true
QR.Apply()
Purses("three choices")
rewards.RewardButtons[2]:Hide()
rewards.RewardButtons[3]:Hide()
Purses("one choice")
