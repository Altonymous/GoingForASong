local _, ns = ...
local BagLogic, Logic = ns.BagLogic, ns.Logic

local function historyRow(r, known, how, count, gold)
    local k = known and r.name and known[r.name] or {}
    return {
        kind = "log",
        t = r.t or 0,
        name = r.name,
        itemID = r.itemID or k.itemID,
        link = r.link,
        icon = r.icon or k.icon,
        quality = r.quality or k.quality,
        how = how,
        count = count or 1,
        gold = gold,
    }
end

local function auctionGain(r, known, profitMode, vendorFor)
    local gold = r.received
    if profitMode == "gain" then
        local k = known and r.name and known[r.name] or {}
        local v = vendorFor and vendorFor(r.name, r.itemID or k.itemID)
        gold = v and gold and (gold - v * (r.count or 1)) or nil
    end
    return gold
end

local function newestRowFirst(a, b)
    return a.t > b.t
end

function BagLogic.history(sold, mailLog, auctionLog, me, known, profitMode, vendorFor)
    local out = {}
    local function add(r, how, count, gold)
        out[#out + 1] = historyRow(r, known, how, count, gold)
    end
    for _, r in ipairs(sold or {}) do
        add(r, "Sold", r.count, r.total)
    end
    for _, r in ipairs(mailLog or {}) do
        if r.from == me then
            add(r, r.to and ("Mailed to " .. r.to) or "Mailed", r.count)
        end
    end
    for _, r in ipairs(auctionLog or {}) do
        if r.from == me then
            if r.kind == "posted" then
                add(r, "Posted", r.count)
            elseif r.kind == "sold" then
                add(r, "Sold at auction", r.count, auctionGain(r, known, profitMode, vendorFor))
            end
        end
    end
    table.sort(out, newestRowFirst)
    return out
end

local HIST_FIELD = { name = "name", count = "count", vendor = "how", ah = "t", profit = "gold" }

function BagLogic.historyGroups(list, mode, collapsed, groupOf)
    if mode ~= "day" and mode ~= "category" then
        return list
    end
    local groups, byKey = {}, {}
    for _, rec in ipairs(list) do
        local key, title = groupOf(rec)
        local g = byKey[key]
        if not g then
            g = { key = key, title = title, items = {} }
            byKey[key] = g
            groups[#groups + 1] = g
        end
        g.items[#g.items + 1] = rec
    end
    table.sort(groups, function(a, b)
        if mode == "day" then
            return a.key > b.key
        end
        return a.title:lower() < b.title:lower()
    end)
    local out = {}
    for _, g in ipairs(groups) do
        local node = { key = "gfas:hist:" .. g.key, name = g.title, children = {} }
        out[#out + 1] = { kind = "parent", node = node, count = #g.items, depth = 0, section = true }
        if not (collapsed and collapsed[node.key]) then
            for _, rec in ipairs(g.items) do
                out[#out + 1] = rec
            end
        end
    end
    return out
end

function BagLogic.sessionTotals(rows, since)
    local out =
        { sold = { items = 0, gold = 0 }, auctioned = { items = 0, gold = 0 }, mailed = { items = 0, gold = 0 } }
    for _, r in ipairs(rows) do
        if (r.t or 0) >= since then
            local k = r.how == "Sold" and "sold"
                or r.how == "Sold at auction" and "auctioned"
                or (r.how or ""):find("^Mailed") and "mailed"
                or nil
            if k then
                out[k].items = out[k].items + (r.count or 1)
                out[k].gold = out[k].gold + (r.gold or 0)
            end
        end
    end
    return out
end

function BagLogic.sortHistory(list, key, descending)
    local field = HIST_FIELD[key]
    if not field then
        return list
    end
    table.sort(list, function(a, b)
        local av, bv = a[field], b[field]
        if field == "name" or field == "how" then
            av, bv = (av or ""):lower(), (bv or ""):lower()
        else
            av, bv = av or 0, bv or 0
        end
        if av == bv then
            return (a.t or 0) > (b.t or 0)
        end
        if descending then
            return av > bv
        end
        return av < bv
    end)
    return list
end

local function ruleIds(rule, db)
    local ids = {}
    if rule == "protect" then
        for _, id in ipairs(Logic.ignoreList(db)) do
            ids[#ids + 1] = id
        end
        for id in pairs(db.keep or {}) do
            if db.ignore[id] == nil then
                ids[#ids + 1] = id
            end
        end
    else
        for id in pairs(db.auto or {}) do
            ids[#ids + 1] = id
        end
    end
    return ids
end

local function protectHow(db, id)
    local v = db.ignore[id]
    if v == nil then
        return "Protected " .. db.keep[id]
    end
    local scope = Logic.ignoreScope(db, id, db.charName, 3)
    return scope .. (Logic.ignoreLeft(v, time()) and (", " .. Logic.ignoreLeft(v, time())) or "")
end

local function ruleRow(rule, db, id, query)
    local name, link, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(id)
    name = name or ("item " .. id)
    if (query or "") ~= "" and not Logic.matches(query, name, "") then
        return nil
    end
    return {
        kind = "log",
        rule = rule,
        itemID = id,
        name = name,
        link = link,
        icon = icon,
        quality = quality or 1,
        how = rule == "protect" and protectHow(db, id) or "",
        t = 0,
    }
end

local function byName(a, b)
    return a.name < b.name
end

function BagLogic.ruleRows(rule, db, carried, query, collapsed)
    local out = {}
    for _, id in ipairs(ruleIds(rule, db)) do
        if not carried[id] then
            out[#out + 1] = ruleRow(rule, db, id, query)
        end
    end
    table.sort(out, byName)
    if #out == 0 then
        return out
    end
    local key = "gfas:sec:notcarried"
    local head = {
        kind = "parent",
        node = { key = key, name = "Not in your bags", children = {} },
        count = #out,
        depth = 0,
        section = true,
    }
    if collapsed and collapsed[key] then
        return { head }
    end
    table.insert(out, 1, head)
    return out
end
