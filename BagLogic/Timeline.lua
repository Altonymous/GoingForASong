local _, ns = ...
local BagLogic = ns.BagLogic

local HOW = {
    vendorSold = "Sold to vendor",
    vendorBoughtBack = "Bought back",
    vendorBought = "Bought from vendor",
    auctionPosted = "Posted",
    auctionSold = "Sold at auction",
    auctionExpired = "Expired",
    auctionCancelled = "Cancelled",
    auctionBought = "Bought",
    mailSent = "Mailed to",
    mailTaken = "Taken from",
    auctionWon = "Won at auction",
    auctionOutbid = "Outbid, refunded",
    codPaid = "Paid Cash on Delivery to",
    bidPlaced = "Bid placed",
}

BagLogic.EVENT_HOW = HOW

local PLACE_WORDS = { vendor = "vendor", auction = "auction house", mail = "mailbox mail" }

local function vendorEvent(source, key, at, eventType, r, money, part)
    return {
        source = source,
        sourceKey = key,
        part = part,
        observedAt = at,
        eventType = eventType,
        place = "vendor",
        itemId = r.itemID,
        itemLink = r.link,
        itemName = r.name,
        quantity = r.count or 1,
        money = money,
    }
end

local function mailItemEvent(m, j, a, eventType, place, money, counterparty)
    return {
        source = "receivedMail",
        sourceKey = m.receivedMailId,
        part = j,
        observedAt = a.takenAt,
        eventType = eventType,
        place = place,
        itemId = a.itemId,
        itemLink = a.itemLink,
        quantity = a.quantity or 1,
        money = money,
        counterparty = counterparty,
    }
end

local function mailMoneyEvent(m, eventType, place, counterparty)
    return {
        source = "receivedMail",
        sourceKey = m.receivedMailId,
        part = "money",
        observedAt = m.moneyTakenAt,
        eventType = eventType,
        place = place,
        quantity = 0,
        money = m.moneyCopper,
        counterparty = counterparty,
    }
end

local function vendorEvents(add, src)
    for i, r in ipairs(src.sold or {}) do
        local key = tostring(r.t) .. ":" .. tostring(r.itemID) .. ":" .. i
        add(vendorEvent("vendorSale", key, r.t, "vendorSold", r, r.total or 0))
        if r.back then
            add(vendorEvent("vendorSale", key, r.back, "vendorBoughtBack", r, -(r.total or 0), 2))
        end
    end
    for i, r in ipairs(src.bought or {}) do
        local key = tostring(r.t) .. ":" .. tostring(r.itemID) .. ":" .. i
        add(vendorEvent("vendorPurchase", key, r.t, "vendorBought", r, -(r.total or 0)))
    end
end

local function postEndEvent(p)
    local sold = p.outcome == "sold"
    return {
        source = "ownAuction",
        sourceKey = p.auctionId or p.postedAt,
        part = 2,
        observedAt = p.endedAt,
        eventType = sold and "auctionSold" or p.outcome == "expired" and "auctionExpired" or "auctionCancelled",
        place = "auction",
        itemId = p.itemId,
        itemName = p.itemName,
        quantity = sold and (p.soldQuantity or p.quantity) or p.quantity or 1,
        money = sold and (p.amountReceived or 0) or 0,
        characterKey = p.character,
    }
end

local function postEvents(add, src)
    for _, p in ipairs(src.posts or {}) do
        add({
            source = "ownAuction",
            sourceKey = p.auctionId or p.postedAt,
            observedAt = p.postedAt,
            eventType = "auctionPosted",
            place = "auction",
            itemId = p.itemId,
            itemName = p.itemName,
            quantity = p.quantity or 1,
            money = -(p.deposit or 0),
            characterKey = p.character,
        })
        local ended = p.outcome and p.endedAt
        if ended then
            add(postEndEvent(p))
        end
    end
end

local function purchaseEvents(add, src)
    for _, b in ipairs(src.purchases or {}) do
        add({
            source = "purchase",
            sourceKey = b.purchaseId or b.purchasedAt,
            observedAt = b.purchasedAt,
            eventType = "auctionBought",
            place = "auction",
            itemId = b.itemId,
            itemName = b.itemName,
            quantity = b.quantity or 1,
            money = -(b.totalPaid or 0),
            counterparty = b.sellerName,
            characterKey = b.character,
        })
    end
end

local function bidEvents(add, src)
    local loggedBids = {}
    for _, b in ipairs(src.bids or {}) do
        add({
            source = "bid",
            sourceKey = b.bidId or b.placedAt,
            observedAt = b.placedAt,
            eventType = "bidPlaced",
            place = "auction",
            itemId = b.itemId,
            itemName = b.itemName,
            quantity = b.quantity or 1,
            money = -(b.amount or 0),
            counterparty = b.sellerName,
            characterKey = b.character,
        })
        local key = tostring(b.itemId) .. ":" .. tostring(b.amount)
        loggedBids[key] = (loggedBids[key] or 0) + 1
    end
    return loggedBids
end

local function sentEvents(add, src)
    for _, m in ipairs(src.sent or {}) do
        local key = m.sendRunId or m.sentAt
        for j, a in ipairs(m.attachments or {}) do
            add({
                source = "sentMail",
                sourceKey = key,
                part = j,
                observedAt = m.sentAt,
                eventType = "mailSent",
                place = "mail",
                itemId = a.itemId,
                itemLink = a.itemLink,
                quantity = a.quantity or 1,
                money = 0,
                counterparty = m.recipientName,
            })
        end
        if (m.moneyCopper or 0) > 0 then
            add({
                source = "sentMail",
                sourceKey = key,
                part = "money",
                observedAt = m.sentAt,
                eventType = "mailSent",
                place = "mail",
                quantity = 0,
                money = -m.moneyCopper,
                counterparty = m.recipientName,
            })
        end
    end
end

local function unloggedPaid(m, loggedBids)
    local paid = m.auction.invoice and m.auction.invoice.bidCopper or 0
    local first = m.attachments and m.attachments[1]
    local key = first and (tostring(first.itemId) .. ":" .. tostring(paid))
    if key and (loggedBids[key] or 0) > 0 then
        loggedBids[key] = loggedBids[key] - 1
        paid = 0
    end
    return paid
end

local function wonEvents(add, m, loggedBids)
    local paid = unloggedPaid(m, loggedBids)
    for j, a in ipairs(m.attachments or {}) do
        if a.takenAt then
            local seller = m.auction.invoice and m.auction.invoice.otherPlayerName or nil
            local ev = mailItemEvent(m, j, a, "auctionWon", "auction", j == 1 and paid > 0 and -paid or 0, seller)
            ev.price = j == 1 and m.auction.invoice and m.auction.invoice.bidCopper or nil
            add(ev)
        end
    end
end

local function firstTakenAt(m)
    local firstTaken
    for _, a in ipairs(m.attachments or {}) do
        if a.takenAt and (not firstTaken or a.takenAt < firstTaken) then
            firstTaken = a.takenAt
        end
    end
    return firstTaken
end

local function plainMailEvents(add, m)
    local firstTaken = firstTakenAt(m)
    if firstTaken and (m.codCopper or 0) > 0 then
        add({
            source = "receivedMail",
            sourceKey = m.receivedMailId,
            part = "cod",
            observedAt = firstTaken,
            eventType = "codPaid",
            place = "mail",
            quantity = 0,
            money = -m.codCopper,
            counterparty = m.senderName,
        })
    end
    for j, a in ipairs(m.attachments or {}) do
        if a.takenAt then
            add(mailItemEvent(m, j, a, "mailTaken", "mail", 0, m.senderName))
        end
    end
    if m.moneyTakenAt and (m.moneyCopper or 0) > 0 then
        add(mailMoneyEvent(m, "mailTaken", "mail", m.senderName))
    end
end

local function receivedEvents(add, src, loggedBids)
    for _, m in ipairs(src.received or {}) do
        local won = m.auction and m.auction.kind == "won"
        if won then
            wonEvents(add, m, loggedBids)
        elseif m.auction and m.auction.kind == "outbid" then
            if m.moneyTakenAt and (m.moneyCopper or 0) > 0 then
                add(mailMoneyEvent(m, "auctionOutbid", "auction"))
            end
        end
        if not m.auction then
            plainMailEvents(add, m)
        end
    end
end

local function newestFirst(a, b)
    if (a.observedAt or 0) ~= (b.observedAt or 0) then
        return (a.observedAt or 0) > (b.observedAt or 0)
    end
    return a.eventId < b.eventId
end

function BagLogic.historyEvents(src)
    local out = {}
    local function add(e)
        e.eventId = e.source .. "|" .. tostring(e.sourceKey) .. "|" .. tostring(e.part or 1)
        e.part = nil
        e.characterKey = e.characterKey or src.me
        out[#out + 1] = e
    end
    vendorEvents(add, src)
    postEvents(add, src)
    purchaseEvents(add, src)
    local loggedBids = bidEvents(add, src)
    sentEvents(add, src)
    receivedEvents(add, src, loggedBids)
    table.sort(out, newestFirst)
    return out
end

local function eventItem(e, info)
    local name, icon, quality
    if e.itemId or e.itemLink then
        name, icon, quality = info(e.itemLink or e.itemId)
    end
    return e.itemId and (e.itemName or name) or "Gold", icon, quality
end

local function eventRow(e, info)
    local name, icon, quality = eventItem(e, info)
    local how = HOW[e.eventType] .. (e.counterparty and (" " .. e.counterparty) or "")
    return {
        kind = "log",
        t = e.observedAt or 0,
        name = name,
        itemID = e.itemId,
        link = e.itemLink,
        icon = e.itemId and icon or 133784,
        quality = quality,
        how = how,
        count = e.itemId and e.quantity or nil,
        gold = e.money ~= 0 and e.money or nil,
        event = e,
    }
end

function BagLogic.eventRows(events, info, place, query, matches)
    local rows = {}
    for _, e in ipairs(events) do
        if not place or e.place == place then
            local row = eventRow(e, info)
            if not query or query == "" or matches(query, row.name or "", row.how .. " " .. PLACE_WORDS[e.place]) then
                rows[#rows + 1] = row
            end
        end
    end
    return rows
end

return BagLogic
