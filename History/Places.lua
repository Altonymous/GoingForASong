local _, ns = ...
local Board, Icons = ns.HistoryBoard, ns.Icons

local AUCTION = {
    auctionSold = { "sold", "out", " sold" },
    auctionExpired = { "didNotSell", "back", " did not sell" },
    auctionCancelled = { "cancelled", "back", " cancelled" },
    auctionBought = { "bought", "in", " bought" },
    auctionWon = { "bought", "in", " won" },
    bidPlaced = { "bought", "out", " bid" },
    auctionOutbid = { "bought", "back", " outbid, refunded" },
}

local VENDOR = {
    vendorSold = { "sold", "out", " sold" },
    vendorBought = { "bought", "in", " bought" },
    vendorBoughtBack = { "boughtBack", "back", " bought back" },
}

local function entry(e, how, money)
    local name = e.itemId and (e.itemName or ns.itemInfo(e.itemLink or e.itemId)) or "Gold"
    return {
        at = e.observedAt or 0,
        kind = how[1],
        dir = how[2],
        what = (name or "") .. how[3],
        itemID = e.itemId,
        link = e.itemLink,
        count = e.itemId and e.quantity or nil,
        money = money,
        price = e.price,
    }
end

local function mine(place)
    local out = {}
    for _, e in ipairs(ns.historyEvents()) do
        if e.place == place then
            out[#out + 1] = e
        end
    end
    return out
end

local function auctionEntries()
    local events, deposits, out = mine("auction"), {}, {}
    for _, e in ipairs(events) do
        if e.eventType == "auctionPosted" and e.sourceKey ~= nil then
            deposits[e.sourceKey] = -(e.money or 0)
        end
    end
    for _, e in ipairs(events) do
        local how = AUCTION[e.eventType]
        if how then
            local lost = how[2] == "back" and e.source == "ownAuction" and e.sourceKey ~= nil
            out[#out + 1] = entry(e, how, lost and -(deposits[e.sourceKey] or 0) or e.money or 0)
        end
    end
    return out
end

local function vendorEntries()
    local out = {}
    for _, e in ipairs(mine("vendor")) do
        local how = VENDOR[e.eventType]
        if how then
            out[#out + 1] = entry(e, how, e.money or 0)
        end
    end
    return out
end

local function moneyCell(e)
    if e.money == 0 and (e.price or 0) > 0 then
        return { "|cff8898a8" .. Icons.coins(e.price) .. "|r", "paid when bid" }
    end
    return Board.amount(e.money)
end

local function entryRow(e)
    local _, icon, quality = ns.itemInfo(e.link or e.itemID or 0)
    return {
        kind = "log",
        indent = 16,
        icon = e.itemID and icon or 133784,
        quality = quality or 1,
        link = e.link or false,
        itemID = e.itemID or false,
        name = date("%H:%M", e.at) .. "  " .. e.what,
        cells = { count = e.count and ("x" .. e.count) or "", profit = moneyCell(e) },
        onClick = function() end,
    }
end

local function matches(e, q)
    return q == "" or e.what:lower():find(q, 1, true) ~= nil
end

local function net(e)
    return e.money
end

local function sumOf(all, from, kinds)
    local n = 0
    for _, e in ipairs(all) do
        if e.at >= from and kinds[e.kind] then
            n = n + e.money
        end
    end
    return n
end

local function line(label, n)
    local amount = Board.amount(n)
    return label .. "  " .. (amount == "" and "0" or amount)
end

local function board(key, cfg)
    cfg.key = key
    cfg.sums = #cfg.totals
    cfg.filterHint = "Filter by item"
    cfg.emptyHead = "No history yet"
    cfg.cols = { count = true, profit = true }
    cfg.labels = { count = "Count", profit = "Gold" }
    cfg.widths = { count = 64, profit = 160 }
    cfg.entryRow, cfg.matches, cfg.net = entryRow, matches, net
    function cfg.sumLines(all, from)
        local out = {}
        for i, t in ipairs(cfg.totals) do
            out[i] = t[2] and line(t[1], sumOf(all, from, t[2])) or (t[1] .. "  not recorded yet")
        end
        return out
    end
    return Board.new(cfg)
end

ns.auctionHistory = board("auction", {
    kinds = {
        { "all", "All Activity" },
        { "sold", "Sold" },
        { "didNotSell", "Did Not Sell" },
        { "cancelled", "Cancelled" },
        { "bought", "Bought" },
    },
    emptyLine = "What you buy and sell here shows on this screen.",
    entries = auctionEntries,
    totals = {
        { "Sold", { sold = true } },
        { "Bought", { bought = true } },
        { "Deposits not returned", { didNotSell = true, cancelled = true } },
    },
})

ns.vendorHistory = board("vendor", {
    kinds = {
        { "all", "All Activity" },
        { "sold", "Sold" },
        { "bought", "Bought" },
        { "boughtBack", "Bought Back" },
    },
    emptyLine = "What you buy and sell at vendors shows on this screen.",
    entries = vendorEntries,
    totals = {
        { "Sold", { sold = true } },
        { "Bought", { bought = true, boughtBack = true } },
        { "Repairs" },
    },
})
