local _, ns = ...
local Icons = ns.Icons
local G = ns.InboxLogic

local B = {}
ns.MailBook = B

B.KINDS = {
    { "all", "All Mail" },
    { "sold", "Sold" },
    { "didNotSell", "Did Not Sell" },
    { "cod", "Cash on Delivery" },
    { "moved", "Moved" },
    { "sent", "Sent" },
}

local SSD = SignedSealedDelivered.API

local function own(name)
    return name and name ~= "" and ns.isOwnCharacter(name) or false
end

local function itemText(a, more)
    local name = (a.itemLink and a.itemLink:match("%[(.-)%]")) or (ns.itemInfo(a.itemLink or a.itemId or 0)) or "?"
    local text = name .. " x" .. (a.quantity or 1)
    return more > 0 and (text .. " and " .. more .. " more") or text
end

local function firstOf(atts)
    local first, n = nil, 0
    for _, a in pairs(atts or {}) do
        n = n + 1
        first = first or a
    end
    return first, math.max(0, n - 1)
end

local function itemCount(atts, taken)
    local n = 0
    for _, a in pairs(atts or {}) do
        if not taken or a.takenAt then
            n = n + (a.quantity or 1)
        end
    end
    return n
end

local function codPaidBack(m, received)
    for _, r in ipairs(received) do
        if SSD.SameName(r.senderName or "", m.recipientName or "") and (r.moneyCopper or 0) == m.codCopper then
            if (r.firstSeenAt or r.receivedAt or 0) >= (m.sentAt or 0) then
                return true
            end
        end
    end
    return false
end

local function personEntry(m, dir, who, taken)
    local first, more = firstOf(m.attachments)
    local mine = own(who)
    local cod = (m.codCopper or 0) > 0
    return {
        dir = dir,
        who = who or "?",
        own = mine,
        kind = mine and "moved" or (cod and "cod" or (dir == "out" and "sent" or "received")),
        what = first and itemText(first, more) or "Gold",
        link = first and first.itemLink or false,
        itemID = first and first.itemId or false,
        items = itemCount(m.attachments, taken),
    }
end

local function sentEntry(m, received)
    local e = personEntry(m, "out", m.recipientName, false)
    e.at = m.sentAt or 0
    e.gold = m.moneyCopper or 0
    e.postage = m.postageCopper or 0
    local cod = m.codCopper or 0
    if cod > 0 then
        e.what = e.what
            .. " Cash on Delivery "
            .. Icons.coins(cod)
            .. (codPaidBack(m, received) and "" or ", not paid yet")
    end
    return e
end

local function takenAt(m)
    local at = m.moneyTakenAt
    for _, a in pairs(m.attachments or {}) do
        if a.takenAt and (not at or a.takenAt < at) then
            at = a.takenAt
        end
    end
    return at
end

local function auctionEntry(m, at)
    local a = m.auction
    local sold = a.kind == "sold"
    return {
        at = at,
        dir = "in",
        who = "Auction House",
        kind = sold and "sold" or "didNotSell",
        what = (a.itemName or "?") .. " x" .. (a.quantity or 1) .. (sold and " sold" or " did not sell"),
        itemName = a.itemName,
        itemID = false,
        link = false,
        items = 0,
        gold = sold and (m.moneyCopper or 0) or 0,
        deposit = not sold and G.deposit(m) or 0,
    }
end

local AUCTION_KEPT = { sold = true, expired = true, cancelled = true }

local function receivedEntry(m)
    local at = takenAt(m)
    if not at then
        return nil
    end
    if m.auction then
        return AUCTION_KEPT[m.auction.kind] and auctionEntry(m, at) or nil
    end
    local e = personEntry(m, "in", m.senderName, true)
    e.at = at
    e.gold = m.moneyTakenAt and (m.moneyCopper or 0) or 0
    e.codPaid = m.codCopper or 0
    return e
end

function B.entries(sent, received)
    local out = {}
    for _, m in ipairs(sent or {}) do
        out[#out + 1] = sentEntry(m, received or {})
    end
    for _, m in ipairs(received or {}) do
        out[#out + 1] = receivedEntry(m)
    end
    table.sort(out, function(a, b)
        return a.at > b.at
    end)
    return out
end

function B.spent(e)
    if e.dir == "out" then
        return e.postage + ((e.own or e.gold == 0) and 0 or e.gold)
    end
    return (e.deposit or 0) + (e.codPaid or 0)
end

function B.earned(e)
    if e.own or e.dir == "out" then
        return 0
    end
    return e.gold
end

function B.net(e)
    return B.earned(e) - B.spent(e)
end

function B.totals(entries, from)
    local t = { earned = 0, spent = 0, movedGold = 0, movedItems = 0, sentItems = 0 }
    for _, e in ipairs(entries) do
        if e.at >= from then
            t.spent = t.spent + B.spent(e)
            if e.kind == "sold" then
                t.earned = t.earned + e.gold
            end
            if e.own then
                t.movedGold, t.movedItems = t.movedGold + e.gold, t.movedItems + e.items
            elseif e.dir == "out" then
                t.sentItems = t.sentItems + e.items
            end
        end
    end
    return t
end

function B.matches(e, q)
    return q == "" or e.what:lower():find(q, 1, true) ~= nil or e.who:lower():find(q, 1, true) ~= nil
end
