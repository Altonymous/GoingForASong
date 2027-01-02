local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local Logic, BagLogic, Skin = ns.Logic, ns.BagLogic, ns.Skin

local TIP_ROWS = {
    { "vendor", "Vendor" },
    { "auction", "Auction" },
    { "gain", "Gain", true },
    { "now", "Current Gold" },
    { "total", "Projected Gold", true },
}

function Win.netAH(ahUnit)
    return Logic.netAH(ahUnit, Win.db().opts)
end

function Api.skipNext(bags)
    local e = bags.postNextE
    if not e then
        return
    end
    bags.skipped = bags.skipped or {}
    bags.skipped[BagLogic.stackKey(e)] = true
    bags.chosenNext = nil
    bags.update()
end

function Win.currencyLabel(icon, quantity)
    return "|T" .. icon .. ":14:14:0:0|t " .. (BreakUpLargeNumbers and BreakUpLargeNumbers(quantity) or quantity)
end

function Win.euiCurrencies()
    local eui = _G.EllesmereUI
    local order = eui and eui.CharData and eui.CharData("bagCurrency")
    if not (order and next(order) and C_CurrencyInfo.GetCurrencyInfo) then
        return nil
    end
    local ids = {}
    for id in pairs(order) do
        ids[#ids + 1] = id
    end
    table.sort(ids, function(a, b)
        return order[a] < order[b]
    end)
    local parts = {}
    for _, id in ipairs(ids) do
        local info = C_CurrencyInfo.GetCurrencyInfo(id)
        if info then
            parts[#parts + 1] = Win.currencyLabel(info.iconFileID, info.quantity)
        end
    end
    return parts
end

function Win.currencyText()
    if not C_CurrencyInfo then
        return ""
    end
    local parts = Win.euiCurrencies()
    if not parts then
        parts = {}
        for i = 1, 10 do
            local info = C_CurrencyInfo.GetBackpackCurrencyInfo and C_CurrencyInfo.GetBackpackCurrencyInfo(i)
            if not info then
                break
            end
            parts[#parts + 1] = Win.currencyLabel(info.iconFileID, info.quantity)
        end
    end
    return table.concat(parts, "   ")
end

local function coin(n)
    return ns.coinTexture(n) or Logic.money(n)
end

local function paintMoney(bags)
    local money = GetMoney and GetMoney() or 0
    if bags.viewing then
        money = ns.characterMoney(bags.viewing, bags.kind)
    end
    if money and not bags.isBank then
        bags.money:SetText(coin(money))
    else
        bags.money:SetText("")
    end
end

local function footCount(bags, fc, b)
    local c = fc and (b.key == "protect" and { queued = fc.protected, rec = 0 } or fc[b.key])
    local shown = c and (c.queued > 0 or c.rec > 0) or bags.footFilter == b.key
    return c, shown
end

local function placeFootButton(bags, b, c, right)
    c = c or { queued = 0, rec = 0 }
    b.text:SetText(c.queued .. (c.rec > 0 and ("|cff8898a8 (" .. c.rec .. ")|r") or ""))
    Skin.font(b.text, 12, bags.footFilter == b.key and "accent" or "text")
    b.on:SetShown(bags.footFilter == b.key)
    b:SetWidth(22 + b.text:GetStringWidth() + 6)
    b:ClearAllPoints()
    b:SetPoint("RIGHT", right, "LEFT", -10, 0)
end

function Api.drawFoot(bags)
    paintMoney(bags)
    if bags.visit then
        bags.visit:SetText(bags.offline and ns.visitText(bags.viewing, bags.kind) or "")
    end
    if bags.isGuild and ns.drawGuildFoot then
        ns.drawGuildFoot(bags)
    end
    if not bags.hasActs then
        return
    end
    bags.currency:SetText(Win.currencyText())
    local fc = bags.footCounts
    local right = bags.money
    for i = #bags.footBtns, 1, -1 do
        local b = bags.footBtns[i]
        local c, shown = footCount(bags, fc, b)
        b:SetShown(shown and true or false)
        if shown then
            placeFootButton(bags, b, c, right)
            right = b
        end
    end
end

function Win.footTip(bags, self)
    local fc = bags.footCounts
    GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
    GameTooltip:AddLine(self.label)
    if self.key == "protect" then
        GameTooltip:AddLine(fc.protected .. " protected", 1, 1, 1)
    else
        local c = fc[self.key]
        GameTooltip:AddLine(c.queued .. " queued", 1, 1, 1)
        if c.rec > 0 then
            GameTooltip:AddLine(c.rec .. " recommended", 1, 1, 1)
        end
    end
    GameTooltip:AddLine(
        bags.footFilter == self.key and "Click to show everything" or "Click to show only these",
        0.53,
        0.6,
        0.66
    )
    GameTooltip:Show()
end

local function tipRows(tip)
    tip.rows = {}
    local y = -28
    for _, def in ipairs(TIP_ROWS) do
        y = y - 17
        if def[3] then
            y = y - 6
            local rule = Skin.tex(tip, "BORDER", "border")
            rule:SetHeight(1)
            rule:SetPoint("TOPLEFT", tip, "TOPLEFT", 10, y + 4)
            rule:SetPoint("TOPRIGHT", tip, "TOPRIGHT", -10, y + 4)
        end
        local r = {
            label = Skin.fs(tip, 12, "text", "LEFT"),
            q = Skin.fs(tip, 12, "text", "RIGHT"),
            rec = Skin.fs(tip, 12, "text", "RIGHT"),
        }
        r.label:SetPoint("TOPLEFT", tip, "TOPLEFT", 10, y)
        r.label:SetText(def[3] and ("|cffffffff" .. def[2] .. "|r") or def[2])
        r.q:SetPoint("TOPRIGHT", tip, "TOPRIGHT", -150, y)
        r.rec:SetPoint("TOPRIGHT", tip, "TOPRIGHT", -10, y)
        tip.rows[def[1]] = r
    end
    return y
end

local function moneyTipFrame(owner)
    local tip = CreateFrame("Frame", nil, owner)
    tip:SetFrameStrata("TOOLTIP")
    tip:SetSize(400, 40)
    tip.bg = Skin.tex(tip, "BACKGROUND", "bg")
    tip.bg:SetAllPoints()
    Skin.border(tip)
    tip.title = Skin.fs(tip, 13, "accent", "LEFT")
    tip.title:SetPoint("TOPLEFT", 10, -8)
    tip.title:SetText("What is waiting")
    tip.colQ = Skin.fs(tip, 11, "dim", "RIGHT")
    tip.colR = Skin.fs(tip, 11, "dim", "RIGHT")
    tip.colQ:SetText("Queued")
    tip.colR:SetText("Recommended")
    tip.colQ:SetPoint("TOPRIGHT", tip, "TOPRIGHT", -150, -28)
    tip.colR:SetPoint("TOPRIGHT", tip, "TOPRIGHT", -10, -28)
    tip.bottom = -tipRows(tip) + 17 + 6
    tip.note = Skin.fs(tip, 11, "dim", "LEFT")
    tip.note:SetPoint("TOPLEFT", tip, "TOPLEFT", 10, -tip.bottom)
    tip.note:SetWidth(380)
    tip.note:SetText(
        "Queued is what happens at your next visits. Recommended is what following every recommendation would bring, whatever is queued. Mail and Bank have no value, so they are not listed."
    )
    tip.session = Skin.fs(tip, 12, "text", "LEFT")
    tip.session:SetPoint("TOPLEFT", tip.note, "BOTTOMLEFT", 0, -8)
    tip.session:SetWidth(380)
    return tip
end

local function fillMoneyCells(tip, fc)
    local money = GetMoney and GetMoney() or 0
    local q, r = fc.value.queued, fc.value.rec
    local gq, gr = q.vendor + q.auction, r.vendor + r.auction
    local cells = {
        vendor = { coin(q.vendor), coin(r.vendor) },
        auction = { coin(q.auction), coin(r.auction) },
        gain = { coin(gq), coin(gr) },
        now = { coin(money), "" },
        total = { coin(money + gq), coin(money + gr) },
    }
    for key, row in pairs(tip.rows) do
        row.q:SetText(cells[key][1])
        row.rec:SetText(cells[key][2])
    end
end

local function sessionPart(label, x, withGold)
    return label
        .. " "
        .. x.items
        .. (x.items == 1 and " item" or " items")
        .. (withGold and x.gold > 0 and (" " .. coin(x.gold)) or "")
end

function Win.moneyTip(bags, owner)
    local tip = bags.moneyTip
    if not tip then
        tip = moneyTipFrame(owner)
        bags.moneyTip = tip
    end
    fillMoneyCells(tip, bags.footCounts)
    local d = Win.db()
    local t = BagLogic.sessionTotals(
        BagLogic.history(d.sold, ns.mailHistory(), ns.auctionLog(), ns.me, d.known),
        ns.sessionStart or 0
    )
    tip.session:SetText(
        "|cffffd100This session:|r "
            .. sessionPart("Sold", t.sold, true)
            .. ", "
            .. sessionPart("Auctioned", t.auctioned, true)
            .. ", "
            .. sessionPart("Mailed", t.mailed)
    )
    bags.sessionTotals = t
    tip:SetHeight(tip.bottom + tip.note:GetStringHeight() + 18 + tip.session:GetStringHeight() + 10)
    tip:ClearAllPoints()
    tip:SetPoint("BOTTOMRIGHT", owner, "TOPRIGHT", 0, 6)
    tip:Show()
end

function Api.trackRecent(bags)
    local held = {}
    local first, last = ns.bagRange()
    for bag = first, last do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID then
                held[#held + 1] = { itemID = info.itemID, count = info.stackCount }
            end
        end
    end
    local s = Win.state(bags)
    s.recent = s.recent or {}
    bags.lastCounts = BagLogic.trackRecent(s.recent, bags.lastCounts, held)
end

local FOOT_H = ns.BagShared.FOOT_H

local function paintLock(bags, lock)
    local on = Win.state(bags).locked
    local shade = on and 1 or 0.6
    lock.tex:SetVertexColor(shade, shade, shade)
    lock.tex:SetDesaturated(not on)
    if on then
        lock.edge:SetColorTexture(0.53, 0.6, 0.66, 1)
    else
        lock.edge:SetColorTexture(0.16, 0.18, 0.2, 1)
    end
end

local function lockTip(bags, self)
    GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
    GameTooltip:AddLine(Win.state(bags).locked and "Window locked" or "Window unlocked")
    GameTooltip:Show()
end

local function lockButton(bags, foot)
    local lock = CreateFrame("Button", nil, foot)
    lock:SetSize(FOOT_H - 8, FOOT_H - 8)
    lock:SetPoint("RIGHT", foot, "RIGHT", -24, 0)
    lock.edge = lock:CreateTexture(nil, "BORDER")
    lock.edge:SetAllPoints()
    lock.tex = lock:CreateTexture(nil, "ARTWORK")
    lock.tex:SetPoint("TOPLEFT", 1, -1)
    lock.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    lock.tex:SetTexture("Interface\\PetBattles\\PetBattle-LockIcon")
    local lockHl = lock:CreateTexture(nil, "HIGHLIGHT")
    lockHl:SetAllPoints()
    lockHl:SetColorTexture(1, 1, 1, 0.15)
    lock:SetScript("OnClick", function(self)
        Win.state(bags).locked = not Win.state(bags).locked or nil
        paintLock(bags, lock)
        lockTip(bags, self)
    end)
    lock:SetScript("OnEnter", function(self)
        lockTip(bags, self)
    end)
    lock:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    paintLock(bags, lock)
    return lock
end

local function historyButton(bags, foot)
    local hist = Skin.button(foot, "History", 64, 22, 12)
    hist:SetPoint("RIGHT", foot, "RIGHT", -24, 0)
    hist.on = Skin.tex(hist, "BORDER", "tabOn")
    hist.on:SetAllPoints()
    hist.on:Hide()
    hist.lit = CreateFrame("Frame", nil, hist)
    hist.lit:SetAllPoints()
    Skin.border(hist.lit, "accent")
    hist.lit:Hide()
    hist:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
        GameTooltip:AddLine("History", 1, 1, 1)
        GameTooltip:AddLine(
            "Shows what you sold, bought, posted and mailed, at every place, in this list. Click again to go back to your items.",
            0.8,
            0.8,
            0.8,
            true
        )
        GameTooltip:Show()
    end)
    hist:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    hist:SetScript("OnClick", function()
        local s = Win.state(bags)
        s.area = s.area ~= "gfas:history" and "gfas:history" or nil
        bags.offset = 0
        bags.update()
    end)
    hist:Hide()
    return hist
end

local function footButton(bags, foot, a)
    local b = CreateFrame("Button", nil, foot)
    b:SetHeight(FOOT_H - 6)
    b.key, b.label = a.key, a.key == "protect" and "Protected" or a.label
    b.on = b:CreateTexture(nil, "BACKGROUND")
    b.on:SetAllPoints()
    b.on:SetColorTexture(1, 1, 1, 0.08)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(16, 16)
    b.icon:SetPoint("LEFT", 3, 0)
    if a.key == "protect" then
        b.icon:SetTexture(ns.PROTECT_ICON)
    else
        b.icon:SetTexture(a.icon)
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    b.text = Skin.fs(b, 12, "text", "LEFT")
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 4, 0)
    b:SetScript("OnClick", function(self)
        bags.footFilter = bags.footFilter ~= self.key and self.key or nil
        bags.footSet = nil
        bags.offset = 0
        bags.update()
        if GameTooltip:IsOwned(self) then
            Win.footTip(bags, self)
        end
    end)
    b:SetScript("OnEnter", function(...)
        return Win.footTip(bags, ...)
    end)
    b:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    return b
end

local function inventoryFoot(bags, foot)
    local moneyHit = CreateFrame("Frame", nil, foot)
    moneyHit:SetAllPoints(bags.money)
    moneyHit:EnableMouse(true)
    moneyHit:SetScript("OnEnter", function(...)
        return Win.moneyTip(bags, ...)
    end)
    bags.moneyHit = moneyHit
    moneyHit:SetScript("OnLeave", function()
        if bags.moneyTip then
            bags.moneyTip:Hide()
        end
    end)
    bags.currency = Skin.fs(foot, 12, "text", "LEFT")
    bags.currency:SetPoint("LEFT", Win.slotBar(bags, foot), "RIGHT", 10, 0)
    bags.footBtns = {}
    for _, a in ipairs(BagLogic.ACTIONS) do
        bags.footBtns[#bags.footBtns + 1] = footButton(bags, foot, a)
    end
end

local function placeFoot(bags, foot)
    if bags.isGuild then
        if ns.buildGuildFoot then
            ns.buildGuildFoot(foot, bags)
        end
    elseif bags.isBank then
        if ns.buildBankFoot then
            ns.buildBankFoot(foot, bags)
        end
    else
        inventoryFoot(bags, foot)
    end
end

function Win.footBar(bags, f)
    local foot = CreateFrame("Frame", nil, f)
    foot:SetPoint("BOTTOMLEFT", 1, 1)
    foot:SetPoint("BOTTOMRIGHT", -1, 1)
    foot:SetHeight(FOOT_H)
    local footLine = Skin.tex(foot, "BORDER", "border")
    footLine:SetPoint("TOPLEFT")
    footLine:SetPoint("TOPRIGHT")
    footLine:SetHeight(1)
    local lock = lockButton(bags, foot)
    if bags.hasActs then
        bags.historyBtn, bags.lockBtn, bags.footFrame = historyButton(bags, foot), lock, foot
    end
    bags.money = Skin.fs(foot, 13, "text", "RIGHT")
    bags.money:SetPoint("RIGHT", lock, "LEFT", -8, 0)
    if bags.isBank then
        bags.visit = Skin.fs(foot, 12, "dim", "LEFT")
        bags.visit:SetPoint("LEFT", Win.slotBar(bags, foot), "RIGHT", 10, 0)
    elseif bags.isGuild then
        bags.visit = Skin.fs(foot, 12, "dim", "LEFT")
        bags.visit:SetPoint("LEFT", foot, "LEFT", 10, 0)
    end
    placeFoot(bags, foot)
end
