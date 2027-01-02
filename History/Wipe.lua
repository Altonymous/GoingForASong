local _, ns = ...

local function plural(n, one, many)
    return n .. " " .. (n == 1 and one or many)
end

local function auctionOptions(kind)
    return { kind = kind, character = SignedSealedDelivered.API.FullName("player") }
end

ns.historyWipe = {
    vendor = {
        preview = function()
            local d = ns.db()
            return plural(#(d.sold or {}), "sale", "sales")
                .. " and "
                .. plural(#(d.bought or {}), "purchase", "purchases")
        end,
        run = function()
            ns.bags.clearHistory()
        end,
    },
    auction = {
        preview = function()
            local API = GoingRate.API
            local own = API.PreviewClear(auctionOptions("own")) or {}
            local bought = API.PreviewClear(auctionOptions("purchases")) or {}
            return plural(own.ownAuctions or 0, "auction", "auctions")
                .. " and "
                .. plural((bought.purchases or 0) + (bought.bids or 0), "purchase", "purchases")
        end,
        run = function()
            GoingRate.API.Clear(auctionOptions("own"))
            GoingRate.API.Clear(auctionOptions("purchases"))
        end,
    },
}
