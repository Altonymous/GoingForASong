local _, ns = ...
local Logic = ns.Logic
local db = ns.db

local function ah() return _G.C_AuctionHouse end
local function modern() local a = ah(); return a and a.PostItem and a.PostCommodity and a.GetItemCommodityStatus end
local function legacy() return _G.StartAuction and _G.ClickAuctionSellItemButton end
local function atAH() return ns.where() == "auction" end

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
    log[#log + 1] = { t = t or time(), from = ns.me, kind = kind, name = name, itemID = itemID or (db().known[name] or {}).itemID,
        count = count or 1, received = received }
end

local function pc(fn, ...)
    if not fn then return nil end
    local ok, v = pcall(fn, ...)
    if ok then return v end
end

-- The server can drop a post with no error (during a full scan), so a post counts only once the auction is
-- created or the item leaves the bag.
local CONFIRM_SECS = 5
local pending

local function leftBag(p)
    local info = p.bag and C_Container.GetContainerItemInfo(p.bag, p.slot)
    return not info or info.itemID ~= p.itemID or (info.stackCount or 1) < p.count
end

local function settle(ok)
    local p = pending
    if not p then return end
    pending = nil
    if ok then
        known(p.name, p.itemID, p.icon, p.quality)
        logAuction("posted", p.name, p.itemID, p.qty)
        if p.clear then p.clear() end
    end
    if p.onDone then p.onDone(ok) end
end

function ns.postWaiting() return pending ~= nil end
function ns.onPosted(fn) if pending then pending.onDone = fn end end

local confirmEvents = CreateFrame("Frame")
for _, ev in ipairs({ "AUCTION_HOUSE_AUCTION_CREATED", "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED",
    "AUCTION_HOUSE_THROTTLED_SYSTEM_READY", "BAG_UPDATE_DELAYED", "AUCTION_HOUSE_CLOSED" }) do
    pcall(confirmEvents.RegisterEvent, confirmEvents, ev)
end
confirmEvents:SetScript("OnEvent", function(_, event)
    if event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        if ns.priceChanged then ns.priceChanged() end
    elseif not pending then return
    elseif event == "AUCTION_HOUSE_AUCTION_CREATED" then settle(true)
    elseif event == "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" then settle(false)
    elseif event == "BAG_UPDATE_DELAYED" then if leftBag(pending) then settle(true) end
    else settle(leftBag(pending)) end
end)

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
            if pending then settle(leftBag(pending)) end
            local bag, slot = loc.bagID or loc.bag, loc.slotIndex or loc.slot
            local info = bag and C_Container.GetContainerItemInfo(bag, slot)
            local p = { name = name, itemID = itemID, icon = pc(C_Item.GetItemIcon, loc), quality = pc(C_Item.GetItemQuality, loc),
                qty = qty, bag = bag, slot = slot, count = info and info.stackCount or 1 }
            pending = p
            C_Timer.After(CONFIRM_SECS, function() if pending == p then settle(leftBag(p)) end end)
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

-- kept on the entry once the game knows; an item whose data is still loading is asked again next time
local function isCommodity(e)
    if e.commodity ~= nil then return e.commodity end
    local a = ah()
    local ok, v = pcall(a.GetItemCommodityStatus, locOf(e))
    local S = Enum.ItemCommodityStatus
    if not ok or v == nil or v == S.Unknown then return false end
    e.commodity = v == S.Commodity
    return e.commodity
end

-- gear differs by item level and suffix, so only commodities share one price across stacks
local function keyOf(e)
    return isCommodity(e) and e.itemID or (e.link or e.itemID)
end

local picked, sale = {}, {}

function ns.pickedPrice(e) return picked[keyOf(e)] end

-- the gamer set this item's price by hand, typed or by picking a listing
function ns.handPriced(e)
    local s = sale[keyOf(e)]
    return (s and s.price) ~= nil or picked[keyOf(e)] ~= nil
end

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

-- An item the gamer wants to hold some of: only the amount above this is posted or mailed, however it was queued.
function ns.keepOf(e)
    return Logic.partProtect(db(), e.itemID, "auction") or 0
end

function ns.available(e)
    local first = (e.stacks and e.stacks[1]) or e
    local n = e.count
    if modern() and isCommodity(first) and ah().GetAvailablePostCount then
        local ok, v = pcall(ah().GetAvailablePostCount, locOf(first))
        if ok and v and v > 0 then n = v end
    end
    return math.max(0, n - ns.keepOf(e))
end

function ns.saleQty(e)
    local q = ns.sale(e).qty or ns.available(e)
    return math.max(1, math.min(q, ns.available(e)))
end

-- Prices of earlier visits: this addon's own record of the lowest price it saw, and Auctionator's daily lows.
local function auctionatorLows(e)
    local first = (e.stacks and e.stacks[1]) or e
    if not (modern() and isCommodity(first)) then return {} end
    local out = {}
    local store = _G.Auctionator and _G.Auctionator.Database
    if not (store and store.GetPriceHistory) then return out end
    local ok, days = pcall(store.GetPriceHistory, store, tostring(e.itemID))
    if not (ok and type(days) == "table") then return out end
    for i = 1, math.min(#days, 30) do
        local low = days[i].minSeen
        if type(low) == "number" and low > 0 then out[#out + 1] = low end
    end
    return out
end

function ns.typicalPrice(e)
    return Logic.typicalPrice(db().priceHist[keyOf(e)], auctionatorLows(e))
end

-- What to list at when nobody is selling the item now: the same price the list shows away from the auction house.
function ns.historyPrice(e)
    return (ns.marketPrice(e.link, e.itemID))
end

-- nobody is selling it, or the auction house never answered: either way there is no live price to follow
local function noLivePrice(state) return state == "none" or state == "failed" end

function ns.usingHistory(e)
    if not noLivePrice((ns.priceState(e))) then return false end
    return Logic.listingPrice(ns.historyPrice(e), db().opts) ~= nil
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

function ns.priceChecked(e) return fresh[keyOf(e)] ~= nil end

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
local RECHECK_SECS = 15

local function changed() if ns.priceChanged then ns.priceChanged() end end

-- seconds since the last answer for this item, or nil while it has none
function ns.priceAge(e)
    local f = fresh[keyOf(e)]
    if f and f.done then return math.max(0, time() - f.done) end
end

local startNext

local function finishCheck(mine, state)
    if current ~= mine then return end
    fresh[mine.key] = { state = state, t = time(), done = time() }
    current = nil
    C_Timer.After(0.3, startNext)
    changed()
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
    fresh[mine.key] = { state = "checking", attempt = id, t = time(), tiers = old and old.tiers, price = old and old.price, done = old and old.done }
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
    if current or #waiting == 0 or not (atAH() and modern()) then return end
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
-- The game's price sort is not to be trusted (item results came back out of order), so they are sorted here.
-- An item listing's buyout is already a price each on Forever, as Auctionator reads it.
local function tiersOf(kind, arg)
    local a = ah()
    local all = {}
    local function add(price, qty, mine)
        if not price or price <= 0 then return end
        all[#all + 1] = { price = price, qty = qty, mine = mine }
    end
    if kind == "commodity" then
        for i = 1, a.GetNumCommoditySearchResults(arg) or 0 do
            local r = a.GetCommoditySearchResultInfo(arg, i)
            if r then add(r.unitPrice, r.quantity or 1, r.containsOwnerItem and true or false) end
        end
    else
        for i = 1, a.GetNumItemSearchResults(arg) or 0 do
            local r = a.GetItemSearchResultInfo(arg, i)
            local qty = r and math.max(1, r.quantity or 1)
            if r and r.buyoutAmount then add(r.buyoutAmount, qty, r.containsOwnerItem and true or false) end
        end
    end
    table.sort(all, function(x, y)
        if x.price ~= y.price then return x.price < y.price end
        return (x.mine and 1 or 0) < (y.mine and 1 or 0)
    end)
    local tiers = {}
    for _, t in ipairs(all) do
        local last = tiers[#tiers]
        if last and last.price == t.price and last.mine == t.mine then last.qty = last.qty + t.qty
        elseif #tiers < MAX_TIERS then tiers[#tiers + 1] = t end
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
    Logic.markBait(tiers, db().opts)
    local lowest
    for _, t in ipairs(tiers) do
        if not t.mine and not t.bait then lowest = t.price break end
    end
    mine.answered = true
    if not lowest then return finishCheck(mine, "none") end
    -- the usual price is read before this check joins the record, so a price is never compared with itself
    local typical = ns.typicalPrice(mine.e)
    Logic.recordPrice(db().priceHist, mine.key, lowest, time())
    fresh[mine.key] = { state = "ready", price = lowest, tiers = tiers, t = time(), done = time(), typical = typical }
    current = nil
    C_Timer.After(0.3, startNext)
    changed()
end

local searchEvents = CreateFrame("Frame")
for _, ev in ipairs({ "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED", "AUCTION_HOUSE_CLOSED" }) do
    pcall(searchEvents.RegisterEvent, searchEvents, ev)
end
searchEvents:SetScript("OnEvent", function(_, event, arg)
    if event == "AUCTION_HOUSE_CLOSED" then
        waiting, current, fresh, picked, sale = {}, nil, {}, {}, {}
        ns.watchedKey, ns.watchedE = nil, nil
    else
        onResults(event == "COMMODITY_SEARCH_RESULTS_UPDATED" and "commodity" or "item", arg)
    end
end)

-- Prices are read from the live auction house, never from the last Auctionator scan.
-- A forced check is one the gamer is waiting on, so it goes ahead of the checks already lined up.
function ns.checkPrice(e, force)
    if not (atAH() and modern()) then return end
    local k = keyOf(e)
    local state = ns.priceState(e)
    if state == "checking" or (state and not force and state ~= "failed" and state ~= "none") then return end
    if current and current.key == k then return end
    for i, w in ipairs(waiting) do
        if keyOf(w) == k then
            if force then table.insert(waiting, 1, table.remove(waiting, i)) end
            return
        end
    end
    local old = fresh[k]
    fresh[k] = { state = "checking", t = time(), tiers = old and old.tiers, price = old and old.price, done = old and old.done }
    table.insert(waiting, force and 1 or #waiting + 1, e)
    startNext()
    changed()
end

-- Only the item posting next is price checked, when it gets there, never ahead: a minute can pass between posts.
function ns.watchNext(e)
    ns.watchedE = e
    local k = e and keyOf(e)
    if k == ns.watchedKey then return end
    ns.watchedKey = k
    if e then ns.checkPrice(e, true) end
end

-- the refresh button: check the item posting next again now
function ns.recheckNext()
    if ns.watchedE then ns.checkPrice(ns.watchedE, true) end
end

-- While it waits to be posted, an answer older than RECHECK_SECS is asked again so the price is never stale.
function ns.priceTick()
    local e = ns.watchedE
    if not (e and atAH()) then return end
    local age = ns.priceAge(e)
    local state = ns.priceState(e)
    if state ~= "checking" and age and age >= RECHECK_SECS then ns.checkPrice(e, true) end
    if ns.onPriceTick then ns.onPriceTick() end
end
C_Timer.NewTicker(1, function() ns.priceTick() end)

function ns.sellRow(e)
    if not (modern() and isCommodity(e)) then return e end
    return ns.stackedRow(e)
end

-- why an item cannot be posted right now, or nil
function ns.postBlock(e)
    if not atAH() then return "Open the auction house to post this item." end
    if e.bound then return "This item is soulbound, so it cannot be posted." end
    if e.damaged then
        return "Repair first" .. (e.repair and (" (" .. Logic.plainMoney(e.repair) .. ")") or "") .. ": damaged gear can't be posted."
    end
    if ns.available(e) <= 0 then return "You asked to keep all of this item, so nothing is above the keep amount." end
    if not (modern() or legacy()) then return "This game version gives this addon no way to post items." end
    if pending then return "Posting... waiting for the auction house to confirm it." end
    if modern() and ah().IsThrottledMessageSystemReady and not ah().IsThrottledMessageSystemReady() then
        return "The auction house is busy (a scan may be running). Try again in a moment."
    end
    if modern() then
        local state, price = ns.priceState(e)
        price = picked[keyOf(e)] or price
        if sale[keyOf(e)] and sale[keyOf(e)].price then return nil end
        if state == "checking" and not price then return "Checking the current auction house price..." end
        if noLivePrice(state) and Logic.listingPrice(ns.historyPrice(e), db().opts) then return nil end
        if state == "none" then return "Nobody is selling this on the auction house and there is no earlier price, so there is nothing to follow. Click Check to look again." end
        if (state ~= "ready" and state ~= "checking") or not Logic.listingPrice(price, db().opts) then return "The auction house price has not been checked yet. Click Check." end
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
        if noLivePrice(state) then return Logic.listingPrice(ns.historyPrice(e), db().opts) end
        -- a re-check under way keeps the price it is checking again
        return (state == "ready" or state == "checking") and Logic.listingPrice(price, db().opts) or nil
    end
    return Logic.listingPrice(e.ahUnit, db().opts)
end

-- One click posts one item. A commodity goes up with all its stacks at once.
function ns.postOne(e)
    ns.postFailure = nil
    local block = ns.postBlock(e)
    if block then ns.postFailure = block return false end
    local first = (e.stacks and e.stacks[1]) or e
    local info = C_Container.GetContainerItemInfo(first.bag, first.slot)
    if not (info and info.itemID == e.itemID and not info.isLocked) then
        ns.postFailure = info and info.isLocked and "the item is locked" or "the item is no longer in that bag slot"
        return false
    end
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
                a.PostItem(loc, hours, posted, nil, unit)
            end
        end)
        if not ok then ns.postFailure = tostring(err) return false end
        local k = keyOf(first)
        local function clear() fresh[k], picked[k], sale[k] = nil, nil, nil end
        if pending then pending.clear = clear return "pending" end
        clear()
    else
        ClearCursor()
        C_Container.PickupContainerItem(first.bag, first.slot)
        ClickAuctionSellItemButton()
        StartAuction(unit * posted, unit * posted, hours, posted, 1)
        ClearCursor()
    end
    return true
end

function ns.dequeue(e)
    if ns.lastPartial then ns.lastPartial = false return end
    local amt = db().queueAmt[e.itemID]
    if amt and amt.auction then
        for _, st in ipairs(e.stacks or { e }) do Logic.spendAmt(db(), st, "auction") end
        return
    end
    local cur, always = Logic.queueOf(db(), e.itemID)
    if cur ~= "auction" or always then return end
    -- a single stack posted leaves the item queued while other stacks of it wait
    if not e.stacks then
        for _, o in ipairs(ns.entries) do
            if o.itemID == e.itemID and (o.bag ~= e.bag or o.slot ~= e.slot) then return end
        end
    end
    Logic.clearOnce(db(), e.itemID, "auction")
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
        end
end

function ns.vendorPriceFor(name, itemID)
    local info = itemID or name
    if not info then return nil end
    local sell = select(11, C_Item.GetItemInfo(info))
    return sell
end

function ns.failWarn(e)
    return Logic.losesOnAuction(e, db())
end
