local _, ns = ...
local Skin, Logic = ns.Skin, ns.Logic

local Buy = {}
ns.buy = Buy

local SIDE_W, PANEL_W = 184, 260
local AT_AH = "At the auction house."
local CATEGORIES = {
    { "Weapons", 2 },
    { "Armor", 4 },
    { "Containers", 1 },
    { "Consumables", 0 },
    { "Trade Goods", 7 },
    { "Ammo", 6 },
    { "Recipes", 9 },
    { "Quest Items", 12 },
    { "Miscellaneous", 15 },
}
local COIN = {
    "Interface\\MoneyFrame\\UI-GoldIcon",
    "Interface\\MoneyFrame\\UI-SilverIcon",
    "Interface\\MoneyFrame\\UI-CopperIcon",
}

local function GR()
    return GoingRate and GoingRate.API
end
local function atAH()
    return ns.where() == "auction"
end

local function iconOf(itemID)
    return C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID) or 134400
end

local function greyed(b, on, tip)
    b.enabled = on
    b:SetAlpha(on and 1 or 0.45)
    b.tip = not on and tip or nil
end

local function tipped(b, label)
    b:SetScript("OnEnter", function(self)
        if not self.tip then
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
        GameTooltip:AddLine(label, 1, 1, 1)
        GameTooltip:AddLine(self.tip, 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

local function linkOf(row)
    if type(row.item) == "string" and row.item:find("|H", 1, true) then
        return row.item
    end
    return row.itemString and select(2, C_Item.GetItemInfo(row.itemString)) or nil
end

function Buy.record(row)
    local price = row.lowestUnitPrice
    local rec = {
        kind = "log",
        itemID = row.itemId,
        link = linkOf(row) or false,
        search = row,
        icon = iconOf(row.itemId),
        quality = row.quality,
        name = row.itemName or ("item " .. tostring(row.itemId)),
        cells = {
            count = row.quantity and tostring(row.quantity) or "",
            ah = price
                    and { Logic.money(price), row.observedAt and ("seen " .. Logic.ago(time() - row.observedAt)) or "" }
                or "|cff8898a8not in the last scan|r",
        },
    }
    rec.onClick = function(r)
        Buy.pick(r)
    end
    return rec
end

local function ageSpan(rows)
    local newest, oldest
    for _, r in ipairs(rows) do
        if r.observedAt then
            newest, oldest = math.max(newest or 0, r.observedAt), math.min(oldest or math.huge, r.observedAt)
        end
    end
    if not newest then
        return ""
    end
    local a, b = Logic.ago(time() - newest), Logic.ago(time() - oldest)
    return a == b and (", " .. a) or (", " .. a .. " to " .. b)
end

local function storedSearch(query)
    if query.text == "" and not query.categories then
        Buy.status:SetText("Type a name or pick a category.")
        return ns.bags.update()
    end
    Buy.status:SetText("Looking through stored prices...")
    local ok, why = GR().FindStored(query, function(rows, totals, message)
        if message then
            return
        end
        Buy.results = {}
        for _, row in ipairs(rows or {}) do
            Buy.results[#Buy.results + 1] = Buy.record(row)
        end
        local shown, all = #Buy.results, totals and totals.matchCount or #Buy.results
        local line = "Prices from the last scan"
            .. ageSpan(rows or {})
            .. ". "
            .. (all > shown and (shown .. " of " .. all .. " shown") or (shown .. " found"))
        if totals and (totals.unnamedCount or 0) > 0 then
            line = line .. "\nSome stored items have no name yet; a full scan adds them."
        end
        Buy.status:SetText(line)
        ns.bags.update()
    end)
    if not ok then
        Buy.status:SetText(why or "Stored prices can't be read now.")
    end
    ns.bags.update()
end

function Buy.search(categoryId)
    local text = Buy.box and Buy.box:GetText() or ""
    Buy.category, Buy.searched = categoryId, true
    Buy.results, Buy.picked = {}, nil
    Buy.paintPanel()
    local query = { text = text, exactMatch = Buy.exact or nil }
    if categoryId then
        query.categories = { { classId = categoryId } }
    end
    if not atAH() then
        return storedSearch(query)
    end
    Buy.status:SetText("Searching...")
    local ok, why = GR().Search(query, function(rows, done, message)
        for _, row in ipairs(rows or {}) do
            Buy.results[#Buy.results + 1] = Buy.record(row)
        end
        if done then
            Buy.status:SetText(message or (#Buy.results .. " found"))
        end
        ns.bags.update()
    end)
    if not ok then
        Buy.status:SetText(why or "The auction house is busy.")
    end
    ns.bags.update()
end

function Buy.searchItem(e)
    local name = e.name or (e.link and e.link:match("%[(.-)%]"))
    if not (name and Buy.box) then
        return
    end
    Buy.box:SetText(name)
    Buy.exact = true
    Buy.search(nil)
end

function Buy.pick(rec)
    Buy.picked, Buy.listings = rec, nil
    Buy.paintPanel()
    if not atAH() then
        return
    end
    GR().GetListings(rec.search.item, function(listings, state)
        if Buy.picked ~= rec then
            return
        end
        Buy.listings = listings or {}
        Buy.listState = state
        Buy.paintPanel()
    end)
end

function Buy.cost(listings, n)
    local total, top, left = 0, 0, n
    for _, l in ipairs(listings or {}) do
        if left <= 0 then
            break
        end
        local take = math.min(left, (l.quantity or 0) - (l.ownedQuantity or 0))
        if take > 0 then
            total, top, left = total + take * l.unitPrice, l.unitPrice, left - take
        end
    end
    return total, top, n - left
end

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
    return rec.search.lowestUnitPrice
            and ("Last seen at " .. Logic.money(rec.search.lowestUnitPrice) .. " each" .. (at and (", " .. Logic.ago(
                time() - at
            )) or "") .. ".")
        or "Not seen in a scan yet."
end

local function headLine(rec, here, ls)
    if not rec then
        return here and "Search, then pick a result to see its listings."
            or "Prices as of the last scan. Buy and Bid work at the auction house."
    elseif not here then
        return seenLine(rec)
    elseif not ls then
        return "Reading its listings..."
    elseif #ls == 0 then
        return "Nobody sells it now."
    end
end

local function commodityLines(p, ls, first, lines)
    p.qty:SetRange(1, math.max(1, available(ls)))
    local n = p.qty.GetValue()
    local total, top, got = Buy.cost(ls, n)
    lines[#lines + 1] = "Price each, lowest first: "
        .. Logic.money(first.unitPrice)
        .. (top ~= first.unitPrice and (", then up to " .. Logic.money(top)) or "")
    lines[#lines + 1] = "Total for " .. got .. ": " .. Logic.money(total)
    Buy.order = { kind = "commodity", itemId = first.itemId, quantity = got, top = top }
    return got > 0
end

local function itemLines(ls, lines)
    local l = cheapest(ls)
    if not l then
        return false, false
    end
    lines[#lines + 1] = "Cheapest: " .. (l.buyoutAmount and Logic.money(l.buyoutAmount) or "bids only")
    lines[#lines + 1] = "Current bid: "
        .. (l.bidAmount and l.bidAmount > 0 and Logic.money(l.bidAmount) or "no bids")
        .. ", lowest bid "
        .. Logic.money(l.minBid or 0)
    Buy.order = { kind = "item", auctionId = l.auctionId, minBid = l.minBid or 0 }
    if Buy.bidFor ~= l.auctionId then
        Buy.bidFor = l.auctionId
        Buy.setBid(l.minBid or 0)
    end
    return l.buyoutAmount ~= nil, true
end

local function paintButtons(p, commodity, here, buyOn, bidOn)
    p.bid:SetShown(not commodity)
    for _, st in ipairs(p.coins) do
        st:SetOn(here and bidOn)
    end
    p.bidLabel:SetShown(not commodity)
    p.bidBtn:SetShown(not commodity)
    greyed(p.buyBtn, buyOn, not here and AT_AH or nil)
    greyed(p.bidBtn, bidOn, not here and AT_AH or nil)
end

function Buy.paintPanel()
    local p = Buy.panel
    if not p then
        return
    end
    local rec = Buy.picked
    local here = atAH()
    p.name:SetText(rec and rec.name or "Pick a result")
    local ls = Buy.listings
    local first = ls and ls[1]
    local commodity = first and first.kind == "commodity"
    p.qty:SetShown(commodity and true or false)
    p.qtyLabel:SetShown(commodity and true or false)
    local lines = { headLine(rec, here, ls) }
    local buyOn, bidOn = false, false
    if here and commodity then
        buyOn = commodityLines(p, ls, first, lines)
    elseif here and first then
        buyOn, bidOn = itemLines(ls, lines)
    end
    p.info:SetText(table.concat(lines, "\n"))
    paintButtons(p, commodity, here, buyOn, bidOn)
end

function Buy.buyNow()
    local o = Buy.order
    if not (o and atAH()) then
        return
    end
    local done = function(ok, message)
        ns.notice(ok and "Bought." or (message or "The auction house said no."))
        if Buy.picked then
            Buy.pick(Buy.picked)
        end
    end
    if o.kind == "commodity" then
        GR().BuyCommodity(o.itemId, o.quantity, o.top, done)
    else
        GR().BuyAuction(o.auctionId, done)
    end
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

function Buy.bidNow()
    local o = Buy.order
    if not (o and o.kind == "item" and atAH()) then
        return
    end
    local amount = Buy.bidAmount()
    if amount < o.minBid then
        return ns.notice("The lowest bid is " .. Logic.money(o.minBid) .. ".")
    end
    GR().PlaceBid(o.auctionId, amount, function(ok, message)
        ns.notice(ok and "Bid placed. If you win, it arrives by mail." or (message or "The auction house said no."))
        if Buy.picked then
            Buy.pick(Buy.picked)
        end
    end)
end

local function buildSearchBox(side)
    local box = CreateFrame("EditBox", nil, side)
    box:SetSize(SIDE_W - 16, 24)
    box:SetPoint("TOPLEFT")
    box:SetAutoFocus(false)
    box:SetTextInsets(6, 6, 0, 0)
    Skin.font(box, 13)
    box.bg = Skin.tex(box, "BACKGROUND", "field")
    box.bg:SetAllPoints()
    Skin.border(box)
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        Buy.exact = nil
        Buy.search(Buy.category)
    end)
    box:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    Buy.box = box
    return box
end

local function buildCategories(side, box)
    local head = Skin.fs(side, 12, "dim", "LEFT")
    head:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -10)
    head:SetText("Categories")
    Buy.cats = {}
    local prev = head
    for i, c in ipairs(CATEGORIES) do
        local b = Skin.button(side, c[1], SIDE_W - 16, 24, 12)
        b:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, i == 1 and -6 or -2)
        b.on = Skin.tex(b, "BORDER", "tabOn")
        b.on:SetAllPoints()
        b.on:Hide()
        b:SetScript("OnClick", function()
            local same = Buy.category == c[2]
            for _, o in ipairs(Buy.cats) do
                o.on:Hide()
            end
            if not same then
                b.on:Show()
            end
            Buy.search(not same and c[2] or nil)
        end)
        Buy.cats[i] = b
        prev = b
    end
    return prev
end

local function buildList(pane)
    Buy.list = ns.PlaceList.new(pane, "gfas:buy", { count = true, ah = true }, PANEL_W, SIDE_W)
    Buy.list.labels = { count = "Available", ah = "Price each" }
    Buy.list.widths = { count = 76 }
    Buy.list.emptyText = function()
        local here = atAH()
        if Buy.searched then
            if Buy.status and Buy.status:GetText() == "Searching..." then
                return "Searching..."
            end
            return here and "Nothing listed for that now."
                or "Nothing for that in the last scan. A full scan adds what it has not seen yet."
        end
        return here and "Type a name and press Enter, or pick a category, to see what is listed now."
            or "Type a name and press Enter, or pick a category, to look through prices from the last scan."
    end
    Buy.list.source = function()
        return Buy.results or {}
    end
end

local function buildPanelTop(pane)
    local p = CreateFrame("Frame", nil, pane)
    p:SetPoint("TOPRIGHT", pane, "TOPRIGHT", -8, -8)
    p:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -8, 8)
    p:SetWidth(PANEL_W - 16)
    p.bg = Skin.tex(p, "BACKGROUND", "bg")
    p.bg:SetAllPoints()
    Skin.border(p)
    p.name = Skin.fs(p, 14, "text", "LEFT")
    p.name:SetPoint("TOPLEFT", p, "TOPLEFT", 10, -10)
    p.name:SetPoint("RIGHT", p, "RIGHT", -10, 0)
    p.name:SetWordWrap(false)
    p.qtyLabel = Skin.fs(p, 12, "dim", "LEFT")
    p.qtyLabel:SetPoint("TOPLEFT", p.name, "BOTTOMLEFT", 0, -12)
    p.qtyLabel:SetText("Quantity")
    p.qty = Skin.stepper(p, 70, 1, 1, function()
        Buy.paintPanel()
    end)
    p.qty:SetPoint("LEFT", p.qtyLabel, "RIGHT", 10, 0)
    p.qty:SetValue(1, true)
    p.info = Skin.fs(p, 12, "text", "LEFT")
    p.info:SetPoint("TOPLEFT", p.qtyLabel, "BOTTOMLEFT", 0, -12)
    p.info:SetPoint("RIGHT", p, "RIGHT", -10, 0)
    return p
end

local function buildBuyButton(p)
    p.buyBtn = Skin.button(p, "Buy", PANEL_W - 36, 30, 14)
    p.buyBtn:SetPoint("TOPLEFT", p.info, "BOTTOMLEFT", 0, -12)
    p.buyBtn:SetScript("OnClick", function(self)
        if self.enabled then
            Buy.buyNow()
        end
    end)
    tipped(p.buyBtn, "Buy")
    p.bidLabel = Skin.fs(p, 12, "dim", "LEFT")
    p.bidLabel:SetPoint("TOPLEFT", p.buyBtn, "BOTTOMLEFT", 0, -14)
    p.bidLabel:SetText("Or bid")
    p.bid = CreateFrame("Frame", nil, p)
    p.bid:SetPoint("TOPLEFT", p.bidLabel, "BOTTOMLEFT", 0, -6)
    p.bid:SetSize(PANEL_W - 36, 22)
end

local function buildBidCoins(p)
    p.coins = {}
    local prev
    for i, most in ipairs({ 99999, 99, 99 }) do
        local st = Skin.stepper(p.bid, i == 1 and 48 or 24, 0, most)
        if prev then
            st:SetPoint("LEFT", prev, "RIGHT", 8, 0)
        else
            st:SetPoint("LEFT", p.bid, "LEFT", 0, 0)
        end
        local coin = p.bid:CreateTexture(nil, "OVERLAY")
        coin:SetSize(13, 13)
        coin:SetTexture(COIN[i])
        coin:SetPoint("LEFT", st, "RIGHT", 2, 0)
        p.coins[i], st.coin = st, coin
        prev = coin
    end
end

local function buildBidButton(p)
    p.bidBtn = Skin.button(p, "Bid", PANEL_W - 36, 26, 13)
    p.bidBtn:SetPoint("TOPLEFT", p.bid, "BOTTOMLEFT", 0, -10)
    p.bidBtn:SetScript("OnClick", function(self)
        if self.enabled then
            Buy.bidNow()
        end
    end)
    tipped(p.bidBtn, "Bid")
    p.note = Skin.fs(p, 11, "dim", "LEFT")
    p.note:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 10, 10)
    p.note:SetPoint("RIGHT", p, "RIGHT", -10, 0)
    p.note:SetText("A bid at or over the buyout buys it. If you win, it arrives by mail.")
end

function Buy.build(pane)
    if Buy.frame then
        return
    end
    local side = CreateFrame("Frame", nil, pane)
    side:SetPoint("TOPLEFT", pane, "TOPLEFT", 8, -8)
    side:SetPoint("BOTTOMLEFT", pane, "BOTTOMLEFT", 8, 8)
    side:SetWidth(SIDE_W - 16)
    Buy.frame = side
    local box = buildSearchBox(side)
    local prev = buildCategories(side, box)
    Buy.status = Skin.fs(side, 11, "dim", "LEFT")
    Buy.status:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -10)
    Buy.status:SetPoint("RIGHT", side, "RIGHT", 0, 0)
    Buy.status:SetText("Type a name and press Enter.")

    buildList(pane)
    local p = buildPanelTop(pane)
    buildBuyButton(p)
    buildBidCoins(p)
    buildBidButton(p)
    Buy.panel = p
    Buy.paintPanel()
end
