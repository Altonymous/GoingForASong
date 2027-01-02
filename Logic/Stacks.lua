local _, ns = ...
local Logic = ns.Logic

local AMT_ORDER = { "auction", "vendor", "mail", "bank", "keep" }

function Logic.slotKey(e)
    return (e.bag or 0) * 1000 + (e.slot or 0)
end

local function fitAmount(left, st, pinned)
    for _, k in ipairs(AMT_ORDER) do
        local a = left[k]
        if a and (not pinned or a.at[Logic.slotKey(st)]) and a.n >= (st.count or 1) then
            return k
        end
    end
end

function Logic.stackActs(db, itemID, stacks, e)
    local left = {}
    for k, a in pairs(db.queueAmt and db.queueAmt[itemID] or {}) do
        left[k] = a
    end
    local whole, always = Logic.queueOf(db, itemID, e)
    local out = {}
    local function take(i, k)
        local n = stacks[i].count or 1
        local a = left[k]
        out[i] = { act = k ~= "keep" and k or nil, amount = true }
        left[k] = { n = a.n - n, at = a.at }
    end
    for i, st in ipairs(stacks) do
        local k = fitAmount(left, st, true)
        if k then
            take(i, k)
        end
    end
    for i, st in ipairs(stacks) do
        local k = not out[i] and fitAmount(left, st, false)
        if k then
            take(i, k)
        end
        out[i] = out[i] or { act = whole, always = always }
    end
    return out
end

function Logic.toggleStack(db, itemID, stacks, i, act, e)
    local cur = Logic.stackActs(db, itemID, stacks, e)[i]
    local st = stacks[i]
    local n, key = st.count or 1, Logic.slotKey(st)
    local amt = db.queueAmt[itemID] or {}
    db.queueAmt[itemID] = amt
    local function add(k, d)
        local a = amt[k] or { n = 0, at = {} }
        a.n = a.n + d
        a.at[key] = d > 0 or nil
        amt[k] = a.n > 0 and a or nil
    end
    if cur.amount then
        add(cur.act or "keep", -n)
    end
    local want = cur.act ~= act and act or nil
    local whole = Logic.queueOf(db, itemID, e)
    if want == nil then
        if whole then
            add("keep", n)
        end
    elseif want ~= whole then
        add(want, n)
    end
    if next(amt) == nil then
        db.queueAmt[itemID] = nil
    end
end

function Logic.spendAmt(db, e, act)
    local amt = db.queueAmt and db.queueAmt[e.itemID]
    local a = amt and amt[act]
    if not a then
        return
    end
    a.n = a.n - (e.count or 1)
    a.at[Logic.slotKey(e)] = nil
    if a.n <= 0 then
        amt[act] = nil
    end
    if next(amt) == nil then
        db.queueAmt[e.itemID] = nil
    end
end

function Logic.stackActMap(entries, db)
    local groups, order = {}, {}
    for _, e in ipairs(entries) do
        local g = groups[e.itemID]
        if not g then
            g = {}
            groups[e.itemID] = g
            order[#order + 1] = e.itemID
        end
        g[#g + 1] = e
    end
    local map = {}
    for _, id in ipairs(order) do
        local g = groups[id]
        for i, info in ipairs(Logic.stackActs(db, id, g, g[1])) do
            map[g[i]] = info
        end
    end
    return map
end

function Logic.queuedFor(entries, db, act)
    local out = {}
    local map = Logic.stackActMap(entries, db)
    for _, e in ipairs(entries) do
        if map[e].act == act and (act == "bank" or not db.ignore[e.itemID] or Logic.overridden(db, e.itemID, act)) then
            out[#out + 1] = e
        end
    end
    return out
end

function Logic.auctionItems(entries, db)
    local out, totals = {}, {}
    for _, e in ipairs(entries) do
        totals[e.itemID] = (totals[e.itemID] or 0) + e.count
    end
    local map = Logic.stackActMap(entries, db)
    for _, e in ipairs(entries) do
        local info = map[e]
        local keep = info.always and Logic.partProtect(db, e.itemID, "auction")
        local held = keep and totals[e.itemID] <= keep
        if not e.bound and info.act == "auction" and (info.amount or not held) then
            out[#out + 1] = e
        end
    end
    return out
end

function Logic.toRepair(entries, db, opts, ageOf)
    local fresh, stale = {}, {}
    local limit = (opts.repairFreshMins or 15) * 60
    for _, e in ipairs(Logic.auctionItems(entries, db)) do
        if e.damaged and (e.repair or 0) > 0 and e.vendorUnit and Logic.profitEa(e, opts) > 0 then
            local age = ageOf(e)
            if age and age <= limit then
                fresh[#fresh + 1] = e
            else
                stale[#stale + 1] = e
            end
        end
    end
    return fresh, stale
end

Logic.COIN_COPPER = { copper = 1, silver = 100, gold = 10000 }

function Logic.listingPrice(ahUnit, opts)
    if not ahUnit or ahUnit <= 0 then
        return nil
    end
    local price = ahUnit
    if opts.postRule == "undercut" then
        local n = opts.postUndercutNum or 1
        if opts.postUndercutUnit == "percent" then
            price = math.floor(ahUnit * (100 - n) / 100)
        else
            price = ahUnit - n * (Logic.COIN_COPPER[opts.postUndercutUnit] or 1)
        end
    end
    return math.max(1, price)
end

function Logic.pruneLog(list, now, opts, which)
    if opts[which .. "HistForever"] ~= false then
        return list
    end
    local limit = (opts[which .. "HistNum"] or 90) * (Logic.UNIT_SECONDS[opts[which .. "HistUnit"]] or 86400)
    local kept = {}
    for _, r in ipairs(list) do
        if now - r.t <= limit then
            kept[#kept + 1] = r
        end
    end
    return kept
end
