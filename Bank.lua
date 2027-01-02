local _, ns = ...
local Skin = ns.Skin
local bank = ns.bank

local FOOT_H = 30

-- The character bank's containers: WoW Forever numbers them as bank tabs, the base bank and its bag slots;
-- an older client has the bank itself and its bag slots.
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

-- WoW Forever's character bank tabs are bag slots: a bought tab holds nothing until a bag goes in it. They sit
-- in one holder container, slot 1 the bank itself, bag slots from 2.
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

local function tip(owner, text, sub)
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(text)
    if sub then
        GameTooltip:AddLine(sub, 1, 1, 1, true)
    end
    GameTooltip:Show()
end

local function bagSlot(bar, i)
    local b = CreateFrame("Button", nil, bar)
    b:SetSize(30, 30)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b.edge = b:CreateTexture(nil, "BORDER")
    b.edge:SetAllPoints()
    b.edge:SetColorTexture(0.25, 0.25, 0.25, 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.count:SetPoint("BOTTOMRIGHT", -2, 2)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.15)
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

-- Buying a bag slot buys the next bank tab, which only the game's own purchase button may do; one is laid over
-- every slot not bought yet, and each buys the next one in line through the game's confirmation.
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

local function paintBar(bar)
    local maxBags = C_Bank.FetchMaxNumBankTabs(Enum.BankType.Character) or 0
    local bought = C_Bank.FetchPurchasedBankTabData(Enum.BankType.Character) or {}
    local first = Enum.BagIndex.CharacterBankTab_1
    local n = 0
    for slotNo = 2, maxBags do
        n = n + 1
        local b = bar.slots[n] or bagSlot(bar, n)
        bar.slots[n] = b
        b.bagSlot = slotNo
        b.bought = bought[slotNo] ~= nil
        local info = b.bought and C_Container.GetContainerItemInfo(holder(), slotNo)
        b.hasBag = info and true or false
        b.icon:SetTexture(info and info.iconFileID or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag")
        b.icon:SetDesaturated(not b.bought)
        b.icon:SetAlpha(b.bought and 1 or 0.35)
        b.count:SetText(info and first and (C_Container.GetContainerNumFreeSlots(first + slotNo - 1) or 0) or "")
        b:Show()
    end
    for i = n + 1, #bar.slots do
        bar.slots[i]:Hide()
    end
    placeBuys(bar)
    bar:SetWidth(12 + math.max(n, 1) * 34 - 4)
end

local function buildBagBar(w, anchor)
    local f = w.frame
    local bar = CreateFrame("Frame", nil, f)
    bar:SetHeight(42)
    bar:SetFrameLevel((f:GetFrameLevel() or 1) + 30)
    bar.bg = Skin.tex(bar, "BACKGROUND", "bg")
    bar.bg:SetAllPoints()
    Skin.border(bar)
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
        self:SetPoint("BOTTOMRIGHT", f, "TOPLEFT", (anchor:GetRight() or 0) - (f:GetLeft() or 0), 2)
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
    w.sortBtn = ns.iconButton(
        top,
        "INV_Pet_Broom",
        "Sort Items",
        sortBank,
        "Asks the game to sort your bank and fill partial stacks. Not in combat."
    )
    place(w.sortBtn)
    if not bankBagsSupported() then
        return ns.buildSwitch(top, w, "bank", place)
    end
    local bagBtn =
        ns.iconButton(top, "INV_Misc_Bag_08", "Bags", nil, "Shows or hides your bank bags, to swap them or buy a slot.")
    place(bagBtn)
    ns.buildSwitch(top, w, "bank", place)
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
    local b = CreateFrame("Button", nil, foot)
    b:SetHeight(FOOT_H - 8)
    b:SetPoint("RIGHT", w.money, "RIGHT", 0, 0)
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

local function ours()
    return not _G.EUI_BankFrame
end

local closing
function ns.bankClosedByWindow()
    if closing or not ns.bankOpen then
        return
    end
    -- closing just this window leaves the bags as they are
    bank.openedBags = nil
    if C_Bank and C_Bank.CloseBankFrame then
        C_Bank.CloseBankFrame()
    elseif _G.CloseBankFrame then
        _G.CloseBankFrame()
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("BANKFRAME_OPENED")
f:RegisterEvent("BANKFRAME_CLOSED")
f:SetScript("OnEvent", function(_, event)
    if not ours() then
        return
    end
    if event == "PLAYER_LOGIN" then
        if BankFrame then
            BankFrame:SetParent(parked)
        end
    elseif event == "BANKFRAME_OPENED" then
        -- Core sets this too, but the window must not read the bank as away if this handler runs first
        ns.bankOpen, ns.openedAt.bank = true, GetTime()
        bank.viewing = nil
        if BankFrame then
            BankFrame:SetParent(parked)
        end
        -- a parked bank frame never runs its OnShow, which is what opened the bags with it
        local bagsFrame = ns.bags.frame
        bank.openedBags = not (bagsFrame and bagsFrame:IsShown())
        if bank.openedBags then
            ns.setBagsShown(true)
        end
        bank.setShown(true)
        ns.noteVisit("bank")
        -- bank items arrive a moment after the bank opens
        C_Timer.After(0.2, function()
            if bank.frame:IsShown() then
                bank.update()
            end
        end)
    elseif event == "BANKFRAME_CLOSED" then
        ns.noteVisit("bank")
        ns.bankOpen = false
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
end)
