local _, ns = ...
local Logic, Icons = ns.Logic, ns.Icons

local Buy = {}
ns.buy = Buy

Buy.AT_AH = "At the auction house."
Buy.COLUMN_W = 240

function Buy.GR()
    return GoingRate and GoingRate.API
end
function Buy.atAH()
    return ns.where() == "auction"
end

local function iconOf(itemID)
    return C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID) or 134400
end

local function linkOf(row)
    if type(row.item) == "string" and row.item:find("|H", 1, true) then
        return row.item
    end
    return row.itemString and select(2, C_Item.GetItemInfo(row.itemString)) or nil
end

function Buy.requiredLevel(row)
    if row.requiredLevel then
        return row.requiredLevel
    end
    local api = Buy.GR()
    local facts = api and api.GetItemFacts and api.GetItemFacts(row.item or row.itemId)
    if facts and facts.requiredLevel then
        return facts.requiredLevel
    end
    local req = select(5, C_Item.GetItemInfo(row.itemId))
    return type(req) == "number" and req or nil
end

local function priceCell(row)
    local price = row.lowestUnitPrice
    if not price then
        return "|cff8898a8not in the last scan|r"
    end
    return { Icons.coins(price), row.observedAt and ("seen " .. Logic.ago(time() - row.observedAt)) or "" }
end

function Buy.record(row)
    local req = Buy.requiredLevel(row)
    local rec = {
        kind = "log",
        itemID = row.itemId,
        link = linkOf(row) or false,
        search = row,
        requiredLevel = req or false,
        icon = iconOf(row.itemId),
        quality = row.quality,
        name = row.itemName or ("item " .. tostring(row.itemId)),
        tag = req and req > 1 and ("  |cff8898a8req " .. req .. "|r") or "",
        cells = { count = row.quantity and tostring(row.quantity) or "", ah = priceCell(row) },
    }
    rec.onClick = function(r)
        Buy.pick(r)
    end
    return rec
end

function Buy.groupRecord(search)
    return {
        kind = "log",
        group = true,
        icon = Icons.LIST.searchAll[1],
        quality = 1,
        name = search.text ~= "" and search.text or "any name",
        tag = "  |cff8898a8" .. Buy.describe(search) .. "|r",
        cells = {},
        onClick = function() end,
    }
end

function Buy.keep(search, row)
    if search.minIlvl and (row.itemLevel or 0) < search.minIlvl then
        return false
    end
    if search.maxIlvl and (row.itemLevel or 0) > search.maxIlvl then
        return false
    end
    return not (search.maxPrice and row.lowestUnitPrice and row.lowestUnitPrice > search.maxPrice)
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

local function storedLine(rows, totals, shown)
    local all = totals and totals.matchCount or shown
    local line = "Prices from the last scan"
        .. ageSpan(rows)
        .. ". "
        .. (all > shown and (shown .. " of " .. all .. " shown") or (shown .. " found"))
    if totals and (totals.unnamedCount or 0) > 0 then
        line = line .. "\nSome stored items have no name yet; a full scan adds them."
    end
    return line
end

function Buy.runOne(search, onDone)
    local live = Buy.atAH()
    local query = Buy.queryOf(search, live)
    local got = {}
    local function take(rows)
        for _, row in ipairs(rows or {}) do
            if Buy.keep(search, row) then
                got[#got + 1] = Buy.record(row)
            end
        end
    end
    if not live then
        return Buy.GR().FindStored(query, function(rows, totals, message)
            if not message then
                take(rows)
                onDone(got, storedLine(rows or {}, totals, #got))
            end
        end)
    end
    return Buy.GR().Search(query, function(rows, done, message)
        take(rows)
        if done then
            onDone(got, message or (#got .. " found"))
        end
    end)
end

local function hasWords(search)
    return search.text ~= "" or search.typeKey
end

function Buy.search()
    local search = Buy.current()
    if not hasWords(search) then
        Buy.showStart()
        Buy.status:SetText("Type a name or pick a type.")
        return ns.bags.update()
    end
    Buy.remember(search)
    Buy.showResults()
    Buy.searched, Buy.running = true, false
    Buy.results, Buy.picked = {}, nil
    Buy.paintPanel()
    Buy.status:SetText(Buy.atAH() and "Searching..." or "Looking through stored prices...")
    local ok, why = Buy.runOne(search, function(got, line)
        Buy.results = got
        Buy.status:SetText(line)
        ns.bags.update()
    end)
    if not ok then
        Buy.status:SetText(why or (Buy.atAH() and "The auction house is busy." or "Stored prices can't be read now."))
    end
    ns.bags.update()
end

function Buy.searchItem(e)
    local name = e.name or (e.link and e.link:match("%[(.-)%]"))
    if not (name and Buy.box) then
        return
    end
    Buy.clearFilters()
    Buy.box:SetText(name)
    Buy.setExact(true)
    Buy.search()
end

local function runNext(list, i)
    if not Buy.running or i > #list.searches then
        Buy.running = false
        Buy.paintTop()
        Buy.status:SetText(#Buy.results - #list.searches .. " found across " .. #list.searches .. " searches.")
        return ns.bags.update()
    end
    Buy.progress = { i - 1, #list.searches }
    Buy.status:SetText("Searching " .. i .. " of " .. #list.searches .. ".")
    local search = list.searches[i]
    local ok = Buy.runOne(search, function(got)
        Buy.results[#Buy.results + 1] = Buy.groupRecord(search)
        for _, r in ipairs(got) do
            Buy.results[#Buy.results + 1] = r
        end
        ns.bags.update()
        runNext(list, i + 1)
    end)
    if not ok then
        Buy.running = false
        Buy.paintTop()
        Buy.status:SetText("Stopped at search " .. i .. " of " .. #list.searches .. ".")
    end
end

function Buy.searchAll(list)
    if #list.searches == 0 then
        return
    end
    Buy.showResults(list.name)
    Buy.results, Buy.picked, Buy.searched, Buy.running = {}, nil, true, true
    Buy.paintPanel()
    Buy.paintTop()
    runNext(list, 1)
end

function Buy.stop()
    if not Buy.running then
        return
    end
    Buy.running = false
    if Buy.atAH() and Buy.GR().CancelSearch then
        Buy.GR().CancelSearch()
    end
    Buy.status:SetText("Stopped. What was found so far stays.")
    Buy.paintTop()
    ns.bags.update()
end

function Buy.pick(rec)
    Buy.picked, Buy.listings = rec, nil
    Buy.paintPanel()
    if not Buy.atAH() then
        return
    end
    Buy.GR().GetListings(rec.search.item, function(listings, state)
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

function Buy.tiers(listings, n)
    local out, left = {}, n
    for _, l in ipairs(listings or {}) do
        if left <= 0 then
            break
        end
        local up = (l.quantity or 0) - (l.ownedQuantity or 0)
        if up > 0 then
            local take = math.min(left, up)
            out[#out + 1] = { price = l.unitPrice, take = take, of = up }
            left = left - take
        end
    end
    return out
end

local function afterBuy(ok, message)
    ns.notice(ok and "Bought." or (message or "The auction house said no."))
    if Buy.picked then
        Buy.pick(Buy.picked)
    end
end

function Buy.buyNow()
    local o = Buy.order
    if not (o and Buy.atAH()) then
        return
    end
    if o.kind == "commodity" then
        Buy.GR().BuyCommodity(o.itemId, o.quantity, o.top, afterBuy)
    else
        Buy.GR().BuyAuction(o.auctionId, afterBuy)
    end
end

local function confirmDialog()
    StaticPopupDialogs.GOINGFORASONG_BUY = StaticPopupDialogs.GOINGFORASONG_BUY
        or {
            text = "%s",
            button1 = YES or "Yes",
            button2 = NO or "No",
            OnAccept = function()
                Buy.buyNow()
            end,
            timeout = 0,
            whileDead = true,
            hideOnEscape = true,
        }
end

function Buy.askBuy()
    local o = Buy.order
    if not (o and Buy.atAH()) then
        return
    end
    if not (StaticPopup_Show and StaticPopupDialogs) then
        return Buy.buyNow()
    end
    confirmDialog()
    local name = Buy.picked and Buy.picked.name or "this"
    Buy.asked = "Buy " .. (o.quantity or 1) .. " " .. name .. " for " .. Logic.money(o.total or 0) .. "?"
    StaticPopup_Show("GOINGFORASONG_BUY", Buy.asked)
end

function Buy.bidNow()
    local o = Buy.order
    if not (o and o.kind == "item" and Buy.atAH()) then
        return
    end
    local amount = Buy.bidAmount()
    if amount < o.minBid then
        return ns.notice("The lowest bid is " .. Logic.money(o.minBid) .. ".")
    end
    Buy.GR().PlaceBid(o.auctionId, amount, function(ok, message)
        ns.notice(ok and "Bid placed. If you win, it arrives by mail." or (message or "The auction house said no."))
        if Buy.picked then
            Buy.pick(Buy.picked)
        end
    end)
end
