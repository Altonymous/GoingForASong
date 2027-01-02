local _, ns = ...
local Skin = ns.Skin
local Guild = ns.Guild
local numTabs, maxTabs, tabInfo, coin = Guild.numTabs, Guild.maxTabs, Guild.tabInfo, Guild.coin

local function info(w)
    if w.infoText then
        return w.infoText
    end
    local fs = Skin.fs(w.list, 13, "text", "LEFT")
    fs:SetPoint("TOPLEFT", w.list, "TOPLEFT", 14, -12)
    fs:SetPoint("RIGHT", w.list, "RIGHT", -14, 0)
    fs:SetJustifyV("TOP")
    fs:SetWordWrap(true)
    w.infoText = fs
    return fs
end

local function slotsLine(w)
    local slots = (w.total - w.free) .. " / " .. w.total .. " Slots"
    if w.viewing then
        return slots
    elseif w.offline then
        return w.known and slots
            or not ns.hasSyndicator() and "|cff8898a8install Syndicator to see it here|r"
            or "|cff8898a8visit your guild bank to see it here|r"
    elseif numTabs() == 0 then
        return "|cff8898a8no tabs bought yet|r"
    end
    local label = w.tab and tabInfo(w.tab).name
    return slots .. (label and ("  |cff8898a8" .. label .. "|r") or "")
end

local function infoLine(w)
    if w.offline then
        return "|cff8898a8Info, Log and Money Log are only shown at the guild bank.|r"
    end
    local t = w.tab or 1
    local body = numTabs() > 0 and GetGuildBankText and GetGuildBankText(t) or nil
    return numTabs() == 0 and "|cff8898a8No tabs bought yet.|r"
        or (body and body ~= "" and body)
        or "|cff8898a8This tab has no info text.|r"
end

local function paintInfo(w)
    local text = info(w)
    if ns.db().guild.area == "gfas:guildinfo" then
        text:SetText(infoLine(w))
        text:Show()
    else
        text:Hide()
    end
end

function ns.paintGuildTop(w)
    local name = w.viewing and ns.characterLabel(w.viewing, "guild")
        or (GetGuildInfo and GetGuildInfo("player"))
        or "Guild"
    w.titleText:SetText((name or "Guild") .. "'s Bank")
    if w.merged then
        w.titleText:SetShown(w.viewing ~= nil)
    end
    ns.restButton(w.tabBtn, w.offline)
    if w.offline then
        w.tabBar:Hide()
    end
    w.freeText:SetText(slotsLine(w))
    paintInfo(w)
    if w.tabBar and w.tabBar:IsShown() then
        w.paintTabs()
    end
end

local tip = Skin.tip

local function canBuy()
    return IsGuildLeader and IsGuildLeader() and numTabs() < maxTabs() and GetGuildBankTabCost and GetGuildBankTabCost()
end

local function buy()
    local cost = canBuy()
    if not cost then
        return
    end
    if StaticPopupDialogs and StaticPopupDialogs.CONFIRM_BUY_GUILDBANK_TAB then
        StaticPopup_Show("CONFIRM_BUY_GUILDBANK_TAB")
    elseif BuyGuildBankTab then
        BuyGuildBankTab()
    end
end

local function tabSlot(bar, i, w)
    local b = CreateFrame("Button", nil, bar)
    b:SetSize(30, 30)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    Skin.framedIcon(b)
    b.on = b:CreateTexture(nil, "OVERLAY")
    b.on:SetAllPoints()
    b.on:SetColorTexture(1, 0.82, 0, 0.25)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.15)
    b:SetScript("OnClick", function(self)
        if not self.bought then
            return buy()
        end
        w.tab = w.tab ~= self.tab and self.tab or nil
        w.offset = 0
        w.update()
    end)
    b:SetScript("OnEnter", function(self)
        if self.bought then
            local inf = tabInfo(self.tab)
            local left = inf.left == -1 and "no limit"
                or ((inf.left or 0) .. " of " .. (inf.limit or 0) .. " left today")
            tip(
                self,
                inf.name or ("Tab " .. self.tab),
                (inf.viewable and ("Withdrawals: " .. left) or "Your rank cannot see this tab.")
                    .. (inf.canDeposit and "" or "\nYour rank cannot deposit here.")
                    .. "\nClick to show only this tab; again for all."
            )
        elseif canBuy() then
            local cost = GetGuildBankTabCost()
            local money = coin(cost)
            if GetMoney and GetMoney() < cost then
                money = "|cffff5555" .. money .. "|r"
            end
            tip(self, "Buy the next tab", money)
        else
            tip(self, "Not bought yet", "Only the guild master can buy tabs.")
        end
    end)
    b:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    b:SetPoint("LEFT", bar, "LEFT", 6 + (i - 1) * 34, 0)
    return b
end

function ns.buildGuildBar(top, search, w)
    local right = search
    local function place(b)
        b:SetPoint("RIGHT", right, "LEFT", -10, 0)
        right = b
    end
    local tabBtn = ns.iconButton(
        top,
        "INV_Misc_Bag_08",
        "Tabs",
        nil,
        "Shows or hides the guild bank's tabs, to pick one or buy the next."
    )
    place(tabBtn)
    ns.buildSwitch(top, w, "guild", place)
    w.freeText:SetPoint("RIGHT", right, "LEFT", -10, 0)
    w.freeText:SetWordWrap(false)
    function w.emptyNote()
        if ns.db().guild.area == "gfas:guildinfo" then
            return false
        end
        if not w.offline and not w.viewing and numTabs() == 0 then
            return "No tabs bought yet", "The guild master buys tabs at the guild bank."
        end
    end
    local f = w.frame
    local bar = Skin.slotBar(f)
    bar.slots = {}
    function w.paintTabs()
        local bought = numTabs()
        for i = 1, maxTabs() do
            local b = bar.slots[i] or tabSlot(bar, i, w)
            bar.slots[i] = b
            b.tab, b.bought = i, i <= bought
            local inf = b.bought and tabInfo(i)
            b.icon:SetTexture(inf and inf.icon or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag")
            b.icon:SetDesaturated(not b.bought or not inf.viewable)
            b.icon:SetAlpha(b.bought and 1 or 0.35)
            b.on:SetShown(w.tab == i)
            b:Show()
        end
        bar:SetWidth(12 + maxTabs() * 34 - 4)
    end
    bar:SetScript("OnShow", function(self)
        self:ClearAllPoints()
        if w.hosted then
            self:SetPoint("TOPRIGHT", tabBtn, "BOTTOMRIGHT", 0, -6)
        else
            self:SetPoint("BOTTOMRIGHT", f, "TOPLEFT", (tabBtn:GetRight() or 0) - (f:GetLeft() or 0), 2)
        end
        w.paintTabs()
    end)
    bar:Hide()
    tabBtn:SetScript("OnClick", function()
        bar:SetShown(not bar:IsShown())
    end)
    w.tabBtn, w.tabBar = tabBtn, bar
end

local function textButton(foot, label, onClick)
    local b = Skin.footButton(foot, label, 22)
    b:SetScript("OnClick", onClick)
    return b
end

local function popup(which)
    if StaticPopupDialogs and StaticPopupDialogs[which] then
        StaticPopup_Show(which)
    else
        ns.alert("Going for a Song: this client has no guild bank money window.")
    end
end

function ns.buildGuildFoot(foot, w)
    w.withdrawBtn = textButton(foot, "Withdraw Money", function()
        popup("GUILDBANK_WITHDRAW")
    end)
    w.withdrawBtn:SetPoint("RIGHT", w.money, "LEFT", -10, 0)
    w.depositMoneyBtn = textButton(foot, "Deposit Money", function()
        popup("GUILDBANK_DEPOSIT")
    end)
    w.depositMoneyBtn:SetPoint("RIGHT", w.withdrawBtn, "LEFT", -6, 0)
    w.allowText = Skin.fs(foot, 12, "dim", "LEFT")
    w.allowText:SetPoint("LEFT", foot, "LEFT", 10, 0)
    w.guildFoot = foot
end

local function itemAllowance(w)
    local t = w.tab or (numTabs() == 1 and 1) or nil
    if not t then
        return nil
    end
    local inf = tabInfo(t)
    if inf.left == -1 then
        return "No Limit on items"
    elseif inf.left then
        return inf.left .. " of " .. (inf.limit or 0) .. " items left"
    end
end

local function moneyAllowance(canCash, held)
    local cash = GetGuildBankWithdrawMoney and GetGuildBankWithdrawMoney()
    if not (cash and canCash) then
        return nil
    end
    if cash < 0 or cash >= 2 ^ 53 then
        return "No Limit"
    end
    return coin(math.min(cash, held)) .. " of money"
end

local function drawOfflineFoot(w)
    local money = ns.characterMoney(w.viewing, "guild")
    w.money:SetText(money and ("Guild: " .. coin(money)) or "")
    w.allowText:SetText("")
    ns.restButton(w.withdrawBtn, true)
    ns.restButton(w.depositMoneyBtn, true)
end

function ns.drawGuildFoot(w)
    if w.offline then
        return drawOfflineFoot(w)
    end
    ns.restButton(w.depositMoneyBtn, false)
    w.money:SetText("Guild: " .. coin(GetGuildBankMoney and GetGuildBankMoney() or 0))
    local parts = {}
    parts[#parts + 1] = itemAllowance(w)
    local canCash = CanWithdrawGuildBankMoney and CanWithdrawGuildBankMoney()
    local held = GetGuildBankMoney and GetGuildBankMoney() or 0
    parts[#parts + 1] = moneyAllowance(canCash, held)
    if #parts == 2 and parts[1] == "No Limit on items" and parts[2] == "No Limit" then
        parts = { "No Limit" }
    elseif #parts == 2 and parts[2] == "No Limit" then
        parts[2] = "No Limit on money"
    end
    w.allowText:SetText(#parts > 0 and ("Daily Withdraw Allowance: " .. table.concat(parts, ", ")) or "")
    ns.restButton(w.withdrawBtn, not canCash or held == 0)
end
