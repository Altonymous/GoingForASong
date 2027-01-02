local _, ns = ...

local V = {}
ns.VendorStock = V

V.GOLD = 10000
V.want = {}

function V.pins()
    local d = ns.db()
    d.vendorPins = d.vendorPins or {}
    return d.vendorPins
end

function V.pinned(itemID)
    return V.pins()[itemID] ~= nil
end

function V.pin(itemID, on)
    V.pins()[itemID] = on and (V.pins()[itemID] or 0) or nil
    V.want[itemID] = nil
    ns.refresh()
end

function V.setKeep(itemID, n)
    if V.pinned(itemID) then
        V.pins()[itemID] = math.max(0, math.floor(n or 0))
        V.want[itemID] = nil
    end
end

local function readOne(i)
    local info = ns.merchantItem(i)
    local itemID = GetMerchantItemID and GetMerchantItemID(i)
    if not (info and itemID) then
        return nil
    end
    return {
        index = i,
        itemID = itemID,
        link = GetMerchantItemLink and GetMerchantItemLink(i) or nil,
        name = info.name or "?",
        icon = info.texture,
        price = info.price or 0,
        stack = math.max(1, tonumber(info.stackCount) or 1),
        left = info.numAvailable or -1,
        money = not info.hasExtendedCost and (info.price or 0) > 0,
    }
end

function V.items()
    local out = {}
    for i = 1, (GetMerchantNumItems and GetMerchantNumItems() or 0) do
        out[#out + 1] = readOne(i)
    end
    return out
end

function V.have(itemID)
    if C_Item.GetItemCount then
        return C_Item.GetItemCount(itemID) or 0
    end
    local n = 0
    for _, e in ipairs(ns.entries or {}) do
        n = n + (e.itemID == itemID and e.count or 0)
    end
    return n
end

function V.gap(keep, have)
    if keep == 0 then
        return 1
    end
    return math.max(0, keep - have)
end

function V.cost(it, n)
    return math.floor(it.price * n / it.stack + 0.5)
end

function V.line(it)
    local keep = V.pins()[it.itemID] or 0
    local have = V.have(it.itemID)
    local buy = V.want[it.itemID] or V.gap(keep, have)
    if it.left >= 0 then
        buy = math.min(buy, it.left)
    end
    return { it = it, keep = keep, have = have, buy = buy, cost = V.cost(it, buy) }
end

function V.pinnedHere(items)
    local out = {}
    for _, it in ipairs(items) do
        if V.pinned(it.itemID) then
            out[#out + 1] = V.line(it)
        end
    end
    return out
end

function V.refillPlan(lines)
    local plan = { lines = {}, count = 0, cost = 0 }
    for _, l in ipairs(lines) do
        local need = l.keep > 0 and math.max(0, l.keep - l.have) or 0
        if l.it.left >= 0 then
            need = math.min(need, l.it.left)
        end
        if need > 0 and l.it.money then
            plan.lines[#plan.lines + 1] = { it = l.it, n = need }
            plan.count = plan.count + 1
            plan.cost = plan.cost + V.cost(l.it, need)
        end
    end
    return plan
end

local function maxStack(it)
    local m = GetMerchantItemMaxStack and GetMerchantItemMaxStack(it.index)
    m = m or (C_Item.GetItemMaxStackSizeByID and C_Item.GetItemMaxStackSizeByID(it.itemID))
    return math.max(1, m or it.stack)
end

function V.buy(it, n)
    if not ns.merchantOpen or n <= 0 then
        return 0
    end
    local left, spent, step = n, 0, maxStack(it)
    while left > 0 do
        local take = math.min(left, step)
        BuyMerchantItem(it.index, take)
        spent = spent + V.cost(it, take)
        left = left - take
    end
    V.want[it.itemID] = nil
    return spent
end

function V.refill(plan)
    local spent = 0
    for _, p in ipairs(plan.lines) do
        spent = spent + V.buy(p.it, p.n)
    end
    V.spent = (V.spent or 0) + spent
    ns.refresh()
    return spent
end

function V.onOpen()
    V.spent, V.skipped, V.want = nil, nil, {}
    local o = ns.db().opts
    if not o.vendorRefillOnOpen then
        return
    end
    local plan = V.refillPlan(V.pinnedHere(V.items()))
    if plan.count == 0 then
        return
    end
    if plan.cost > (o.vendorRefillLimit or 0) * V.GOLD then
        V.skipped = plan.cost
        return ns.refresh()
    end
    V.refilled = true
    V.refill(plan)
end

function V.onClose()
    V.spent, V.skipped, V.refilled, V.want = nil, nil, nil, {}
end
