local _, ns = ...
local BagLogic = ns.BagLogic

local isInside

function BagLogic.setInside(fn)
    isInside = fn
end

local function songbookPick(selected)
    return isInside and type(selected) == "string" and not selected:find("^gfas:")
end

local function picked(entries, selected, matches)
    local out = {}
    for _, e in ipairs(entries) do
        if e.category and isInside(e.category, selected) and (not matches or matches(e)) then
            out[#out + 1] = e
        end
    end
    return out
end

local function profitValue(e, o)
    local p = e.vendorUnit and ns.Logic.profitEa(e, o)
    return (p or -math.huge) * (p and (e.count or 1) or 1)
end

local SORT_VALUES = {
    count = function(a, b)
        return a.count or 1, b.count or 1
    end,
    profit = function(a, b)
        local o = ns.db and ns.db().opts or {}
        return profitValue(a, o), profitValue(b, o)
    end,
    actions = function(a, b)
        return -BagLogic.recRank(a), -BagLogic.recRank(b)
    end,
    tags = function(a, b)
        local d = ns.db and ns.db()
        return d and table.concat(ns.Logic.tags(d, a), ",") or "", d and table.concat(ns.Logic.tags(d, b), ",") or ""
    end,
    ilvl = function(a, b)
        return BagLogic.gearLevel(a) or 0, BagLogic.gearLevel(b) or 0
    end,
    req = function(a, b)
        return a.reqLevel or 0, b.reqLevel or 0
    end,
    vendor = function(a, b)
        return (a.vendorUnit or 0) * (a.count or 1), (b.vendorUnit or 0) * (b.count or 1)
    end,
    ah = function(a, b)
        return (ns.Logic.unitPrice(a) or 0) * (a.count or 1), (ns.Logic.unitPrice(b) or 0) * (b.count or 1)
    end,
}

local function byPlace(a, b, sortKey, descending)
    local an, bn = a.name or "", b.name or ""
    if an ~= bn then
        if sortKey == "name" and descending then
            return an > bn
        end
        return an < bn
    end
    if a.bag ~= b.bag then
        return (a.bag or 0) < (b.bag or 0)
    end
    return (a.slot or 0) < (b.slot or 0)
end

local function sortItems(list, sortKey, descending)
    local values = SORT_VALUES[sortKey]
    table.sort(list, function(a, b)
        local av, bv
        if values then
            av, bv = values(a, b)
        end
        if av ~= nil and av ~= bv then
            if descending then
                return av > bv
            end
            return av < bv
        end
        return byPlace(a, b, sortKey, descending)
    end)
end

function BagLogic.inArea(entries, tree, area)
    local n = area and BagLogic.find(tree, area)
    if not n then
        return entries
    end
    local out = {}
    for _, e in ipairs(entries) do
        if n.items[e.itemID] then
            out[#out + 1] = e
        end
    end
    return out
end

local function groupEntries(entries, tree, matches)
    local by, loading = {}, {}
    for _, e in ipairs(entries) do
        if not matches or matches(e) then
            if e.category and BagLogic.find(tree, e.category) then
                by[e.category] = by[e.category] or {}
                table.insert(by[e.category], e)
            else
                loading[#loading + 1] = e
            end
        end
    end
    return by, loading
end

local function nodeItems(n, ctx)
    if n.view and #n.children == 0 then
        local items = {}
        for _, e in ipairs(ctx.entries) do
            if n.items[e.itemID] and (not ctx.matches or ctx.matches(e)) then
                items[#items + 1] = e
            end
        end
        return items
    end
    return ctx.by[n.key] or {}
end

local function appendItems(out, items, depth, opts)
    sortItems(items, opts.sortKey or "name", opts.descending)
    for _, e in ipairs(items) do
        out[#out + 1] = { kind = "item", e = e, depth = depth }
        if e.stacks and #e.stacks > 1 and opts.openStacks and opts.openStacks[BagLogic.stackKey(e)] then
            for i, st in ipairs(e.stacks) do
                out[#out + 1] = { kind = "item", e = st, depth = depth, stack = true, parent = e, index = i }
            end
        end
    end
end

local function emit(n, depth, ctx, out)
    local items = nodeItems(n, ctx)
    local inside, childRows = 0, {}
    for _, c in ipairs(n.children) do
        inside = inside + emit(c, depth + 1, ctx, childRows)
    end
    local total = #items + inside
    if total == 0 and ctx.opts.hideEmpty then
        return 0
    end
    out[#out + 1] = { kind = #n.children > 0 and "parent" or "category", node = n, count = total, depth = depth }
    if not (ctx.opts.collapsed and ctx.opts.collapsed[n.key]) then
        appendItems(out, items, depth, ctx.opts)
        for _, r in ipairs(childRows) do
            out[#out + 1] = r
        end
    end
    return total
end

local function emitUnderParent(out, root, parent, ctx)
    local at = #out + 1
    local shown = emit(root, 1, ctx, out)
    if shown > 0 or not ctx.opts.hideEmpty then
        table.insert(out, at, { kind = "parent", node = parent, count = shown, depth = 0 })
        if ctx.opts.collapsed and ctx.opts.collapsed[parent.key] then
            for i = #out, at + 1, -1 do
                out[i] = nil
            end
        end
    end
end

local function appendLoading(out, loading)
    out[#out + 1] = {
        kind = "category",
        node = { key = "gfas:loading", name = "Loading", children = {} },
        count = #loading,
        depth = 0,
    }
    for _, e in ipairs(loading) do
        out[#out + 1] = { kind = "item", e = e, depth = 0 }
    end
end

local function rootsOf(tree, selected)
    if not selected then
        return tree
    end
    local n = BagLogic.find(tree, selected)
    return n and { n } or {}
end

function BagLogic.rows(entries, tree, selected, matches, opts)
    opts = opts or {}
    if songbookPick(selected) then
        entries = picked(entries, selected)
    end
    local by, loading = groupEntries(entries, tree, matches)
    local ctx = { by = by, entries = entries, matches = matches, opts = opts }
    local out = {}
    local roots = rootsOf(tree, selected)
    local parent = selected and BagLogic.parentOf(tree, selected)
    if parent and roots[1] then
        emitUnderParent(out, roots[1], parent, ctx)
    else
        for _, n in ipairs(roots) do
            if selected or not n.view then
                emit(n, 0, ctx, out)
            end
        end
    end
    if not selected and #loading > 0 then
        appendLoading(out, loading)
    end
    return out
end

local function splitByDefs(entries, defs)
    local split, taken = {}, {}
    for _, def in ipairs(defs) do
        split[def.key] = {}
    end
    for _, e in ipairs(entries) do
        for _, def in ipairs(defs) do
            if not taken[e] and def.has(e) then
                taken[e] = true
                table.insert(split[def.key], e)
            end
        end
    end
    return split
end

local function shownItems(list, tree, selected, matches, opts)
    local items = {}
    local rowOpts = { hideEmpty = true, sortKey = opts.sortKey, descending = opts.descending }
    for _, r in ipairs(BagLogic.rows(list, tree, selected, matches, rowOpts)) do
        if r.kind == "item" then
            items[#items + 1] = r.e
        end
    end
    return items
end

local function appendSection(out, def, inner, count, folded)
    out[#out + 1] = {
        kind = "parent",
        node = { key = def.key, name = def.name, children = {} },
        count = count,
        depth = 0,
        section = true,
    }
    if folded then
        return
    end
    for _, r in ipairs(inner) do
        r.inSection = def.key
        r.depth = (r.depth or 0) + 1
        out[#out + 1] = r
    end
end

function BagLogic.sections(entries, tree, selected, matches, opts, defs)
    opts = opts or {}
    local split = splitByDefs(entries, defs)
    local out, order = {}, {}
    for _, def in ipairs(defs) do
        local inner = BagLogic.rows(split[def.key], tree, selected, matches, opts)
        local items = shownItems(split[def.key], tree, selected, matches, opts)
        order[def.key] = items
        if #items > 0 then
            appendSection(out, def, inner, #items, opts.collapsed and opts.collapsed[def.key])
        end
    end
    return out, order
end

function BagLogic.postNext(queue, skipped, chosen, pool, done)
    done = done or {}
    if chosen then
        for _, e in ipairs(pool or queue) do
            if BagLogic.stackKey(e) == chosen then
                return e
            end
        end
    end
    local left = {}
    for _, e in ipairs(queue) do
        if not done[BagLogic.stackKey(e)] and not e.damaged then
            left[#left + 1] = e
        end
    end
    for _, e in ipairs(left) do
        if not skipped[BagLogic.stackKey(e)] then
            return e
        end
    end
    if next(skipped) then
        for k in pairs(skipped) do
            skipped[k] = nil
        end
        return left[1]
    end
end

BagLogic.ACTIONS = {
    { key = "auction", label = "Auction", icon = 463874 },
    { key = "vendor", label = "Vendor", icon = 133785 },
    { key = "mail", label = "Mail", icon = "Interface\\Icons\\INV_Letter_15" },
    { key = "bank", label = "Bank", icon = 413587 },
    { key = "protect", label = "Protect", icon = "Interface\\PetBattles\\PetBattle-LockIcon" },
}

local function actionEnabled(e, act)
    if act == "auction" or act == "mail" then
        return not e.bound
    elseif act == "vendor" then
        return (e.vendorUnit or 0) > 0
    end
    return true
end

function BagLogic.actionState(e, act, ctx)
    if act == "protect" then
        return true, nil, false, (ctx.protected or ctx.partProtect) and true or false
    end
    if ctx.protected and act ~= "bank" and not BagLogic.CONFIRMS[act] then
        return false, nil, false, false
    end
    local enabled = actionEnabled(e, act)
    local queued = ctx.queued == act and (ctx.always and "always" or "once") or nil
    return enabled, queued, enabled and ctx.rec == act, false
end

BagLogic.CONFIRMS = { auction = true, vendor = true, mail = true }

function BagLogic.needsConfirm(act, ctx)
    if not BagLogic.CONFIRMS[act] or ctx.override == act or ctx.queued == act then
        return false
    end
    return ctx.protected or (ctx.partProtect or 0) >= (ctx.held or 1)
end

function BagLogic.shown(entries, tree, selected, matches)
    if songbookPick(selected) then
        return picked(entries, selected, matches)
    end
    local out = {}
    for _, r in ipairs(BagLogic.rows(entries, tree, selected, matches)) do
        if r.kind == "item" then
            out[#out + 1] = r.e
        end
    end
    return out
end

local function recommended(act, e, ctx)
    return ctx.rec == act and BagLogic.actionState(e, act, ctx) and true or false
end

function BagLogic.footCounts(items, ctxOf, netAH)
    local out = { protected = 0, value = { queued = { vendor = 0, auction = 0 }, rec = { vendor = 0, auction = 0 } } }
    for _, a in ipairs(BagLogic.ACTIONS) do
        out[a.key] = { queued = 0, rec = 0 }
    end
    local function add(how, act, e, ctx)
        out[act][how] = out[act][how] + 1
        local count, v = math.max(0, (e.count or 1) - (ctx.partProtect or 0)), out.value[how]
        if act == "vendor" then
            v.vendor = v.vendor + (e.vendorUnit or 0) * count
        elseif act == "auction" and ns.Logic.unitPrice(e) then
            v.auction = v.auction + netAH(ns.Logic.unitPrice(e)) * count
        end
    end
    for _, e in ipairs(items) do
        local ctx = ctxOf(e)
        if ctx.protected or ctx.partProtect then
            out.protected = out.protected + 1
        end
        local passed = ctx.queued == "bank" or ctx.override == ctx.queued
        if ctx.queued and out[ctx.queued] and (not ctx.protected or passed) then
            add("queued", ctx.queued, e, ctx)
        end
        if not ctx.protected and ctx.rec and out[ctx.rec] and recommended(ctx.rec, e, ctx) then
            add("rec", ctx.rec, e, ctx)
        end
    end
    return out
end

function BagLogic.footMatch(act, e, ctx)
    if act == "protect" then
        return (ctx.protected or ctx.partProtect) and true or false
    end
    if ctx.protected then
        return (act == "bank" or ctx.override == act) and ctx.queued == act
    end
    return ctx.queued == act or recommended(act, e, ctx)
end

function BagLogic.footMoved(act, e, ctx)
    if not BagLogic.footMatch(act, e, ctx) then
        return true
    end
    return act ~= "protect" and ctx.queued ~= nil and ctx.queued ~= act
end

function BagLogic.underLine(e)
    if e.boe then
        return "|cff4cff6aBinds when equipped|r"
    end
    if e.bound then
        return "|cffa8a8a8" .. (e.bindText or "Soulbound") .. "|r"
    end
end
