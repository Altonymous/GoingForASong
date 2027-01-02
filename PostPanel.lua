local _, ns = ...
local Skin = ns.Skin

local W, PAD, GAP, TIER_H, BOX_H, HEAD_H, FOOT_H = 300, 14, 14, 18, 28, 24, 24
local BAIT_ICON = "Interface\\AddOns\\GoingForASong\\media\\Bait.png"
local DURATIONS = { 2, 8, 24 }
local COIN = {
    g = "Interface\\MoneyFrame\\UI-GoldIcon",
    s = "Interface\\MoneyFrame\\UI-SilverIcon",
    c = "Interface\\MoneyFrame\\UI-CopperIcon",
}

local pool = {}
local button, editBox = Skin.button, Skin.editBox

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

local function label(parent, text, size, role)
    local f = Skin.fs(parent, size or 12, role or "dim", "LEFT")
    f:SetText(text)
    return f
end

local function current()
    return ns.Post.current()
end

local function buildHeader(p)
    p.icon = p:CreateTexture(nil, "ARTWORK")
    p.icon:SetSize(46, 46)
    p.icon:SetPoint("TOPLEFT", PAD, -PAD)
    p.name = Skin.fs(p, 15, "text", "LEFT")
    p.name:SetPoint("LEFT", p.icon, "RIGHT", 10, 0)
    p.name:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
    p.name:SetWordWrap(false)
    p.keepLine = Skin.fs(p, 12, "accent", "LEFT")
    p.keepLine:SetPoint("TOPLEFT", p.icon, "RIGHT", 10, -2)
end

local function buildQuantity(p, fieldsY)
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
    return qtyL
end

local function buildDurations(p, fieldsY)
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
end

local function priceBox(p, priceL, part, x)
    local eb = editBox(p, part[4] - 16, part[3], BOX_H, 22)
    eb:SetPoint("TOPLEFT", priceL, "BOTTOMLEFT", x, -4)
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
        ns.sale(e).price = ns.Post.typedPrice()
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
    return eb
end

local function buildPrice(p, qtyL, inner)
    local priceL = label(p, "Price each", 12)
    priceL:SetPoint("TOPLEFT", qtyL, "BOTTOMLEFT", 0, -(4 + BOX_H + GAP))
    local share = (inner - 12) / 3.3
    local x = 0
    for _, part in ipairs({
        { "gold", "g", 6, share * 1.3, 10000 },
        { "silver", "s", 2, share, 100 },
        { "copper", "c", 2, share, 1 },
    }) do
        p[part[1]] = priceBox(p, priceL, part, x)
        x = x + part[4] + 6
    end
    p.how = label(p, "", 11)
    p.how:SetPoint("TOPLEFT", p.gold, "BOTTOMLEFT", 0, -4)
    p.how:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
end

local function buildButtons(p, inner)
    local third = (inner - 12) / 3
    p.skip = button(p, "Skip", third, BOX_H)
    p.skip:SetPoint("BOTTOMLEFT", PAD, PAD)
    p.skip:SetScript("OnClick", GoingForASong_Skip)
    tip(p.skip, "Skip", "Leave this item queued and go to the next.", "GOINGFORASONG_SKIP")
    p.vendor = button(p, "Vendor", third, BOX_H)
    p.vendor:SetPoint("LEFT", p.skip, "RIGHT", 6, 0)
    p.vendor:SetScript("OnClick", function()
        ns.Post.sendTo("vendor")
    end)
    tip(p.vendor, "Vendor", "Take this item off the auction queue and queue it to sell at the next vendor.")
    p.mail = button(p, "Mail", third, BOX_H)
    p.mail:SetPoint("LEFT", p.vendor, "RIGHT", 6, 0)
    p.mail:SetScript("OnClick", function()
        ns.Post.sendTo("mail")
    end)
    tip(p.mail, "Mail", "Take this item off the auction queue and queue it to mail at the next mailbox.")
    p.post = button(p, "Post", inner, 42, 16)
    p.post:SetPoint("BOTTOMLEFT", p.skip, "TOPLEFT", 0, 6)
    p.post:SetScript("OnClick", GoingForASong_Post)
    tip(p.post, "Post", "Put this item up at the price and quantity above.", "GOINGFORASONG_POST")
end

local function buildValues(p)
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

    return profitL
end

local function buildListFoot(p, list)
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
end

local function buildList(p, profitL)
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
    buildListFoot(p, list)
    return list
end

local function strike(r, fs)
    local l = r:CreateTexture(nil, "OVERLAY")
    l:SetColorTexture(0.9, 0.9, 0.9, 0.9)
    l:SetHeight(1)
    l:SetPoint("LEFT", fs, "LEFT", -1, 0)
    l:SetPoint("RIGHT", fs, "RIGHT", 1, 0)
    return l
end

local function tierScripts(r)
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
end

local function tierRow(list, i)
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
    r.strikeP, r.strikeQ = strike(r, r.price), strike(r, r.qty)
    tierScripts(r)
    return r
end

local function buildRows(p, list)
    p.tiers = {}
    p.layoutRows = function()
        local h = list:GetHeight()
        local n = h and h > 0 and math.floor((h - HEAD_H - FOOT_H - 4) / TIER_H) or 8
        n = math.max(3, n)
        for i = #pool + 1, n do
            pool[i] = tierRow(list, i)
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
        ns.Post.scroll(delta)
        ns.postRefresh()
    end)
    list:SetScript("OnSizeChanged", function()
        p.layoutRows()
        ns.postRefresh()
    end)
end

local function build()
    local B = ns.bags
    local p = CreateFrame("Frame", "GoingForASongPostPanel", B.frame)
    ns.Post.setPanel(p)
    ns.postPanel = p
    p:SetWidth(W)
    p.bg = Skin.panel(p)
    Skin.accentLine(p)
    local inner = W - PAD * 2

    buildHeader(p)

    local fieldsY = -(PAD + 46 + GAP)
    local qtyL = buildQuantity(p, fieldsY)
    buildDurations(p, fieldsY)

    buildPrice(p, qtyL, inner)

    buildButtons(p, inner)

    local profitL = buildValues(p)

    local list = buildList(p, profitL)

    buildRows(p, list)
    p:Hide()
    ns.activity.adopt(p, "auction", "Sell")
end

ns.PostPanel = { PAD = PAD, TIER_H = TIER_H, build = build }
