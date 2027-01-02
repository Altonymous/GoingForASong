local _, ns = ...
local Skin = ns.Skin
local bank = ns.bank

local FOOT_H = 30

function ns.bankBags()
    local out, idx = {}, Enum and Enum.BagIndex
    if not idx then
        return out
    end
    for i = 1, 9 do
        local id = idx["CharacterBankTab_" .. i]
        if id then
            out[#out + 1] = id
        end
    end
    if #out == 0 then
        if idx.Bank then
            out[#out + 1] = idx.Bank
        end
        for i = 1, 7 do
            local id = idx["BankBag_" .. i]
            if id then
                out[#out + 1] = id
            end
        end
    end
    return out
end

local function say(msg)
    ns.alert("Going for a Song: " .. msg)
end

local function sortBank()
    if InCombatLockdown() then
        return say("the bank cannot be sorted in combat.")
    end
    if GetCursorInfo and GetCursorInfo() then
        return say("put down the item on your cursor first.")
    end
    local C = C_Container
    if C.SortBank and Enum.BankType then
        C.SortBank(Enum.BankType.Character)
    elseif C.SortBankBags then
        C.SortBankBags()
    else
        say("this client has no bank sort.")
    end
end

local function holder()
    return Enum and Enum.BagIndex and Enum.BagIndex.Characterbanktab
end

local function bankBagsSupported()
    return holder()
            and C_Bank
            and C_Bank.FetchMaxNumBankTabs
            and C_Bank.FetchPurchasedBankTabData
            and Enum.BankType
            and true
        or false
end

local function nextCost()
    local data = C_Bank.CanPurchaseBankTab
        and C_Bank.CanPurchaseBankTab(Enum.BankType.Character)
        and C_Bank.FetchNextPurchasableBankTabData
        and C_Bank.FetchNextPurchasableBankTabData(Enum.BankType.Character)
    if not data then
        return nil
    end
    return data.tabCost, data.canAfford
end

local tip = Skin.tip

local function bagSlot(bar, i)
    local b = Skin.bagSlot(bar)
    local function pick(self)
        if self.bought and not InCombatLockdown() then
            C_Container.PickupContainerItem(holder(), self.bagSlot)
        end
    end
    b:SetScript("OnClick", pick)
    b:SetScript("OnDragStart", pick)
    b:SetScript("OnReceiveDrag", pick)
    b:SetScript("OnEnter", function(self)
        if self.hasBag then
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetBagItem(holder(), self.bagSlot)
            GameTooltip:Show()
        else
            tip(self, self.bought and "Bank bag slot" or "Not bought yet", self.bought and "Drop a bag here." or nil)
        end
    end)
    b:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    b:SetPoint("LEFT", bar, "LEFT", 6 + (i - 1) * 34, 0)
    return b
end

local function buyButton(bar, i)
    bar.buys[i] = bar.buys[i] or false
    if bar.buys[i] then
        return bar.buys[i]
    end
    local buy = CreateFrame("Button", nil, bar, "BankPanelPurchaseButtonScriptTemplate")
    buy:SetAttribute("overrideBankType", Enum.BankType.Character)
    buy:SetScript("OnEnter", function(self)
        local cost, canAfford = nextCost()
        local money = cost and (GetMoneyString and GetMoneyString(cost, true) or tostring(cost)) or nil
        if money and canAfford == false then
            money = "|cffff5555" .. money .. "|r"
        end
        tip(self, "Buy the next bag slot", money)
    end)
    buy:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    bar.buys[i] = buy
    return buy
end

local function placeBuys(bar)
    local can = nextCost() and not InCombatLockdown()
    for i, slot in ipairs(bar.slots) do
        local want = can and slot:IsShown() and not slot.bought
        if want then
            local buy = buyButton(bar, i)
            buy:ClearAllPoints()
            buy:SetAllPoints(slot)
            buy:SetFrameLevel(slot:GetFrameLevel() + 5)
            buy:Show()
        elseif bar.buys[i] then
            bar.buys[i]:Hide()
        end
    end
end

local function paintTabSlot(b, slotNo, bought, first)
    b.bagSlot = slotNo
    b.bought = bought
    local info = b.bought and C_Container.GetContainerItemInfo(holder(), slotNo)
    b.hasBag = info and true or false
    b.icon:SetTexture(info and info.iconFileID or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag")
    b.icon:SetDesaturated(not b.bought)
    b.icon:SetAlpha(b.bought and 1 or 0.35)
    b.count:SetText(info and first and (C_Container.GetContainerNumFreeSlots(first + slotNo - 1) or 0) or "")
    b:Show()
end

local function paintBar(bar)
    local maxBags = C_Bank.FetchMaxNumBankTabs(Enum.BankType.Character) or 0
    local bought = C_Bank.FetchPurchasedBankTabData(Enum.BankType.Character) or {}
    local first = Enum.BagIndex.CharacterBankTab_1
    local n = 0
    for slotNo = 2, maxBags do
        n = n + 1
        local b = bar.slots[n] or bagSlot(bar, n)
        bar.slots[n] = b
        paintTabSlot(b, slotNo, bought[slotNo] ~= nil, first)
    end
    for i = n + 1, #bar.slots do
        bar.slots[i]:Hide()
    end
    placeBuys(bar)
    bar:SetWidth(12 + math.max(n, 1) * 34 - 4)
end

local function buildBagBar(w, anchor)
    local f = w.frame
    local bar = Skin.slotBar(f)
    bar.slots, bar.buys = {}, {}
    bar:RegisterEvent("BAG_UPDATE_DELAYED")
    bar:RegisterEvent("PLAYERBANKSLOTS_CHANGED")
    bar:RegisterEvent("BANK_TABS_CHANGED")
    bar:RegisterEvent("PLAYER_MONEY")
    bar:SetScript("OnEvent", function(self)
        if self:IsShown() then
            paintBar(self)
        end
    end)
    bar:SetScript("OnShow", function(self)
        self:ClearAllPoints()
        if w.hosted then
            self:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -6)
        else
            self:SetPoint("BOTTOMRIGHT", f, "TOPLEFT", (anchor:GetRight() or 0) - (f:GetLeft() or 0), 2)
        end
        paintBar(self)
    end)
    bar:Hide()
    return bar
end

function ns.buildBankBar(top, search, w)
    local right = search
    local function place(b)
        b:SetPoint("RIGHT", right, "LEFT", -10, 0)
        right = b
    end
    local bagBtn = bankBagsSupported()
        and ns.iconButton(
            top,
            "INV_Misc_Bag_08",
            "Bags",
            nil,
            "Shows or hides your bank bags, to swap them or buy a slot."
        )
    if bagBtn then
        place(bagBtn)
    end
    w.sortBtn = ns.iconButton(
        top,
        "INV_Pet_Broom",
        "Sort Items",
        sortBank,
        "Asks the game to sort your bank and fill partial stacks. Not in combat."
    )
    place(w.sortBtn)
    ns.buildSwitch(top, w, "bank", place)
    if not bagBtn then
        return
    end
    local bar = buildBagBar(w, bagBtn)
    bagBtn:SetScript("OnClick", function()
        bar:SetShown(not bar:IsShown())
    end)
    w.bagBtn, w.bagBar = bagBtn, bar
end

local function canDeposit()
    if C_Bank and C_Bank.AutoDepositItemsIntoBank and Enum.BankType then
        return not C_Bank.DoesBankTypeSupportAutoDeposit
            or C_Bank.DoesBankTypeSupportAutoDeposit(Enum.BankType.Character)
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
    local b = Skin.footButton(foot, "Deposit Reagents", FOOT_H - 8)
    b:SetPoint("RIGHT", w.money, "RIGHT", 0, 0)
    b:SetScript("OnClick", depositReagents)
    b:SetShown(canDeposit() and true or false)
    w.depositBtn = b
end

local parked = CreateFrame("Frame")
parked:Hide()

local function ours()
    return not _G.EUI_BankFrame
end

local closing
function ns.bankClosedByWindow()
    if closing or not ns.bankOpen then
        return
    end
    bank.openedBags = nil
    if C_Bank and C_Bank.CloseBankFrame then
        C_Bank.CloseBankFrame()
    elseif _G.CloseBankFrame then
        _G.CloseBankFrame()
    end
end

local BANKER = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.Banker

local function park()
    if BankFrame and BankFrame:GetParent() ~= parked then
        BankFrame:SetParent(parked)
    end
end

function ns.bankShowGame()
    if BankFrame and ns.bankOpen then
        BankFrame:SetParent(UIParent)
        BankFrame:Show()
    end
end

local function takeOverOpen()
    bank.viewing = nil
    park()
    local bagsFrame = ns.bags.frame
    bank.openedBags = not (bagsFrame and bagsFrame:IsShown())
    if bank.openedBags then
        ns.setBagsShown(true)
    end
    bank.setShown(true)
    C_Timer.After(0.2, function()
        if bank.frame:IsShown() then
            bank.update()
        end
    end)
end

local function takeOverClose()
    park()
    closing = true
    if bank.frame then
        bank.frame:Hide()
    end
    closing = false
    if bank.openedBags then
        ns.setBagsShown(false)
    end
    bank.openedBags = nil
end

local function opened()
    if ns.bankOpen then
        return
    end
    ns.bankOpen, ns.openedAt.bank = true, GetTime()
    if ours() then
        takeOverOpen()
    end
    ns.noteVisit("bank")
    C_Timer.After(0.3, function()
        if ns.bankOpen then
            ns.bankQueued()
        end
    end)
end

local function closed()
    if not ns.bankOpen then
        return
    end
    ns.noteVisit("bank")
    ns.bankOpen = false
    if ours() then
        takeOverClose()
    end
end

local ON = {
    PLAYER_LOGIN = function()
        if ours() then
            park()
        end
    end,
    BANKFRAME_OPENED = opened,
    BANKFRAME_CLOSED = closed,
    PLAYER_INTERACTION_MANAGER_FRAME_SHOW = function(kind)
        if BANKER and kind == BANKER then
            opened()
        end
    end,
    PLAYER_INTERACTION_MANAGER_FRAME_HIDE = function(kind)
        if BANKER and kind == BANKER then
            closed()
        end
    end,
}

local f = CreateFrame("Frame")
for event in pairs(ON) do
    f:RegisterEvent(event)
end
f:SetScript("OnEvent", function(_, event, arg)
    ON[event](arg)
end)
