local _, ns = ...
local Skin = ns.Skin
local bank = ns.bank

local FOOT_H = 30

-- The character bank's containers: WoW Forever numbers them as bank tabs, the base bank and its bag slots;
-- an older client has the bank itself and its bag slots.
function ns.bankBags()
    local out, idx = {}, Enum and Enum.BagIndex
    if not idx then return out end
    for i = 1, 9 do
        local id = idx["CharacterBankTab_" .. i]
        if id then out[#out + 1] = id end
    end
    if #out == 0 then
        if idx.Bank then out[#out + 1] = idx.Bank end
        for i = 1, 7 do
            local id = idx["BankBag_" .. i]
            if id then out[#out + 1] = id end
        end
    end
    return out
end

local function say(msg) print("|cff66ccffGoing for a Song:|r " .. msg) end

local function sortBank()
    if InCombatLockdown() then return say("the bank cannot be sorted in combat.") end
    if GetCursorInfo and GetCursorInfo() then return say("put down the item on your cursor first.") end
    local C = C_Container
    if C.SortBank and Enum.BankType then C.SortBank(Enum.BankType.Character)
    elseif C.SortBankBags then C.SortBankBags()
    else say("this client has no bank sort.") end
end

function ns.buildBankBar(top, search, w)
    local right = search
    local function place(b)
        b:SetPoint("RIGHT", right, "LEFT", -10, 0)
        right = b
    end
    local bagsBtn = ns.iconButton(top, "INV_Misc_Bag_08", "Inventory", function() ns.toggleBags() end,
        "Shows or hides your bags.")
    place(bagsBtn)
    w.sortBtn = ns.iconButton(top, "INV_Pet_Broom", "Sort Items", sortBank,
        "Asks the game to sort your bank and fill partial stacks. Not in combat.")
    place(w.sortBtn)
end

local function canDeposit()
    if C_Bank and C_Bank.AutoDepositItemsIntoBank and Enum.BankType then
        return not C_Bank.DoesBankTypeSupportAutoDeposit or C_Bank.DoesBankTypeSupportAutoDeposit(Enum.BankType.Character)
    end
    return _G.DepositReagentBank ~= nil
end

local function depositReagents()
    if C_Bank and C_Bank.AutoDepositItemsIntoBank and Enum.BankType then
        C_Bank.AutoDepositItemsIntoBank(Enum.BankType.Character)
    elseif _G.DepositReagentBank then
        _G.DepositReagentBank()
    end
end

function ns.buildBankFoot(foot, w)
    local b = CreateFrame("Button", nil, foot)
    b:SetHeight(FOOT_H - 8)
    b:SetPoint("LEFT", foot, "LEFT", 8, 0)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(1, 1, 1, 0.06)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.1)
    b.text = Skin.fs(b, 12, "text", "CENTER")
    b.text:SetPoint("CENTER")
    b.text:SetText("Deposit Reagents")
    b:SetWidth(b.text:GetStringWidth() + 20)
    b:SetScript("OnClick", depositReagents)
    b:SetShown(canDeposit() and true or false)
    w.depositBtn = b
end

-- Blizzard's bank frame is moved under a hidden parent, never hidden: hiding it closes the bank, and
-- scripts written onto it taint its secure buttons.
local parked = CreateFrame("Frame")
parked:Hide()

local function ours() return not _G.EUI_BankFrame end

local closing
function ns.bankClosedByWindow()
    if closing or not ns.bankOpen then return end
    if C_Bank and C_Bank.CloseBankFrame then C_Bank.CloseBankFrame()
    elseif _G.CloseBankFrame then _G.CloseBankFrame() end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("BANKFRAME_OPENED")
f:RegisterEvent("BANKFRAME_CLOSED")
f:SetScript("OnEvent", function(_, event)
    if not ours() then return end
    if event == "PLAYER_LOGIN" then
        if BankFrame then BankFrame:SetParent(parked) end
    elseif event == "BANKFRAME_OPENED" then
        if BankFrame then BankFrame:SetParent(parked) end
        -- a parked bank frame never runs its OnShow, which is what opened the bags with it
        local bagsFrame = ns.bags.frame
        bank.openedBags = not (bagsFrame and bagsFrame:IsShown())
        if bank.openedBags then ns.setBagsShown(true) end
        bank.setShown(true)
        -- bank items arrive a moment after the bank opens
        C_Timer.After(0.2, function() if bank.frame:IsShown() then bank.update() end end)
    elseif event == "BANKFRAME_CLOSED" then
        closing = true
        if bank.frame then bank.frame:Hide() end
        closing = false
        if bank.openedBags then ns.setBagsShown(false) end
        bank.openedBags = nil
    end
end)
