local _, ns = ...
local Buy, Skin, Icons, Logic = ns.buy, ns.Skin, ns.Icons, ns.Logic

Buy.COIN = {
    "Interface\\MoneyFrame\\UI-GoldIcon",
    "Interface\\MoneyFrame\\UI-SilverIcon",
    "Interface\\MoneyFrame\\UI-CopperIcon",
}
local TIER_ROWS = 6

local function available(listings)
    local n = 0
    for _, l in ipairs(listings or {}) do
        n = n + (l.quantity or 0) - (l.ownedQuantity or 0)
    end
    return n
end

local function cheapest(listings)
    for _, l in ipairs(listings or {}) do
        if not l.isMine then
            return l
        end
    end
end

local function seenLine(rec)
    local at = rec.search.observedAt
    if not rec.search.lowestUnitPrice then
        return "Not seen in a scan yet."
    end
    return "Last seen at "
        .. Icons.coins(rec.search.lowestUnitPrice)
        .. " each"
        .. (at and (", " .. Logic.ago(time() - at)) or "")
        .. "."
end

local function headLine(rec, here, ls)
    if not rec then
        return here and "Pick a result to buy it here." or "Prices as of the last scan. Buy works at the auction house."
    elseif not here then
        return seenLine(rec)
    elseif not ls then
        return "Reading its listings..."
    elseif #ls == 0 then
        return "Nobody sells it now."
    end
    return ""
end

local function reqLine(rec)
    local req = rec and rec.requiredLevel
    if not req or req <= 1 then
        return ""
    end
    local me = UnitLevel("player") or 1
    local text = "Requires level " .. req .. " (you are " .. me .. ")"
    return req > me and ("|cffe06060" .. text .. "|r") or text
end

local function paintTiers(p, tiers)
    for i = 1, TIER_ROWS do
        local t, row = tiers[i], p.tiers[i]
        row.price:SetText(t and Icons.coins(t.price) or "")
        row.takes:SetText(t and (t.take .. " of " .. t.of) or "")
    end
    p.tierHead:SetShown(#tiers > 0)
end

local function commodity(p, ls, first)
    p.qty:SetRange(1, math.max(1, available(ls)))
    local n = p.qty.GetValue()
    local total, top, got = Buy.cost(ls, n)
    paintTiers(p, Buy.tiers(ls, n))
    p.total:SetText("Total " .. Icons.coins(total))
    Buy.order = { kind = "commodity", itemId = first.itemId, quantity = got, top = top, total = total }
    return got > 0
end

local function item(p, ls)
    local l = cheapest(ls)
    paintTiers(p, l and l.buyoutAmount and { { price = l.buyoutAmount, take = 1, of = 1 } } or {})
    if not l then
        return false, false
    end
    p.total:SetText(l.buyoutAmount and ("Total " .. Icons.coins(l.buyoutAmount)) or "Bids only")
    p.bidLine:SetText(
        "Current bid: "
            .. (l.bidAmount and l.bidAmount > 0 and Icons.coins(l.bidAmount) or "none")
            .. ", lowest "
            .. Icons.coins(l.minBid or 0)
    )
    Buy.order = { kind = "item", auctionId = l.auctionId, minBid = l.minBid or 0, total = l.buyoutAmount, quantity = 1 }
    if Buy.bidFor ~= l.auctionId then
        Buy.bidFor = l.auctionId
        Buy.setBid(l.minBid or 0)
    end
    return l.buyoutAmount ~= nil, true
end

local function paintBid(p, show, here, bidOn)
    for _, w in ipairs({ p.bidLine, p.bidLabel, p.bid, p.bidBtn }) do
        w:SetShown(show)
    end
    for _, st in ipairs(p.coins) do
        st:SetOn(here and bidOn)
    end
    Icons.dim(p.bidBtn, not (here and bidOn), not here and Buy.AT_AH or false)
end

local function paintHead(p, rec, here, ls, isCommodity)
    p.name:SetText(rec and (ns.BagWin.qualityHex(rec.quality) .. rec.name .. "|r") or "")
    p.req:SetText(reqLine(rec))
    p.head:SetText(headLine(rec, here, ls))
    p.qty:SetShown(isCommodity)
    p.qtyLabel:SetShown(isCommodity)
    p.total:SetText("")
    paintTiers(p, {})
    Buy.order = nil
end

function Buy.paintPanel()
    local p = Buy.panel
    if not p then
        return
    end
    local rec, here, ls = Buy.picked, Buy.atAH(), Buy.listings
    local first = ls and ls[1]
    local isCommodity = first and first.kind == "commodity" or false
    paintHead(p, rec, here, ls, isCommodity)
    local buyOn, bidOn = false, false
    if here and isCommodity then
        buyOn = commodity(p, ls, first)
    elseif here and first then
        buyOn, bidOn = item(p, ls)
    end
    paintBid(p, here and first and not isCommodity or false, here, bidOn)
    Icons.dim(p.buyBtn, not buyOn, not here and Buy.AT_AH or false)
end

function Buy.setBid(copper)
    local c = Buy.panel.coins
    c[1]:SetValue(math.floor(copper / 10000), true)
    c[2]:SetValue(math.floor(copper % 10000 / 100), true)
    c[3]:SetValue(copper % 100, true)
end

function Buy.bidAmount()
    local c = Buy.panel.coins
    return c[1].GetValue() * 10000 + c[2].GetValue() * 100 + c[3].GetValue()
end

local function text(p, size, role, anchor, y)
    local fs = Skin.fs(p, size, role, "LEFT")
    fs:SetPoint("TOPLEFT", anchor, anchor == p and "TOPLEFT" or "BOTTOMLEFT", anchor == p and 10 or 0, y)
    fs:SetPoint("RIGHT", p, "RIGHT", -10, 0)
    return fs
end

local function buildTiers(p, anchor)
    p.tierHead = CreateFrame("Frame", nil, p)
    p.tierHead:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -10)
    p.tierHead:SetPoint("RIGHT", p, "RIGHT", -10, 0)
    p.tierHead:SetHeight(16)
    local a = Skin.fs(p.tierHead, 11, "dim", "LEFT")
    a:SetPoint("LEFT")
    a:SetText("Price")
    local b = Skin.fs(p.tierHead, 11, "dim", "RIGHT")
    b:SetPoint("RIGHT")
    b:SetText("Takes")
    p.tiers = {}
    local prev = p.tierHead
    for i = 1, TIER_ROWS do
        local row = CreateFrame("Frame", nil, p)
        row:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -2)
        row:SetPoint("RIGHT", p, "RIGHT", -10, 0)
        row:SetHeight(14)
        row.price = Skin.fs(row, 12, "text", "LEFT")
        row.price:SetPoint("LEFT")
        row.takes = Skin.fs(row, 12, "text", "RIGHT")
        row.takes:SetPoint("RIGHT")
        p.tiers[i], prev = row, row
    end
    return prev
end

local function buildBid(p)
    p.bidLine = text(p, 11, "dim", p.total, -14)
    p.bidLabel = text(p, 12, "dim", p.bidLine, -6)
    p.bidLabel:SetText("Or bid")
    p.bid = CreateFrame("Frame", nil, p)
    p.bid:SetPoint("TOPLEFT", p.bidLabel, "BOTTOMLEFT", 0, -6)
    p.bid:SetSize(Buy.COLUMN_W - 60, 22)
    p.coins = {}
    local prev
    for i, most in ipairs({ 99999, 99, 99 }) do
        local st = Skin.stepper(p.bid, i == 1 and 44 or 22, 0, most)
        st:SetPoint("LEFT", prev or p.bid, prev and "RIGHT" or "LEFT", prev and 6 or 0, 0)
        local coin = p.bid:CreateTexture(nil, "OVERLAY")
        coin:SetSize(13, 13)
        coin:SetTexture(Buy.COIN[i])
        coin:SetPoint("LEFT", st, "RIGHT", 2, 0)
        p.coins[i], st.coin = st, coin
        prev = coin
    end
    p.bidBtn = Icons.button(p, "bid")
    p.bidBtn:SetPoint("LEFT", p.bid, "RIGHT", 4, 0)
    p.bidBtn:SetScript("OnClick", Buy.bidNow)
end

function Buy.buildColumn(pane, topY)
    local p = CreateFrame("Frame", nil, pane)
    p:SetPoint("TOPRIGHT", pane, "TOPRIGHT", -8, topY)
    p:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -8, 8)
    p:SetWidth(Buy.COLUMN_W - 16)
    Skin.tex(p, "BACKGROUND", "bg"):SetAllPoints()
    Skin.border(p)
    p.name = text(p, 14, "text", p, -10)
    p.name:SetWordWrap(false)
    p.req = text(p, 12, "text", p.name, -4)
    p.head = text(p, 12, "dim", p.req, -8)
    p.qtyLabel = text(p, 12, "text", p.head, -8)
    p.qtyLabel:SetText("Buy")
    p.qty = Skin.stepper(p, 50, 1, 1, function()
        Buy.paintPanel()
    end)
    p.qty:SetPoint("LEFT", p.qtyLabel, "LEFT", 34, 0)
    p.qty:SetValue(1, true)
    p.total = text(p, 13, "text", buildTiers(p, p.qtyLabel), -10)
    buildBid(p)
    p.buyBtn = Icons.button(p, "buy", { main = true })
    p.buyBtn:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -10, 10)
    p.buyBtn:SetScript("OnClick", Buy.askBuy)
    Buy.panel = p
    return p
end
