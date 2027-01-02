local _, ns = ...
local Logic, BagLogic, Skin = ns.Logic, ns.BagLogic, ns.Skin

local W, PAD, GAP, TIER_H, BOX_H, HEAD_H, FOOT_H = 300, 14, 14, 18, 28, 24, 24
local BAIT_ICON = "Interface\\AddOns\\GoingForASong\\media\\Bait.png"
local DURATIONS = { 2, 8, 24 }
local COIN = {
    g = "Interface\\MoneyFrame\\UI-GoldIcon",
    s = "Interface\\MoneyFrame\\UI-SilverIcon",
    c = "Interface\\MoneyFrame\\UI-CopperIcon",
}

local panel
local offset, pool = 0, {}
-- why the last Post failed, kept only while the same item is up
local failure, failureFor

-- passing states show on the Post button itself, so nothing appears and vanishes above it
local function busyLabel(block)
    return ({ [ns.AH_BUSY] = "Scanning...", [ns.AH_POSTING] = "Posting...", [ns.AH_CHECKING] = "Checking..." })[block or false]
end

local function coins(n)
    if not n then
        return "-"
    end
    if GetMoneyString then
        local ok, s = pcall(GetMoneyString, math.floor(n + 0.5), true)
        if ok and s then
            return s
        end
    end
    return Logic.money(n)
end

local function keyHint(action)
    local key = GetBindingKey and GetBindingKey(action)
    return key and ("|cff8898a8Key: " .. key .. "|r") or "|cff8898a8Set a key in Key Bindings, Going for a Song.|r"
end

local function tip(frame, title, body, action)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(title)
        if body then
            GameTooltip:AddLine(body, 1, 1, 1, true)
        end
        if action then
            GameTooltip:AddLine(keyHint(action))
        end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

local button = Skin.button

local editBox = Skin.editBox

local function label(parent, text, size, role)
    local f = Skin.fs(parent, size or 12, role or "dim", "LEFT")
    f:SetText(text)
    return f
end

-- the item the panel is for: whatever posts next, read fresh each time since bag entries are rebuilt on every update
local function current()
    return ns.bags and ns.bags.postNextE
end

local function typedPrice()
    local g = tonumber(panel.gold:GetText()) or 0
    local s = tonumber(panel.silver:GetText()) or 0
    local c = tonumber(panel.copper:GetText()) or 0
    local n = g * 10000 + s * 100 + c
    return n > 0 and n or nil
end

local function showPrice(price)
    local g, s, c = Logic.splitCopper(price or 0)
    panel.gold:SetText(price and tostring(g) or "")
    panel.silver:SetText(price and tostring(s) or "")
    panel.copper:SetText(price and tostring(c) or "")
end

-- the listing this price follows: the one picked, else the cheapest that is not yours
local function followed(e, tiers)
    local want = ns.pickedPrice(e)
    for i, t in ipairs(tiers or {}) do
        if want and t.price == want then
            return i
        end
        if not want and not t.mine and not t.bait then
            return i
        end
    end
end

local function howWorkedOut(e, price, tiers, at)
    if ns.sale(e).price then
        return "Typed by you"
    end
    if ns.usingHistory(e) then
        local _, from = ns.marketPrice(e.link, e.itemID)
        return (from == "full" or from == "browse") and "From your last auction house scan"
            or "From the last price seen"
    end
    local t = at and tiers[at]
    if not (t and price) then
        return ""
    end
    local under = t.price - price
    if under > 0 then
        return coins(under) .. " under " .. coins(t.price)
    end
    return "Matching " .. coins(t.price)
end

local function paintTiers(e)
    local tiers = ns.priceTiers(e) or {}
    local state = ns.priceState(e)
    local at = followed(e, tiers)
    local max = math.max(1, #panel.tiers - (panel.noteRows or 0))
    offset = math.max(0, math.min(offset, #tiers - max))
    for i, row in ipairs(panel.tiers) do
        local n = i + offset
        local t = i <= max and tiers[n] or nil
        row.tier = t
        if t then
            local yours = t.mine and "  |cff8898a8yours|r" or ""
            row.price:SetText(coins(t.price) .. yours)
            row.qty:SetText(tostring(t.qty))
            row.hook:SetShown(t.bait and true or false)
            row.strikeP:SetShown(t.bait and true or false)
            row.strikeQ:SetShown(t.bait and true or false)
            row:SetAlpha(t.bait and 0.6 or 1)
            row.lit:SetShown(n == at)
            row.bar:SetShown(n == at)
            row:Show()
        else
            row:Hide()
        end
    end
    local none = (state == "none" or state == "failed") and #tiers == 0
    panel.empty:SetShown(none or (#tiers == 0 and state ~= nil))
    panel.empty:SetText(none and "Nobody is selling this right now." or "Checking the auction house...")
    panel.more:SetText(
        #tiers > max and ((offset + 1) .. "-" .. math.min(#tiers, offset + max) .. " of " .. #tiers) or ""
    )
    return tiers, at
end

-- after the auction house's cut, each one sold earns less than a vendor pays for it
local function belowVendor(e)
    local p = e.vendorUnit and e.vendorUnit > 0 and Logic.profitEa(e, ns.db().opts)
    return p and p < 0
end

function ns.postAge()
    if not (panel and panel:IsShown()) then
        return
    end
    local e = current()
    local age = e and ns.priceAge(e)
    local state = e and ns.priceState(e)
    if state == "checking" then
        panel.age:SetText("checking...")
    elseif age then
        panel.age:SetText("checked " .. age .. "s ago")
    else
        panel.age:SetText("not checked yet")
    end
end

function ns.postRefresh()
    if not panel then
        return
    end
    local B = ns.bags
    local e = current()
    local on = ns.where() == "auction" and e and B and B.frame and B.frame:IsShown() and not B.offline
    panel:SetShown(on and true or false)
    if not on then
        return
    end
    panel.icon:SetTexture(e.icon)
    local hex = e.quality
            and ITEM_QUALITY_COLORS
            and ITEM_QUALITY_COLORS[e.quality]
            and ITEM_QUALITY_COLORS[e.quality].hex
        or "|cffffffff"
    panel.name:SetText(hex .. (e.name or "?") .. "|r")
    local keep = ns.keepOf(e)
    panel.name:ClearAllPoints()
    panel.name:SetPoint(keep > 0 and "BOTTOMLEFT" or "LEFT", panel.icon, "RIGHT", 10, keep > 0 and 2 or 0)
    panel.name:SetPoint("RIGHT", panel, "RIGHT", -PAD, 0)
    panel.keepLine:SetText(keep > 0 and ("Protected " .. keep) or "")
    if not panel.qty:HasFocus() then
        panel.qty:SetText(tostring(ns.saleQty(e)))
    end
    local hours = ns.saleHours(e)
    for _, b in ipairs(panel.durations) do
        b.bg:SetColorTexture(unpack(b.hours == hours and Skin.style.tabOn or Skin.style.tabOff))
        b.text:SetTextColor(unpack(b.hours == hours and Skin.style.accent or Skin.style.dim))
    end
    -- the same price the rows read, kept current while a price is typed or a listing picked
    e.liveUnit = ns.listingFor(e)
    local price = e.liveUnit
    local typing = panel.gold:HasFocus() or panel.silver:HasFocus() or panel.copper:HasFocus()
    if not typing then
        showPrice(price)
    end
    local block = ns.postBlock(e)
    local busy = busyLabel(block)
    if failureFor ~= e.itemID then
        failure = nil
    end
    local warn = not (failure or block)
            and belowVendor(e)
            and ("|cffffcc00Below vendor price (" .. coins(e.vendorUnit) .. " each): vendoring pays more.|r")
        or nil
    local note = not busy and (block or failure or warn) or nil
    panel.note:SetText(note or "")
    panel.note:SetShown(note ~= nil)
    -- the note takes the bottom of the price list, so the listings under it are left out rather than covered
    panel.noteRows = note and math.ceil((panel.note:GetStringHeight() + 10) / TIER_H) or 0
    local tiers, at = paintTiers(e)
    panel.how:SetText(howWorkedOut(e, price, tiers, at))
    ns.postAge()
    local qty = ns.saleQty(e)
    local o = ns.db().opts
    local get = price and math.floor(Logic.netAH(price, o) * qty) or nil
    local deposit = ns.deposit(e)
    panel.vals.get:SetText(coins(get))
    panel.vals.deposit:SetText(coins(deposit))
    local ea = e.vendorUnit and Logic.profitEa(e, o)
    local profit = ea and math.floor(ea * qty + 0.5)
    panel.vals.profit:SetText(profit and ((profit >= 0 and "+" or "-") .. coins(math.abs(profit))) or "-")
    if profit and profit < 0 then
        panel.vals.profit:SetTextColor(1, 0.4, 0.4)
    else
        panel.vals.profit:SetTextColor(0.4, 0.85, 0.4)
    end
    panel.post.text:SetText(busy or "Post")
    panel.post:SetEnabled(block == nil)
    panel.post.text:SetTextColor(unpack(block and Skin.style.dim or Skin.style.accent))
end

-- Post and Skip are also key bindings; a key press is a hardware event, which the auction house asks for.
local NOT_POSTED =
    "Not posted: the auction house did not take it (a scan may be running). It is still queued; try again in a moment."

local function postNow()
    local e = current()
    if not (e and ns.where() == "auction") or ns.postWaiting() then
        return
    end
    local function done(ok)
        if not ok then
            failure, failureFor = NOT_POSTED, e.itemID
            return ns.postRefresh()
        end
        ns.dequeue(e)
        local B = ns.bags
        B.posted = (B.posted or 0) + 1
        B.done = B.done or {}
        B.done[BagLogic.stackKey(e)] = true
        B.chosenNext = nil
        failure = nil
        B.update()
    end
    local res = ns.postOne(e)
    if res == "pending" then
        ns.onPosted(done)
        ns.postRefresh()
    elseif res then
        done(true)
    else
        -- a block is redrawn live and clears itself; kept as a failure it would outlast the scan that caused it
        failure, failureFor = ns.postBlock(e) == nil and ns.postFailure or nil, e.itemID
        ns.postRefresh()
    end
end

StaticPopupDialogs.GOINGFORASONG_POST_LOSS = {
    text = "%s\n\nPosting at this price earns less than selling to a vendor. Post anyway?",
    button1 = "Post anyway",
    button2 = CANCEL,
    OnAccept = function()
        postNow()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

function GoingForASong_Post()
    local e = current()
    if not (e and ns.where() == "auction") then
        return
    end
    if belowVendor(e) then
        StaticPopup_Show(
            "GOINGFORASONG_POST_LOSS",
            (e.name or "This item") .. ": " .. coins(ns.listingFor(e)) .. " each, a vendor pays " .. coins(e.vendorUnit)
        )
        return
    end
    postNow()
end

-- Vendor and Mail take the item off the auction queue and queue it once for that instead.
local function sendTo(act)
    local e = current()
    if not e then
        return
    end
    local d = ns.db()
    Logic.doneOnce(d, e.itemID, "auction")
    Logic.setQueue(d, e.itemID, act)
    ns.bags.chosenNext = nil
    ns.bags.update()
end

function GoingForASong_Skip()
    if current() and ns.bags.skipNext then
        ns.bags.skipNext()
    end
end

local function build()
    local B = ns.bags
    local p = CreateFrame("Frame", "GoingForASongPostPanel", B.frame)
    panel = p
    ns.postPanel = p
    p:SetWidth(W)
    p:EnableMouse(true)
    p.bg = Skin.tex(p, "BACKGROUND", "bg")
    p.bg:SetAllPoints()
    Skin.border(p)
    local topLine = Skin.tex(p, "BORDER", "accent")
    topLine:SetPoint("TOPLEFT")
    topLine:SetPoint("TOPRIGHT")
    topLine:SetHeight(2)
    topLine:SetAlpha(0.6)
    local inner = W - PAD * 2

    p.icon = p:CreateTexture(nil, "ARTWORK")
    p.icon:SetSize(46, 46)
    p.icon:SetPoint("TOPLEFT", PAD, -PAD)
    p.name = Skin.fs(p, 15, "text", "LEFT")
    p.name:SetPoint("LEFT", p.icon, "RIGHT", 10, 0)
    p.name:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
    p.name:SetWordWrap(false)
    p.keepLine = Skin.fs(p, 12, "accent", "LEFT")
    p.keepLine:SetPoint("TOPLEFT", p.icon, "RIGHT", 10, -2)

    -- Quantity and Duration side by side, each with its label above it
    local fieldsY = -(PAD + 46 + GAP)
    local qtyL = label(p, "Quantity", 12)
    qtyL:SetPoint("TOPLEFT", PAD, fieldsY)
    p.qty = editBox(p, 52, 5, BOX_H)
    p.qty:SetPoint("TOPLEFT", qtyL, "BOTTOMLEFT", 0, -4)
    p.qty:SetScript("OnTextChanged", function(self, byUser)
        local e = current()
        if not (byUser and e) then
            return
        end
        local n = tonumber(self:GetText())
        ns.sale(e).qty = n and n > 0 and math.min(n, ns.available(e)) or nil
        ns.postRefresh()
    end)
    local qtyUp = Skin.steps(p.qty, function(d)
        local e = current()
        if not e then
            return
        end
        ns.sale(e).qty = ns.saleQty(e) + d
        p.qty:ClearFocus()
        ns.postRefresh()
    end)
    p.max = button(p, "Max", 44, BOX_H)
    p.max:SetPoint("LEFT", qtyUp, "RIGHT", 4, 0)
    p.max:SetScript("OnClick", function()
        local e = current()
        if e then
            ns.sale(e).qty = nil
            p.qty:ClearFocus()
            ns.postRefresh()
        end
    end)
    tip(p.max, "Max", "Post everything above the amount you keep.")
    local durX = PAD + 52 + 16 + 4 + 44 + 12
    local durL = label(p, "Duration", 12)
    durL:SetPoint("TOPLEFT", durX, fieldsY)
    p.durations = {}
    local segW = (W - PAD - durX) / #DURATIONS
    for i, h in ipairs(DURATIONS) do
        local b = button(p, h .. "h", segW + (i < #DURATIONS and 1 or 0), BOX_H)
        b.hours = h
        b:SetPoint("TOPLEFT", durL, "BOTTOMLEFT", (i - 1) * segW, -4)
        b:SetScript("OnClick", function()
            local e = current()
            if e then
                ns.sale(e).hours = h
                ns.postRefresh()
            end
        end)
        p.durations[i] = b
    end

    -- Price each across the full width, gold wider than silver and copper, each coin inside its box
    local priceL = label(p, "Price each", 12)
    priceL:SetPoint("TOPLEFT", qtyL, "BOTTOMLEFT", 0, -(4 + BOX_H + GAP))
    local share = (inner - 12) / 3.3
    local x = 0
    -- a coin's step carries over, so copper past 99 adds a silver
    for _, part in ipairs({
        { "gold", "g", 6, share * 1.3, 10000 },
        { "silver", "s", 2, share, 100 },
        { "copper", "c", 2, share, 1 },
    }) do
        local eb = editBox(p, part[4] - 16, part[3], BOX_H, 22)
        eb:SetPoint("TOPLEFT", priceL, "BOTTOMLEFT", x, -4)
        x = x + part[4] + 6
        Skin.steps(eb, function(d)
            local e = current()
            if not e then
                return
            end
            local price = (ns.listingFor(e) or 0) + d * part[5]
            ns.sale(e).price = math.max(1, math.min(price, 999999 * 10000 + 9999))
            for _, o in ipairs({ p.gold, p.silver, p.copper }) do
                o:ClearFocus()
            end
            ns.refresh()
        end)
        local icon = eb:CreateTexture(nil, "OVERLAY")
        icon:SetSize(13, 13)
        icon:SetTexture(COIN[part[2]])
        icon:SetPoint("RIGHT", -6, 0)
        eb:SetScript("OnTextChanged", function(_, byUser)
            local e = current()
            if not (byUser and e) then
                return
            end
            ns.sale(e).price = typedPrice()
            ns.refresh()
        end)
        eb:SetScript("OnTabPressed", function(self)
            local order = { p.gold, p.silver, p.copper }
            for i, o in ipairs(order) do
                if o == self then
                    order[i % 3 + 1]:SetFocus()
                end
            end
        end)
        p[part[1]] = eb
    end
    p.how = label(p, "", 11)
    p.how:SetPoint("TOPLEFT", p.gold, "BOTTOMLEFT", 0, -4)
    p.how:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)

    -- bottom up: Skip, Post, then the profit block
    local third = (inner - 12) / 3
    p.skip = button(p, "Skip", third, BOX_H)
    p.skip:SetPoint("BOTTOMLEFT", PAD, PAD)
    p.skip:SetScript("OnClick", GoingForASong_Skip)
    tip(p.skip, "Skip", "Leave this item queued and go to the next.", "GOINGFORASONG_SKIP")
    p.vendor = button(p, "Vendor", third, BOX_H)
    p.vendor:SetPoint("LEFT", p.skip, "RIGHT", 6, 0)
    p.vendor:SetScript("OnClick", function()
        sendTo("vendor")
    end)
    tip(p.vendor, "Vendor", "Take this item off the auction queue and queue it to sell at the next vendor.")
    p.mail = button(p, "Mail", third, BOX_H)
    p.mail:SetPoint("LEFT", p.vendor, "RIGHT", 6, 0)
    p.mail:SetScript("OnClick", function()
        sendTo("mail")
    end)
    tip(p.mail, "Mail", "Take this item off the auction queue and queue it to mail at the next mailbox.")
    p.post = button(p, "Post", inner, 42, 16)
    p.post:SetPoint("BOTTOMLEFT", p.skip, "TOPLEFT", 0, 6)
    p.post:SetScript("OnClick", GoingForASong_Post)
    tip(p.post, "Post", "Put this item up at the price and quantity above.", "GOINGFORASONG_POST")

    p.vals = {}
    local function valRow(key, text, size, role, below, gap)
        local l = label(p, text, size, role)
        l:SetPoint("BOTTOMLEFT", below, "TOPLEFT", 0, gap)
        local v = Skin.fs(p, key == "profit" and 20 or 12, "text", "RIGHT")
        v:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
        v:SetPoint("BOTTOM", l, "BOTTOM")
        p.vals[key] = v
        return l
    end
    local dep = valRow("deposit", "Deposit", 12, "dim", p.post, 12)
    local get = valRow("get", "You get", 12, "dim", dep, 4)
    local profitL = valRow("profit", "Profit over vendor", 13, "text", get, 8)
    profitL:SetTextColor(0.85, 0.72, 0.29)
    p.profitL = profitL

    -- Lowest up fills the height between the price and the profit block
    local list = CreateFrame("Frame", nil, p)
    list:SetPoint("TOPLEFT", p.how, "BOTTOMLEFT", -PAD, -GAP)
    list:SetPoint("RIGHT", p, "RIGHT", 0, 0)
    list:SetPoint("BOTTOM", profitL, "TOP", 0, GAP + 6)
    p.list = list
    for _, side in ipairs({ "TOP", "BOTTOM" }) do
        local l = Skin.tex(list, "BORDER", "border")
        l:SetPoint(side .. "LEFT")
        l:SetPoint(side .. "RIGHT")
        l:SetHeight(1)
    end
    local head = Skin.tex(list, "BACKGROUND", "header")
    head:SetPoint("TOPLEFT", 1, -1)
    head:SetPoint("TOPRIGHT", -1, -1)
    head:SetHeight(HEAD_H)
    local hLow = label(list, "Lowest up", 12, "text")
    hLow:SetPoint("TOPLEFT", 10, -6)
    local hQty = Skin.fs(list, 11, "dim", "RIGHT")
    hQty:SetText("Available")
    hQty:SetPoint("TOPRIGHT", -10, -7)
    local foot = Skin.tex(list, "BORDER", "border")
    foot:SetPoint("BOTTOMLEFT", 0, FOOT_H)
    foot:SetPoint("BOTTOMRIGHT", 0, FOOT_H)
    foot:SetHeight(1)
    p.recheck = button(list, "", 22, 18)
    p.recheck:SetPoint("BOTTOMRIGHT", -10, 3)
    p.recheck.icon = p.recheck:CreateTexture(nil, "ARTWORK")
    p.recheck.icon:SetSize(14, 14)
    p.recheck.icon:SetPoint("CENTER")
    p.recheck.icon:SetTexture("Interface\\Buttons\\UI-RefreshButton")
    p.recheck:SetScript("OnClick", function()
        ns.recheckNext()
    end)
    tip(p.recheck, "Check again", "Ask the auction house for this item's listings now.")
    p.age = Skin.fs(list, 11, "dim", "RIGHT")
    p.age:SetPoint("RIGHT", p.recheck, "LEFT", -6, 0)
    p.more = label(list, "", 11)
    p.more:SetPoint("BOTTOMLEFT", 10, 7)
    p.note = label(list, "", 11)
    p.note:SetPoint("BOTTOMLEFT", 10, FOOT_H + 6)
    p.note:SetPoint("RIGHT", list, "RIGHT", -10, 0)
    p.empty = Skin.fs(list, 13, "dim", "CENTER")
    p.empty:SetPoint("TOPLEFT", 0, -HEAD_H - 14)
    p.empty:SetPoint("TOPRIGHT", 0, -HEAD_H - 14)

    -- as many listing rows as the height leaves room for
    p.tiers = {}
    local function addRow(i)
        local r = CreateFrame("Button", nil, list)
        r:SetHeight(TIER_H)
        r:SetPoint("TOPLEFT", 1, -HEAD_H - 2 - (i - 1) * TIER_H)
        r:SetPoint("RIGHT", list, "RIGHT", -1, 0)
        r.lit = Skin.tex(r, "BACKGROUND", "tabOn")
        r.lit:SetAllPoints()
        r.bar = Skin.tex(r, "ARTWORK", "accent")
        r.bar:SetPoint("TOPLEFT")
        r.bar:SetPoint("BOTTOMLEFT")
        r.bar:SetWidth(3)
        r.hook = r:CreateTexture(nil, "ARTWORK")
        r.hook:SetSize(13, 13)
        r.hook:SetPoint("LEFT", 8, 0)
        r.hook:SetTexture(BAIT_ICON)
        r.price = Skin.fs(r, 12, "text", "LEFT")
        r.price:SetPoint("LEFT", 26, 0)
        r.qty = Skin.fs(r, 12, "text", "RIGHT")
        r.qty:SetPoint("RIGHT", -10, 0)
        -- font strings cannot strike through, so a line is laid over the text
        local function strike(fs)
            local l = r:CreateTexture(nil, "OVERLAY")
            l:SetColorTexture(0.9, 0.9, 0.9, 0.9)
            l:SetHeight(1)
            l:SetPoint("LEFT", fs, "LEFT", -1, 0)
            l:SetPoint("RIGHT", fs, "RIGHT", 1, 0)
            return l
        end
        r.strikeP, r.strikeQ = strike(r.price), strike(r.qty)
        r:SetScript("OnClick", function(self)
            local e = current()
            if not (e and self.tier) then
                return
            end
            ns.pickPrice(e, self.tier.price)
            ns.refresh()
        end)
        r:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if self.tier and self.tier.bait then
                GameTooltip:AddLine("Looks like bait")
                GameTooltip:AddLine(
                    "This listing is far under the next one up, likely placed to drag prices down, so it is not followed. Click it to follow it anyway.",
                    1,
                    1,
                    1,
                    true
                )
            else
                GameTooltip:AddLine("Follow this listing")
                GameTooltip:AddLine("Price this item from this listing instead.", 1, 1, 1, true)
            end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        pool[i] = r
    end
    p.layoutRows = function()
        local h = list:GetHeight()
        local n = h and h > 0 and math.floor((h - HEAD_H - FOOT_H - 4) / TIER_H) or 8
        n = math.max(3, n)
        for i = #pool + 1, n do
            addRow(i)
        end
        p.tiers = {}
        for i, r in ipairs(pool) do
            if i <= n then
                p.tiers[i] = r
            else
                r:Hide()
            end
        end
    end
    p.layoutRows()
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        offset = offset - delta
        ns.postRefresh()
    end)
    list:SetScript("OnSizeChanged", function()
        p.layoutRows()
        ns.postRefresh()
    end)
    p:Hide()
    ns.activity.adopt(p, "auction", "Sell")
end

-- a new live price changes the rows (Auction, Profit, the recommendation), not just the panel
ns.priceChanged = function()
    ns.refresh()
end
ns.onPriceTick = function()
    ns.postAge()
end

function ns.postPanelInit()
    if not panel and ns.bags and ns.bags.frame then
        build()
    end
end
