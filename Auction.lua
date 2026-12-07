local _, ns = ...
local Logic = ns.Logic
local db = ns.db

local function ah() return _G.C_AuctionHouse end
local function modern() local a = ah(); return a and a.PostItem and a.PostCommodity and a.GetItemCommodityStatus end
local function legacy() return _G.StartAuction and _G.ClickAuctionSellItemButton end

local function known(name, itemID, icon, quality)
    if not name then return end
    local k = db().known[name] or {}
    k.itemID = itemID or k.itemID
    k.icon = icon or k.icon
    k.quality = quality or k.quality
    db().known[name] = k
end

local function logAuction(kind, name, itemID, count, received, t)
    local log = db().auctionLog
    log[#log + 1] = { t = t or time(), kind = kind, name = name, itemID = itemID or (db().known[name] or {}).itemID,
        count = count or 1, received = received }
end

local function pc(fn, ...)
    if not fn then return nil end
    local ok, v = pcall(fn, ...)
    if ok then return v end
end

-- Any listing made on the auction house is counted as posted, whether this addon or the gamer made it.
local hooked
local function hookPosting()
    if hooked then return end
    local a = ah()
    if modern() then
        hooked = true
        local function posted(loc, _, qty)
            local itemID = pc(C_Item.GetItemID, loc)
            local name = pc(C_Item.GetItemName, loc) or (itemID and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID))
            if not name then return end
            known(name, itemID, pc(C_Item.GetItemIcon, loc), pc(C_Item.GetItemQuality, loc))
            logAuction("posted", name, itemID, qty)
        end
        hooksecurefunc(a, "PostItem", posted)
        hooksecurefunc(a, "PostCommodity", posted)
    elseif legacy() and _G.GetAuctionSellItemInfo then
        hooked = true
        hooksecurefunc("StartAuction", function(_, _, _, stackSize, numStacks)
            local name, icon, count, quality = GetAuctionSellItemInfo()
            if not name then return end
            known(name, nil, icon, quality)
            for _ = 1, numStacks or 1 do logAuction("posted", name, nil, stackSize or count) end
        end)
    end
end

function ns.ahShown() hookPosting() end

local FRESH_SECS = 120
local fresh = {}
local waiting, current = {}, nil

local function locOf(e) return ItemLocation:CreateFromBagAndSlot(e.bag, e.slot) end

local function isCommodity(e)
    local a = ah()
    local ok, v = pcall(a.GetItemCommodityStatus, locOf(e))
    return ok and v == Enum.ItemCommodityStatus.Commodity
end

-- gear differs by item level and suffix, so only commodities share one price across stacks
local function keyOf(e)
    return isCommodity(e) and e.itemID or (e.link or e.itemID)
end

local picked, sale = {}, {}

function ns.pickedPrice(e) return picked[keyOf(e)] end

-- choosing a listing sets the price to follow; a price typed in by hand is dropped
function ns.pickPrice(e, price)
    picked[keyOf(e)] = price
    local s = sale[keyOf(e)]
    if s then s.price = nil end
end

-- what the gamer changed for this item before posting: quantity, duration in hours, and a hand-typed price
function ns.sale(e)
    local k = keyOf(e)
    sale[k] = sale[k] or {}
    return sale[k]
end

function ns.available(e)
    local first = (e.stacks and e.stacks[1]) or e
    if modern() and isCommodity(first) and ah().GetAvailablePostCount then
        local ok, n = pcall(ah().GetAvailablePostCount, locOf(first))
        if ok and n and n > 0 then return n end
    end
    return e.count
end

function ns.saleQty(e)
    local q = ns.sale(e).qty or ns.available(e)
    return math.max(1, math.min(q, ns.available(e)))
end

function ns.saleHours(e)
    return ns.sale(e).hours or db().opts.postHours or 8
end

function ns.deposit(e)
    if not modern() then return nil end
    local first = (e.stacks and e.stacks[1]) or e
    local a = ah()
    local code = Logic.POST_HOURS[ns.saleHours(e)] or 2
    local ok, v
    if isCommodity(first) then
        ok, v = pcall(a.CalculateCommodityDeposit, e.itemID, code, ns.saleQty(e))
    else
        ok, v = pcall(a.CalculateItemDeposit, locOf(first), code, ns.saleQty(e))
    end
    return ok and v or nil
end

function ns.priceAttempt(e)
    local f = fresh[keyOf(e)]
    return f and f.attempt
end

function ns.priceTiers(e)
    local f = fresh[keyOf(e)]
    return f and (f.state == "ready" or f.state == "checking") and f.tiers or nil
end

-- state is "ready", "checking", "none" (nobody is selling it) or "failed"; nil when never checked
function ns.priceState(e)
    local f = fresh[keyOf(e)]
    if not f then return nil end
    if f.state == "ready" and time() - f.t > FRESH_SECS then return nil end
    return f.state, f.price
end

local ATTEMPTS, ATTEMPT_SECONDS, EMPTY_PAUSE = 3, 6, 1

local startNext

local function finishCheck(mine, state)
    if current ~= mine then return end
    fresh[mine.key] = { state = state, t = time() }
    current = nil
    if ns.updateUI then ns.updateUI() end
    C_Timer.After(0.3, startNext)
end

local runAttempt

-- An empty answer or no answer is tried again, up to ATTEMPTS times; only then is the item called unlisted or unanswered.
local function retryOrFinish(mine, reason)
    if current ~= mine then return end
    local count = reason .. "s"
    mine[count] = (mine[count] or 0) + 1
    if mine.attempt >= ATTEMPTS then
        return finishCheck(mine, (mine.empties or 0) >= (mine.timeouts or 0) and "none" or "failed")
    end
    C_Timer.After(reason == "empty" and EMPTY_PAUSE or 0.3, function() runAttempt(mine) end)
end

runAttempt = function(mine)
    if current ~= mine then return end
    mine.attempt = (mine.attempt or 0) + 1
    mine.answered = false
    local id = mine.attempt
    local a = ah()
    local old = fresh[mine.key]
    fresh[mine.key] = { state = "checking", attempt = id, t = time(), tiers = old and old.tiers, price = old and old.price }
    if ns.updateUI then ns.updateUI() end
    local function send()
        if current ~= mine or mine.attempt ~= id then return end
        local ready = not a.IsThrottledMessageSystemReady or a.IsThrottledMessageSystemReady()
        local known = not a.GetItemKeyInfo or a.GetItemKeyInfo(mine.itemKey) ~= nil
        if not (ready and known) then return C_Timer.After(0.5, send) end
        pcall(a.SendSearchQuery, mine.itemKey, { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } }, false)
    end
    send()
    C_Timer.After(ATTEMPT_SECONDS, function()
        if current == mine and mine.attempt == id and not mine.answered then retryOrFinish(mine, "timeout") end
    end)
end

startNext = function()
    if current or #waiting == 0 or not (ns.ahOpen and modern()) then return end
    local e = table.remove(waiting, 1)
    local a = ah()
    local k = keyOf(e)
    local okKey, itemKey = pcall(a.GetItemKeyFromItem, locOf(e))
    if not (okKey and itemKey) then
        fresh[k] = { state = "failed", t = time() }
        return startNext()
    end
    current = { e = e, key = k, itemKey = itemKey, commodity = isCommodity(e), attempt = 0 }
    runAttempt(current)
end

local MAX_TIERS = 60

-- the listings found, cheapest first, with equal prices added together: { price, qty, mine }
local function tiersOf(kind, arg)
    local a = ah()
    local tiers = {}
    local function add(price, qty, mine)
        if not price or price <= 0 then return end
        local last = tiers[#tiers]
        if last and last.price == price and last.mine == mine then last.qty = last.qty + qty
        elseif #tiers < MAX_TIERS then tiers[#tiers + 1] = { price = price, qty = qty, mine = mine } end
    end
    if kind == "commodity" then
        for i = 1, a.GetNumCommoditySearchResults(arg) or 0 do
            local r = a.GetCommoditySearchResultInfo(arg, i)
            if r then add(r.unitPrice, r.quantity or 1, r.containsOwnerItem and true or false) end
        end
    else
        for i = 1, a.GetNumItemSearchResults(arg) or 0 do
            local r = a.GetItemSearchResultInfo(arg, i)
            if r then add(r.buyoutAmount, r.quantity or 1, r.containsOwnerItem and true or false) end
        end
    end
    return tiers
end

local function matches(kind, arg, mine)
    if kind == "commodity" then return arg == mine.e.itemID end
    return type(arg) == "table" and arg.itemID == mine.e.itemID
end

local function resultsComplete(kind, arg)
    local a = ah()
    if kind == "commodity" then
        return not a.HasFullCommoditySearchResults or a.HasFullCommoditySearchResults(arg)
    end
    return not a.HasFullItemSearchResults or a.HasFullItemSearchResults(arg)
end

local function onResults(kind, arg)
    local mine = current
    if not mine or (kind == "commodity") ~= mine.commodity or not matches(kind, arg, mine) then return end
    local tiers = tiersOf(kind, arg)
    if #tiers == 0 then
        -- an empty answer only counts once the game says it has every result
        if resultsComplete(kind, arg) and not mine.answered then
            mine.answered = true
            retryOrFinish(mine, "empty")
        end
        return
    end
    local lowest
    for _, t in ipairs(tiers) do
        if not t.mine then lowest = t.price break end
    end
    mine.answered = true
    if not lowest then return finishCheck(mine, "none") end
    fresh[mine.key] = { state = "ready", price = lowest, tiers = tiers, t = time() }
    current = nil
    if ns.updateUI then ns.updateUI() end
    C_Timer.After(0.3, startNext)
end

local searchEvents = CreateFrame("Frame")
for _, ev in ipairs({ "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED", "AUCTION_HOUSE_CLOSED" }) do
    pcall(searchEvents.RegisterEvent, searchEvents, ev)
end
searchEvents:SetScript("OnEvent", function(_, event, arg)
    if event == "AUCTION_HOUSE_CLOSED" then
        waiting, current, fresh, picked, sale = {}, nil, {}, {}, {}
    else
        onResults(event == "COMMODITY_SEARCH_RESULTS_UPDATED" and "commodity" or "item", arg)
    end
end)

-- Prices are read from the live auction house, never from the last Auctionator scan.
function ns.checkPrice(e, force)
    if not (ns.ahOpen and modern()) then return end
    local k = keyOf(e)
    local state = ns.priceState(e)
    if state == "checking" or (state and not force and state ~= "failed" and state ~= "none") then return end
    if current and current.key == k then return end
    for _, w in ipairs(waiting) do if keyOf(w) == k then return end end
    local old = fresh[k]
    fresh[k] = { state = "checking", t = time(), tiers = old and old.tiers, price = old and old.price }
    waiting[#waiting + 1] = e
    startNext()
end

function ns.checkQueuePrices()
    if not (ns.ahOpen and modern()) then return end
    for _, e in ipairs(ns.auctionRows()) do
        local state = ns.priceState(e)
        if state == nil then ns.checkPrice(e) end
    end
end

function ns.sellRow(e)
    if not (modern() and isCommodity(e)) then return e end
    local row = setmetatable({ count = 0, stacks = {} }, { __index = e })
    for _, o in ipairs(ns.entries) do
        if o.itemID == e.itemID and not o.gone then
            row.count = row.count + o.count
            row.stacks[#row.stacks + 1] = o
        end
    end
    return row
end

-- one row per commodity (all its stacks post together) and one per piece of gear
function ns.auctionRows()
    local out, byItem = {}, {}
    for _, e in ipairs(Logic.auctionItems(ns.entries, db())) do
        if modern() and isCommodity(e) then
            local row = byItem[e.itemID]
            if row then
                row.count = row.count + e.count
                row.stacks[#row.stacks + 1] = e
            else
                row = setmetatable({ count = e.count, stacks = { e } }, { __index = e })
                byItem[e.itemID] = row
                out[#out + 1] = row
            end
        else
            out[#out + 1] = e
        end
    end
    return out
end

-- why an item cannot be posted right now, or nil
function ns.postBlock(e)
    if not ns.ahOpen then return "Open the auction house to post this item." end
    if e.bound then return "This item is soulbound, so it cannot be posted." end
    if not (modern() or legacy()) then return "This game version gives this addon no way to post items." end
    if modern() then
        local state, price = ns.priceState(e)
        price = picked[keyOf(e)] or price
        if sale[keyOf(e)] and sale[keyOf(e)].price then return nil end
        if state == "checking" then return "Checking the current auction house price..." end
        if state == "none" then return "Nobody is selling this on the auction house, so there is no price to follow. Click Check to look again." end
        if state ~= "ready" or not Logic.listingPrice(price, db().opts) then return "The auction house price has not been checked yet. Click Check." end
    elseif not Logic.listingPrice(e.ahUnit, db().opts) then
        return "Auctionator has no price for this item yet. Scan the AH first."
    end
    return nil
end

function ns.listingFor(e)
    local own = sale[keyOf(e)]
    if own and own.price then return own.price end
    if modern() then
        local state, price = ns.priceState(e)
        price = picked[keyOf(e)] or price
        return state == "ready" and Logic.listingPrice(price, db().opts) or nil
    end
    return Logic.listingPrice(e.ahUnit, db().opts)
end

-- One click posts one item. A commodity goes up with all its stacks at once.
function ns.postOne(e)
    local why = ns.postBlock(e)
    if why then print("Going for a Song: " .. why) return false end
    local first = (e.stacks and e.stacks[1]) or e
    local info = C_Container.GetContainerItemInfo(first.bag, first.slot)
    if not (info and info.itemID == e.itemID and not info.isLocked) then return false end
    local unit = ns.listingFor(e)
    local hours = Logic.POST_HOURS[ns.saleHours(e)] or 2
    local posted = ns.saleQty(e)
    ns.lastPartial = posted < ns.available(e)
    if modern() then
        local loc = locOf(first)
        local a = ah()
        local ok, err = pcall(function()
            if isCommodity(first) then
                a.PostCommodity(loc, hours, posted, unit)
            else
                a.PostItem(loc, hours, posted, nil, unit * posted)
            end
        end)
        if not ok then
            print("Going for a Song: the game refused to post " .. (e.name or "the item") .. ": " .. tostring(err))
            return false
        end
        fresh[keyOf(first)] = nil
        picked[keyOf(first)] = nil
        sale[keyOf(first)] = nil
    else
        ClearCursor()
        C_Container.PickupContainerItem(first.bag, first.slot)
        ClickAuctionSellItemButton()
        StartAuction(unit * posted, unit * posted, hours, posted, 1)
        ClearCursor()
    end
    print(("Going for a Song: posted %d %s at %s each."):format(posted, e.name or "item", Logic.plainMoney(unit)))
    return true
end

function ns.autoAuction(where)
    local o = db().opts
    local wanted = (where == "mail" and o.mailOffer) or (where == "auction" and o.postOffer)
    if wanted and #Logic.auctionItems(ns.entries, db()) > 0 and ns.showQueue then ns.showQueue(where) end
end

function ns.dequeue(e)
    if ns.lastPartial then ns.lastPartial = false return end
    if db().queue[e.itemID] ~= "once" and db().queue[e.itemID] ~= true then return end
    if e.stacks then db().queue[e.itemID] = nil return end
    for _, o in ipairs(ns.entries) do
        if o.itemID == e.itemID and not o.gone and (o.bag ~= e.bag or o.slot ~= e.slot) then return end
    end
    db().queue[e.itemID] = nil
end

-- Auction mails: "Auction successful: Name (3)" carries the gold, "Auction expired: Name (3)" returns the item.
function ns.scanInbox()
    if not (GetInboxNumItems and GetInboxHeaderInfo) then return end
    local d = db()
    local now = time()
    local seen = d.auctionSeen
    local added = false
    for key, expires in pairs(seen) do
        if expires < now then seen[key] = nil end
    end
    for i = 1, (GetInboxNumItems() or 0) do
        local _, _, _, subject, money, _, daysLeft = GetInboxHeaderInfo(i)
        local kind, name, count = Logic.parseAuctionMail(subject)
        if kind then
            local key = Logic.mailKey(subject, money, daysLeft, now)
            if not Logic.seenMail(seen, key) then
                local arrived = math.floor(now + (daysLeft or 30) * 86400 - 30 * 86400)
                seen[key] = now + (daysLeft or 30) * 86400 + 3600
                local received
                if kind == "sold" then
                    local ok, invoiceType, _, _, bid, buyout, _, consignment = pcall(GetInboxInvoiceInfo, i)
                    if ok and invoiceType == "seller" then
                        local price = (bid and bid > 0) and bid or buyout or 0
                        received = math.max(0, price - (consignment or 0))
                    else
                        received = money or 0
                    end
                else
                    local itemName, itemID, icon = GetInboxItem(i, 1)
                    known(itemName or name, itemID, icon)
                end
                logAuction(kind, name, nil, count, received, arrived)
                added = true
            end
        end
    end
    if added then
        d.auctionLog = Logic.pruneLog(d.auctionLog, now, d.opts, "auction")
        if ns.updateUI then ns.updateUI() end
    end
end

function ns.vendorPriceFor(name, itemID)
    local info = itemID or name
    if not info then return nil end
    local sell = select(11, C_Item.GetItemInfo(info))
    return sell
end

function ns.auctionStatsFor(e)
    local _, by = Logic.auctionStats(db().auctionLog)
    return e.name and by[e.name]
end
