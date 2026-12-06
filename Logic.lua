local _, ns = ...
ns = ns or {}
local Logic = {}
ns.Logic = Logic

Logic.AH_CUT = 0.05
Logic.DEPOSIT_RATE = 0.2

function Logic.defaults()
    return {
        ignore = {}, auto = {}, noAsk = {}, sold = {}, collapsed = {},
        lastTab = "sell", lastScan = nil,
        opts = {
            grayOn = true, autoOnOpen = true,
            keepForever = true, keepNum = 30, keepUnit = "days",
            queueOn = false, limitMode = "percent", limitPercent = 20, limitCopper = 200,
            basis = "item", cutOn = true, safety = false, staleOn = true, staleDays = 3,
            warnSet = true, warnBound = true, warnQuality = 3, warnBoE = false,
            warnValueOn = true, warnValueCopper = 50000,
            openOn = "sell", groupBy = "eui", hideEmpty = true,
            clickLeft = "sell", clickRight = "ignore", clickMiddle = "auto",
            windowScale = 1,
        },
    }
end

function Logic.fillDefaults(db)
    local d = Logic.defaults()
    for k, v in pairs(d) do
        if db[k] == nil then db[k] = v end
    end
    for k, v in pairs(d.opts) do
        if db.opts[k] == nil then db.opts[k] = v end
    end
    return db
end

function Logic.toCopper(g, s, c)
    return (tonumber(g) or 0) * 10000 + (tonumber(s) or 0) * 100 + (tonumber(c) or 0)
end

function Logic.splitCopper(n)
    n = math.max(0, math.floor(tonumber(n) or 0))
    return math.floor(n / 10000), math.floor(n % 10000 / 100), n % 100
end

function Logic.money(n)
    if n == nil then return "|cff888888-|r" end
    local sign = n < 0 and "-" or ""
    local g, s, c = Logic.splitCopper(math.abs(n))
    local parts = {}
    if g > 0 then parts[#parts + 1] = "|cffffd700" .. g .. "g|r" end
    if s > 0 or g > 0 then parts[#parts + 1] = "|cffc0c0c0" .. s .. "s|r" end
    parts[#parts + 1] = "|cffc87533" .. c .. "c|r"
    return sign .. table.concat(parts, " ")
end

function Logic.plainMoney(n)
    local g, s, c = Logic.splitCopper(n)
    if g > 0 then return ("%dg %ds %dc"):format(g, s, c) end
    if s > 0 then return ("%ds %dc"):format(s, c) end
    return c .. "c"
end

function Logic.ago(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    if seconds < 60 then return "just now" end
    local d = math.floor(seconds / 86400)
    local h = math.floor(seconds % 86400 / 3600)
    local m = math.floor(seconds % 3600 / 60)
    if d > 0 then return ("%dd %dh ago"):format(d, h) end
    if h > 0 then return ("%dh %dm ago"):format(h, m) end
    return ("%dm ago"):format(m)
end

-- green under 12 hours, amber under 3 days, red older
function Logic.agoColor(seconds)
    if seconds == nil then return 0.6, 0.6, 0.6 end
    if seconds < 12 * 3600 then return 0.5, 0.84, 0.54 end
    if seconds < 3 * 86400 then return 1, 0.75, 0.3 end
    return 1, 0.45, 0.45
end

Logic.CLICK_ACTIONS = {
    { value = "sell", label = "Sell", tip = "sell" },
    { value = "ignore", label = "Hide this item", tip = "hide this item" },
    { value = "auto", label = "Sell it automatically", tip = "sell it automatically" },
    { value = "none", label = "Do nothing", tip = nil },
}

function Logic.clickAction(opts, button)
    local key = button == "RightButton" and "clickRight" or button == "MiddleButton" and "clickMiddle" or "clickLeft"
    return opts[key] or "none"
end

function Logic.setIgnored(db, itemID, on)
    db.ignore[itemID] = on or nil
    if on then db.auto[itemID] = nil end
end

function Logic.setAuto(db, itemID, on)
    db.auto[itemID] = on or nil
    if on then db.ignore[itemID] = nil end
end

function Logic.count(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

-- AH price after the house cut, per item
function Logic.netAH(ahUnit, opts)
    return ahUnit * (opts.cutOn and (1 - Logic.AH_CUT) or 1)
end

-- the 8-hour deposit, per item; lost when a listing does not sell
function Logic.depositEa(vendorUnit)
    return vendorUnit * Logic.DEPOSIT_RATE
end

function Logic.profitEa(e, opts)
    if not e.ahUnit then return nil end
    local p = Logic.netAH(e.ahUnit, opts) - e.vendorUnit
    if opts.safety then p = p - Logic.depositEa(e.vendorUnit) end
    return p
end

-- share of listings that must sell for the AH to beat the vendor
function Logic.needPct(e, opts)
    if not e.ahUnit then return nil end
    local p = Logic.netAH(e.ahUnit, opts) - e.vendorUnit
    if p <= 0 then return nil end
    local d = Logic.depositEa(e.vendorUnit)
    if d <= 0 then return nil end
    return math.floor(100 * d / (p + d) + 0.5)
end

-- ahAgeDays: whole days since Auctionator saw this item (nil when unknown)
function Logic.queueable(e, db, ahAgeDays)
    local o = db.opts
    if not o.queueOn then return false end
    if db.ignore[e.itemID] or db.auto[e.itemID] then return false end
    if e.inSet or e.bound then return false end
    if not (e.ahUnit and e.ahUnit > 0 and e.vendorUnit and e.vendorUnit > 0) then return false end
    if o.staleOn and ahAgeDays and ahAgeDays > (o.staleDays or 3) then return false end
    local profit = Logic.profitEa(e, o)
    if o.limitMode == "percent" then
        return profit < e.vendorUnit * (o.limitPercent or 0) / 100
    end
    local scale = (o.basis == "stack") and (e.count or 1) or 1
    return profit * scale < (o.limitCopper or 0)
end

function Logic.sellList(entries, db)
    local out = {}
    for _, e in ipairs(entries) do
        if not db.ignore[e.itemID] then out[#out + 1] = e end
    end
    return out
end

function Logic.queueList(entries, db, ageOf)
    local out = {}
    for _, e in ipairs(entries) do
        if Logic.queueable(e, db, ageOf and ageOf(e)) then out[#out + 1] = e end
    end
    return out
end

function Logic.autoTargets(entries, db)
    local out = {}
    for _, e in ipairs(entries) do
        if db.auto[e.itemID] and not e.inSet then out[#out + 1] = { e = e, how = "Auto" } end
    end
    if db.opts.grayOn then
        for _, e in ipairs(entries) do
            if e.quality == 0 and not e.inSet and not db.ignore[e.itemID] and not db.auto[e.itemID] then
                out[#out + 1] = { e = e, how = "Gray" }
            end
        end
    end
    return out
end

-- most valuable item first; stacks of the same item stay together, biggest stack first
function Logic.sortByValue(list)
    local best = {}
    for _, e in ipairs(list) do
        local v = e.vendorUnit * e.count
        if v > (best[e.itemID] or 0) then best[e.itemID] = v end
    end
    table.sort(list, function(a, b)
        if a.itemID ~= b.itemID then
            local av, bv = best[a.itemID], best[b.itemID]
            if av ~= bv then return av > bv end
            local an, bn = a.name or "", b.name or ""
            if an ~= bn then return an < bn end
            return a.itemID < b.itemID
        end
        if a.count ~= b.count then return a.count > b.count end
        if a.bag ~= b.bag then return (a.bag or 0) < (b.bag or 0) end
        return (a.slot or 0) < (b.slot or 0)
    end)
    return list
end

function Logic.sum(list)
    local total = 0
    for _, e in ipairs(list) do total = total + e.vendorUnit * e.count end
    return total
end

local QUALITY_NAMES = { [0] = "Poor", "Common", "Uncommon", "Rare", "Epic", "Legendary" }
Logic.QUALITY_NAMES = QUALITY_NAMES

-- warnings that still need asking about, after the per-item "do not ask again"
function Logic.warnings(e, db)
    local o, out = db.opts, {}
    if e.bound and e.unusable then return out end
    if o.warnSet and e.inSet then
        out[#out + 1] = { key = "set:" .. tostring(e.setNames or ""), kind = "set",
            text = e.setNames and e.setNames ~= "" and ("This item is in your equipment set: " .. e.setNames .. ".") or "This item is in one of your equipment sets." }
    end
    if o.warnBound and e.bound then
        out[#out + 1] = { key = "bound", kind = "bound", text = "This item is soulbound. You can buy it back only until the buyback list moves on." }
    end
    if (o.warnQuality or 0) > 0 and (e.quality or 0) >= o.warnQuality then
        out[#out + 1] = { key = "quality", kind = "quality", text = "This item is " .. QUALITY_NAMES[e.quality] .. " quality." }
    end
    if o.warnBoE and e.boe then
        out[#out + 1] = { key = "boe", kind = "boe", text = "This item is bind on equip. It can still be traded or sold on the AH." }
    end
    if o.warnValueOn and e.vendorUnit * e.count > (o.warnValueCopper or 0) then
        out[#out + 1] = { key = "value", kind = "value", text = "This stack sells to the vendor for " .. Logic.plainMoney(e.vendorUnit * e.count) .. "." }
    end
    local accepted = db.noAsk[e.itemID]
    if accepted then
        local left = {}
        for _, w in ipairs(out) do
            if not accepted[w.key] then left[#left + 1] = w end
        end
        out = left
    end
    return out
end

function Logic.acknowledge(db, itemID, warnings)
    local rec = db.noAsk[itemID] or {}
    for _, w in ipairs(warnings) do rec[w.key] = true end
    db.noAsk[itemID] = rec
end

-- items to show under a category header. categories: ordered list of names or nil
function Logic.groupByCategory(entries, categories, hideEmpty)
    local byName, order = {}, {}
    if categories then
        for i, name in ipairs(categories) do
            byName[name] = { name = name, order = i, items = {} }
            order[#order + 1] = byName[name]
        end
    end
    for _, e in ipairs(entries) do
        local name = e.category or "Other"
        local g = byName[name]
        if not g then
            g = { name = name, order = e.categoryOrder or 999, items = {} }
            byName[name] = g
            order[#order + 1] = g
        end
        g.items[#g.items + 1] = e
    end
    table.sort(order, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.name < b.name
    end)
    if hideEmpty then
        local kept = {}
        for _, g in ipairs(order) do
            if #g.items > 0 then kept[#kept + 1] = g end
        end
        order = kept
    end
    return order
end

local UNIT_SECONDS = { hours = 3600, days = 86400, weeks = 604800, months = 2592000 }
Logic.UNIT_SECONDS = UNIT_SECONDS

function Logic.addSold(db, rec)
    db.sold[#db.sold + 1] = rec
end

function Logic.pruneSold(db, now)
    local o = db.opts
    if o.keepForever then return 0 end
    local limit = (o.keepNum or 30) * (UNIT_SECONDS[o.keepUnit] or 86400)
    local kept, removed = {}, 0
    for _, r in ipairs(db.sold) do
        if now - r.t <= limit then kept[#kept + 1] = r else removed = removed + 1 end
    end
    db.sold = kept
    return removed
end

-- newest first: this session, then earlier today, then one group per day.
-- dayKey(t) returns a sortable day string; label(dayKey) its heading.
function Logic.soldGroups(db, sessionID, now, dayKey, label)
    local groups, byKey = {}, {}
    local today, yesterday = dayKey(now), dayKey(now - 86400)
    local function add(key, title, order, r)
        local g = byKey[key]
        if not g then
            g = { key = key, title = title, order = order, items = {}, total = 0, count = 0 }
            byKey[key] = g
            groups[#groups + 1] = g
        end
        g.items[#g.items + 1] = r
        if not r.back then
            g.total = g.total + (r.total or 0)
            g.count = g.count + 1
        end
    end
    for i = #db.sold, 1, -1 do
        local r = db.sold[i]
        local dk = dayKey(r.t)
        if r.session == sessionID then
            add("session", "This session", 0, r)
        elseif dk == today then
            add("today", "Earlier today", 1, r)
        elseif dk == yesterday then
            add("yesterday", "Yesterday", 2, r)
        else
            add(dk, label(dk), 3, r)
        end
    end
    table.sort(groups, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.key > b.key
    end)
    return groups
end

-- entries in the new vendor buyback list that the old list did not have (matched by item and quantity)
function Logic.newBuybacks(old, new)
    local left = {}
    for _, o in ipairs(old or {}) do
        local k = tostring(o.itemID) .. ":" .. tostring(o.qty)
        left[k] = (left[k] or 0) + 1
    end
    local out = {}
    for _, n in ipairs(new or {}) do
        local k = tostring(n.itemID) .. ":" .. tostring(n.qty)
        if (left[k] or 0) > 0 then left[k] = left[k] - 1 else out[#out + 1] = n end
    end
    return out
end

-- a sale already recorded by this addon in the last few seconds, not yet claimed by a buyback entry
function Logic.findOwnSale(db, itemID, qty, now)
    for i = #db.sold, 1, -1 do
        local r = db.sold[i]
        if now - r.t > 10 then return nil end
        if r.itemID == itemID and r.count == qty and not r.claimed then return r end
    end
end

-- the newest matching sale that was not already bought back
function Logic.markBuyback(db, itemID, qty, now)
    for i = #db.sold, 1, -1 do
        local r = db.sold[i]
        if r.itemID == itemID and not r.back and (qty == nil or r.count == qty) then
            r.back = now
            return r
        end
    end
end

-- ForeverMail subjects: "Auction successful: Name (3)" and "Auction expired: Name (3)"
function Logic.sellStats(history)
    local stats = {}
    for _, m in ipairs(history or {}) do
        local s = m.subject or ""
        local kind, name = s:match("^Auction (%a+): (.+)$")
        if name then
            name = name:gsub("%s*%(%d+%)$", "")
            if kind == "successful" then
                local r = stats[name] or { sold = 0, total = 0 }
                r.sold, r.total = r.sold + 1, r.total + 1
                stats[name] = r
            elseif kind == "expired" then
                local r = stats[name] or { sold = 0, total = 0 }
                r.total = r.total + 1
                stats[name] = r
            end
        end
    end
    return stats
end
