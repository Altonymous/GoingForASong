local _, ns = ...
local Logic = ns.Logic

function Logic.splitCopper(n)
    n = math.max(0, math.floor(tonumber(n) or 0))
    return math.floor(n / 10000), math.floor(n % 10000 / 100), n % 100
end

function Logic.money(n)
    if n == nil then
        return "|cff888888-|r"
    end
    local sign = n < 0 and "-" or ""
    local g, s, c = Logic.splitCopper(math.abs(n))
    local parts = {}
    if g > 0 then
        parts[#parts + 1] = "|cffffd700" .. g .. "g|r"
    end
    if s > 0 or g > 0 then
        parts[#parts + 1] = "|cffc0c0c0" .. s .. "s|r"
    end
    parts[#parts + 1] = "|cffc87533" .. c .. "c|r"
    return sign .. table.concat(parts, " ")
end

function Logic.plainMoney(n)
    local g, s, c = Logic.splitCopper(n)
    if g > 0 then
        return ("%dg %ds %dc"):format(g, s, c)
    end
    if s > 0 then
        return ("%ds %dc"):format(s, c)
    end
    return c .. "c"
end

function Logic.loss(n)
    return "|cffe06060-" .. Logic.plainMoney(math.abs(n)) .. "|r"
end

function Logic.ago(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    if seconds < 60 then
        return "just now"
    end
    local d = math.floor(seconds / 86400)
    local h = math.floor(seconds % 86400 / 3600)
    local m = math.floor(seconds % 3600 / 60)
    if d > 0 then
        return ("%dd %dh ago"):format(d, h)
    end
    if h > 0 then
        return ("%dh %dm ago"):format(h, m)
    end
    return ("%dm ago"):format(m)
end

function Logic.count(t)
    local n = 0
    for _ in pairs(t) do
        n = n + 1
    end
    return n
end

function Logic.netAH(ahUnit, opts)
    return ahUnit * (opts.cutOn and (1 - Logic.AH_CUT) or 1)
end

function Logic.depositEa(vendorUnit)
    return vendorUnit * Logic.DEPOSIT_RATE
end

function Logic.unitPrice(e)
    return e.liveUnit or e.ahUnit
end

function Logic.profitEa(e, opts)
    local unit = Logic.unitPrice(e)
    if not unit then
        return nil
    end
    local p = Logic.netAH(unit, opts) - e.vendorUnit - (e.repair or 0) / math.max(1, e.count or 1)
    if opts.safety then
        p = p - Logic.depositEa(e.vendorUnit)
    end
    return p
end

Logic.STALE_UNITS = { minutes = 60, hours = 3600, days = 86400, weeks = 604800 }

function Logic.staleSeconds(o)
    return (o.staleNum or 3) * (Logic.STALE_UNITS[o.staleUnit] or 86400)
end

local totalsCache = {}

function Logic.listingTotals(log)
    if not log then
        return {}
    end
    if totalsCache.log == log and totalsCache.n == #log then
        return totalsCache.by
    end
    local by = {}
    for _, r in ipairs(log) do
        local t = by[r.name]
        if not t then
            t = { sold = 0, expired = 0, received = 0, soldItems = 0, expiredItems = 0 }
            by[r.name] = t
        end
        local n = r.count or 1
        if r.kind == "sold" then
            t.sold, t.received, t.soldItems = t.sold + 1, t.received + (r.received or 0), t.soldItems + n
        elseif r.kind == "expired" then
            t.expired, t.expiredItems = t.expired + 1, t.expiredItems + n
        end
    end
    totalsCache.log, totalsCache.n, totalsCache.by = log, #log, by
    return by
end

local function sellRate(t)
    return (t.sold + 1) / (t.sold + t.expired + 2)
end

local function breakEven(e, opts)
    local p = Logic.netAH(Logic.unitPrice(e), opts) - e.vendorUnit
    local d = Logic.depositEa(e.vendorUnit)
    if p <= 0 or d <= 0 then
        return nil
    end
    return d / (p + d)
end

function Logic.auctionRecord(db)
    return db.auctionLog
end

function Logic.losesOnAuction(e, db)
    if not e.name or not Logic.unitPrice(e) or (e.vendorUnit or 0) <= 0 then
        return false
    end
    local t = Logic.listingTotals(Logic.auctionRecord(db))[e.name]
    if not t or t.expired == 0 then
        return false
    end
    local need = breakEven(e, db.opts)
    return need ~= nil and sellRate(t) < need
end

local function needsScan(e, o, ageSecs)
    local unit = Logic.unitPrice(e)
    if not (unit and unit > 0) or e.vendorUnit == nil then
        return true
    end
    return not e.liveUnit and o.staleOn and ageSecs and ageSecs > Logic.staleSeconds(o)
end

local function belowLimit(e, o)
    local profit = Logic.profitEa(e, o)
    if o.limitMode == "percent" then
        return profit < e.vendorUnit * (o.limitPercent or 0) / 100
    end
    local scale = (o.basis == "stack") and (e.count or 1) or 1
    return profit * scale < (o.limitCopper or 0)
end

function Logic.recommend(e, db, ageSecs, ignoreRecord)
    local o = db.opts
    if e.bound then
        return ""
    end
    if needsScan(e, o, ageSecs) then
        return "scan"
    end
    if e.vendorUnit == 0 then
        return "auction"
    end
    if belowLimit(e, o) then
        return "vendor"
    end
    if not ignoreRecord and Logic.losesOnAuction(e, db) then
        return "vendor"
    end
    return "auction"
end

function Logic.sellPlan(stacks, keep)
    local total = 0
    for _, s in ipairs(stacks) do
        total = total + s.count
    end
    local left = total - (keep or 0)
    local sorted = {}
    for _, s in ipairs(stacks) do
        sorted[#sorted + 1] = s
    end
    table.sort(sorted, function(a, b)
        return a.count > b.count
    end)
    local plan = {}
    for _, s in ipairs(sorted) do
        if left <= 0 then
            break
        end
        local take = math.min(s.count, left)
        plan[#plan + 1] = { e = s, take = take }
        left = left - take
    end
    return plan
end

local function stacksOf(entries, itemID, usable)
    local out = {}
    for _, e in ipairs(entries) do
        if e.itemID == itemID and usable(e) then
            out[#out + 1] = e
        end
    end
    return out
end

local function autoSold(entries, db, sellable, out)
    local planned = {}
    for _, e in ipairs(entries) do
        if db.auto[e.itemID] and sellable(e) then
            local keep = Logic.partProtect(db, e.itemID)
            if not keep then
                out[#out + 1] = { e = e, how = "Auto" }
            elseif not planned[e.itemID] then
                planned[e.itemID] = true
                for _, t in ipairs(Logic.sellPlan(stacksOf(entries, e.itemID, sellable), keep)) do
                    out[#out + 1] = { e = t.e, how = "Auto", take = t.take < t.e.count and t.take or nil }
                end
            end
        end
    end
end

local function queuedSold(entries, db, info, out)
    for _, e in ipairs(entries) do
        local i = info(e)
        local queued = i.act == "vendor" and (i.amount or (db.queue[e.itemID] == "vendor" and not db.auto[e.itemID]))
        if queued and not e.inSet and e.vendorUnit > 0 then
            out[#out + 1] = { e = e, how = "Queue" }
        end
    end
end

function Logic.autoTargets(entries, db)
    local out = {}
    local map = Logic.stackActMap(entries, db)
    local function info(e)
        return map[e] or {}
    end
    local function sellable(e)
        local i = info(e)
        return not e.inSet and e.vendorUnit > 0 and i.act == "vendor" and not i.amount
    end
    autoSold(entries, db, sellable, out)
    queuedSold(entries, db, info, out)
    for _, e in ipairs(entries) do
        if Logic.graySells(db, e) and sellable(e) then
            out[#out + 1] = { e = e, how = "Gray" }
        end
    end
    return out
end

function Logic.sortByValue(list)
    local best = {}
    for _, e in ipairs(list) do
        local v = e.vendorUnit * e.count
        if v > (best[e.itemID] or -1) then
            best[e.itemID] = v
        end
    end
    table.sort(list, function(a, b)
        if a.itemID ~= b.itemID then
            local av, bv = best[a.itemID], best[b.itemID]
            if av ~= bv then
                return av > bv
            end
            local an, bn = a.name or "", b.name or ""
            if an ~= bn then
                return an < bn
            end
            return a.itemID < b.itemID
        end
        if a.count ~= b.count then
            return a.count > b.count
        end
        if a.bag ~= b.bag then
            return (a.bag or 0) < (b.bag or 0)
        end
        return (a.slot or 0) < (b.slot or 0)
    end)
    return list
end
