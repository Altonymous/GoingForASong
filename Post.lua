local _, ns = ...
local Logic, BagLogic, Skin = ns.Logic, ns.BagLogic, ns.Skin

local W, PAD, TIER_H = 300, 14, 18
local DURATIONS = { 2, 8, 24 }
local COIN = {
    g = "Interface\\MoneyFrame\\UI-GoldIcon", s = "Interface\\MoneyFrame\\UI-SilverIcon", c = "Interface\\MoneyFrame\\UI-CopperIcon",
}

local panel
local offset, pool = 0, {}

local function coins(n)
    if not n then return "-" end
    if GetMoneyString then
        local ok, s = pcall(GetMoneyString, math.floor(n + 0.5), true)
        if ok and s then return s end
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
        if body then GameTooltip:AddLine(body, 1, 1, 1, true) end
        if action then GameTooltip:AddLine(keyHint(action)) end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function button(parent, label, w, h, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.bg = Skin.tex(b, "BACKGROUND", "header")
    b.bg:SetAllPoints()
    Skin.border(b)
    b.text = Skin.fs(b, size or 12, "text", "CENTER")
    b.text:SetPoint("CENTER")
    b.text:SetText(label)
    return b
end

local function editBox(parent, w, letters)
    local eb = CreateFrame("EditBox", nil, parent)
    eb:SetSize(w, 22)
    eb:SetAutoFocus(false)
    eb:SetNumeric(true)
    eb:SetMaxLetters(letters)
    eb:SetJustifyH("RIGHT")
    eb:SetTextInsets(4, 4, 0, 0)
    Skin.font(eb, 13)
    eb.bg = Skin.tex(eb, "BACKGROUND", "field")
    eb.bg:SetAllPoints()
    Skin.border(eb)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    return eb
end

local function label(parent, text, size, role)
    local f = Skin.fs(parent, size or 12, role or "dim", "LEFT")
    f:SetText(text)
    return f
end

-- the item the panel is for: whatever posts next, read fresh each time since bag entries are rebuilt on every update
local function current() return ns.bags and ns.bags.postNextE end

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
        if want and t.price == want then return i end
        if not want and not t.mine then return i end
    end
end

local function howWorkedOut(e, price, tiers, at)
    if ns.sale(e).price then return "Typed by you" end
    if ns.usingHistory(e) then
        return e.ahUnit and "From your last Auctionator scan" or "From the last price this addon saw"
    end
    local t = at and tiers[at]
    if not (t and price) then return "" end
    local under = t.price - price
    if under > 0 then return coins(under) .. " under " .. coins(t.price) end
    return "Matching " .. coins(t.price)
end

local function paintTiers(e)
    local tiers = ns.priceTiers(e) or {}
    local state = ns.priceState(e)
    local at = followed(e, tiers)
    local max = #panel.tiers
    offset = math.max(0, math.min(offset, #tiers - max))
    for i, row in ipairs(panel.tiers) do
        local n = i + offset
        local t = tiers[n]
        row.tier = t
        if t then
            local yours = t.mine and "  |cff8898a8yours|r" or ""
            row.price:SetText(coins(t.price) .. yours)
            row.qty:SetText(tostring(t.qty))
            row.lit:SetShown(n == at)
            row:Show()
        else
            row:Hide()
        end
    end
    local none = (state == "none" or state == "failed") and #tiers == 0
    panel.empty:SetShown(none or (#tiers == 0 and state ~= nil))
    panel.empty:SetText(none and "Nobody is selling this right now." or "Checking the auction house...")
    panel.more:SetShown(#tiers > max)
    panel.more:SetText(#tiers > max and ((offset + 1) .. "-" .. math.min(#tiers, offset + max) .. " of " .. #tiers .. ", scroll for more") or "")
    return tiers, at
end

function ns.postAge()
    if not (panel and panel:IsShown()) then return end
    local e = current()
    local age = e and ns.priceAge(e)
    local state = e and ns.priceState(e)
    if state == "checking" then panel.age:SetText("checking...")
    elseif age then panel.age:SetText("checked " .. age .. "s ago")
    else panel.age:SetText("not checked yet") end
end

function ns.postRefresh()
    if not panel then return end
    local B = ns.bags
    local e = current()
    local on = ns.ahOpen and e and B and B.frame and B.frame:IsShown() and not B.offline
    panel:SetShown(on and true or false)
    if not on then return end
    panel:SetHeight(B.frame:GetHeight())
    panel.icon:SetTexture(e.icon)
    local hex = e.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.quality] and ITEM_QUALITY_COLORS[e.quality].hex or "|cffffffff"
    panel.name:SetText(hex .. (e.name or "?") .. "|r")
    local avail = ns.available(e)
    if not panel.qty:HasFocus() then panel.qty:SetText(tostring(ns.saleQty(e))) end
    panel.of:SetText("of " .. avail)
    local hours = ns.saleHours(e)
    for _, b in ipairs(panel.durations) do
        b.bg:SetColorTexture(unpack(b.hours == hours and Skin.style.tabOn or Skin.style.tabOff))
        b.text:SetTextColor(unpack(b.hours == hours and Skin.style.accent or Skin.style.dim))
    end
    local price = ns.listingFor(e)
    local typing = panel.gold:HasFocus() or panel.silver:HasFocus() or panel.copper:HasFocus()
    if not typing then showPrice(price) end
    local tiers, at = paintTiers(e)
    panel.how:SetText(howWorkedOut(e, price, tiers, at))
    ns.postAge()
    local qty = ns.saleQty(e)
    local get = price and math.floor(price * qty * (1 - Logic.AH_CUT)) or nil
    local deposit = ns.deposit(e)
    panel.vals.get:SetText(coins(get))
    panel.vals.deposit:SetText(coins(deposit))
    panel.vals.profit:SetText(get and e.vendorUnit and coins(get - e.vendorUnit * qty) or "-")
    local block = ns.postBlock(e)
    panel.block:SetText(block or "")
    panel.post:SetEnabled(block == nil)
    panel.post.text:SetTextColor(unpack(block and Skin.style.dim or Skin.style.accent))
end

-- Post and Skip are also key bindings; a key press is a hardware event, which the auction house asks for.
function GoingForASong_Post()
    local e = current()
    if not (e and ns.ahOpen) then return end
    if ns.postOne(e) then
        ns.dequeue(e)
        local B = ns.bags
        B.posted = (B.posted or 0) + 1
        B.done = B.done or {}
        B.done[BagLogic.stackKey(e)] = true
        B.chosenNext = nil
        panel.failure:SetText("")
        B.update()
    else
        panel.failure:SetText(ns.postFailure or "")
    end
end

function GoingForASong_Skip()
    if current() and ns.bags.skipNext then ns.bags.skipNext() end
end

local function build()
    local B = ns.bags
    local p = CreateFrame("Frame", "GoingForASongPostPanel", B.frame)
    panel = p
    ns.postPanel = p
    p:SetWidth(W)
    p:SetPoint("TOPLEFT", B.frame, "TOPRIGHT", 4, 0)
    p:EnableMouse(true)
    p.bg = Skin.tex(p, "BACKGROUND", "bg")
    p.bg:SetAllPoints()
    Skin.border(p)

    p.icon = p:CreateTexture(nil, "ARTWORK")
    p.icon:SetSize(32, 32)
    p.icon:SetPoint("TOPLEFT", PAD, -PAD)
    p.name = Skin.fs(p, 14, "text", "LEFT")
    p.name:SetPoint("LEFT", p.icon, "RIGHT", 8, 0)
    p.name:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
    p.name:SetWordWrap(false)

    local qtyL = label(p, "Quantity")
    qtyL:SetPoint("TOPLEFT", p.icon, "BOTTOMLEFT", 0, -16)
    p.qty = editBox(p, 56, 5)
    p.qty:SetPoint("LEFT", qtyL, "LEFT", 70, 0)
    p.qty:SetScript("OnTextChanged", function(self, byUser)
        local e = current()
        if not (byUser and e) then return end
        local n = tonumber(self:GetText())
        ns.sale(e).qty = n and n > 0 and math.min(n, ns.available(e)) or nil
        ns.postRefresh()
    end)
    p.of = label(p, "")
    p.of:SetPoint("LEFT", p.qty, "RIGHT", 6, 0)
    p.max = button(p, "Max", 44, 22)
    p.max:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
    p.max:SetPoint("TOP", p.qty, "TOP")
    p.max:SetScript("OnClick", function()
        local e = current()
        if e then ns.sale(e).qty = nil; p.qty:ClearFocus(); ns.postRefresh() end
    end)

    local durL = label(p, "Duration")
    durL:SetPoint("TOPLEFT", qtyL, "BOTTOMLEFT", 0, -18)
    p.durations = {}
    for i, h in ipairs(DURATIONS) do
        local b = button(p, h .. "h", 48, 22)
        b.hours = h
        b:SetPoint("LEFT", durL, "LEFT", 70 + (i - 1) * 52, 0)
        b:SetScript("OnClick", function()
            local e = current()
            if e then ns.sale(e).hours = h; ns.postRefresh() end
        end)
        p.durations[i] = b
    end

    local priceL = label(p, "Price each")
    priceL:SetPoint("TOPLEFT", durL, "BOTTOMLEFT", 0, -20)
    local last
    for _, part in ipairs({ { "gold", "g", 6, 56 }, { "silver", "s", 2, 30 }, { "copper", "c", 2, 30 } }) do
        local eb = editBox(p, part[4], part[3])
        if last then eb:SetPoint("LEFT", last, "RIGHT", 18, 0) else eb:SetPoint("LEFT", priceL, "LEFT", 70, 0) end
        local icon = p:CreateTexture(nil, "ARTWORK")
        icon:SetSize(13, 13)
        icon:SetTexture(COIN[part[2]])
        icon:SetPoint("LEFT", eb, "RIGHT", 2, 0)
        eb:SetScript("OnTextChanged", function(_, byUser)
            local e = current()
            if not (byUser and e) then return end
            ns.sale(e).price = typedPrice()
            ns.postRefresh()
        end)
        eb:SetScript("OnTabPressed", function(self)
            local order = { p.gold, p.silver, p.copper }
            for i, o in ipairs(order) do if o == self then order[i % 3 + 1]:SetFocus() end end
        end)
        p[part[1]] = eb
        last = eb
    end
    p.how = label(p, "", 11)
    p.how:SetPoint("TOPLEFT", priceL, "BOTTOMLEFT", 70, -12)
    p.how:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)

    local lowL = label(p, "Lowest up", 12, "text")
    lowL:SetPoint("TOPLEFT", priceL, "BOTTOMLEFT", 0, -36)
    local hPrice = label(p, "Price each", 11)
    hPrice:SetPoint("TOPLEFT", lowL, "BOTTOMLEFT", 0, -6)
    local hQty = Skin.fs(p, 11, "dim", "RIGHT")
    hQty:SetText("Available")
    hQty:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
    hQty:SetPoint("TOP", hPrice, "TOP")

    -- the bottom block is anchored from the bottom up so the listings take whatever height is left
    p.skip = button(p, "Skip", W - PAD * 2, 22)
    p.skip:SetPoint("BOTTOMLEFT", PAD, PAD)
    p.skip:SetScript("OnClick", GoingForASong_Skip)
    tip(p.skip, "Skip", "Leave this item queued and move on to the next one.", "GOINGFORASONG_SKIP")
    p.post = button(p, "Post", W - PAD * 2, 36, 16)
    p.post:SetPoint("BOTTOMLEFT", p.skip, "TOPLEFT", 0, 6)
    p.post:SetScript("OnClick", GoingForASong_Post)
    tip(p.post, "Post", "Put this item up at the price and quantity above.", "GOINGFORASONG_POST")
    p.failure = Skin.fs(p, 11, "text", "LEFT")
    p.failure:SetTextColor(1, 0.4, 0.4)
    p.failure:SetPoint("BOTTOMLEFT", p.post, "TOPLEFT", 0, 6)
    p.failure:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
    p.block = label(p, "", 11)
    p.block:SetPoint("BOTTOMLEFT", p.failure, "TOPLEFT", 0, 2)
    p.block:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)

    p.vals = {}
    local below = p.block
    for _, v in ipairs({ { "deposit", "Deposit" }, { "get", "You get" }, { "profit", "Profit" } }) do
        local l = label(p, v[2], 12, v[1] == "profit" and "text" or "dim")
        l:SetPoint("BOTTOMLEFT", below, "TOPLEFT", 0, 6)
        local val = Skin.fs(p, 12, "text", "RIGHT")
        val:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
        val:SetPoint("BOTTOM", l, "BOTTOM")
        p.vals[v[1]] = val
        below = l
    end
    local profitL = label(p, "Profit over vendor", 12, "text")
    profitL:SetPoint("BOTTOMLEFT", below, "TOPLEFT", 0, 10)

    p.age = label(p, "", 11)
    p.age:SetPoint("BOTTOMLEFT", profitL, "TOPLEFT", 0, 14)
    p.recheck = button(p, "", 22, 18)
    p.recheck.icon = p.recheck:CreateTexture(nil, "ARTWORK")
    p.recheck.icon:SetSize(14, 14)
    p.recheck.icon:SetPoint("CENTER")
    p.recheck.icon:SetTexture("Interface\\Buttons\\UI-RefreshButton")
    p.recheck:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
    p.recheck:SetPoint("BOTTOM", p.age, "BOTTOM", 0, -3)
    p.recheck:SetScript("OnClick", function() ns.recheckNext() end)
    tip(p.recheck, "Check again", "Ask the auction house for this item's listings now.")
    p.more = label(p, "", 10)
    p.more:SetPoint("BOTTOMLEFT", p.age, "TOPLEFT", 0, 4)

    p.empty = label(p, "", 12, "text")
    p.empty:SetPoint("TOPLEFT", hPrice, "BOTTOMLEFT", 0, -8)

    -- as many listing rows as the window's height leaves room for
    p.tiers = {}
    local function addRow(i)
        local r = CreateFrame("Button", nil, p)
        r:SetHeight(TIER_H)
        r:SetPoint("TOPLEFT", hPrice, "BOTTOMLEFT", -4, -4 - (i - 1) * TIER_H)
        r:SetPoint("RIGHT", p, "RIGHT", -PAD + 4, 0)
        r.lit = Skin.tex(r, "BACKGROUND", "tabOn")
        r.lit:SetAllPoints()
        r.price = Skin.fs(r, 12, "text", "LEFT")
        r.price:SetPoint("LEFT", 4, 0)
        r.qty = Skin.fs(r, 12, "text", "RIGHT")
        r.qty:SetPoint("RIGHT", -4, 0)
        r:SetScript("OnClick", function(self)
            local e = current()
            if not (e and self.tier) then return end
            ns.pickPrice(e, self.tier.price)
            ns.postRefresh()
        end)
        tip(r, "Follow this listing", "Prices this item from this listing instead.")
        pool[i] = r
    end
    p.layoutRows = function()
        local top = hPrice:GetBottom()
        local bottom = p.more:GetTop()
        local n = (top and bottom) and math.floor((top - bottom - 8) / TIER_H) or 8
        n = math.max(3, n)
        for i = #pool + 1, n do addRow(i) end
        p.tiers = {}
        for i, r in ipairs(pool) do
            if i <= n then p.tiers[i] = r else r:Hide() end
        end
    end
    p.layoutRows()
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, delta)
        offset = offset - delta
        ns.postRefresh()
    end)
    p:SetScript("OnSizeChanged", function() p.layoutRows(); ns.postRefresh() end)
    p:Hide()
end

ns.priceChanged = function() ns.postRefresh() end
ns.onPriceTick = function() ns.postAge() end

function ns.postPanelInit()
    if not panel and ns.bags and ns.bags.frame then build() end
end
