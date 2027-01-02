local _, ns = ...
ns = ns or {}
local BagLogic = {}
ns.BagLogic = BagLogic

BagLogic.TOP_ORDER = {
    "gfas:recent",
    "gfas:protected",
    "gfas:cheapest",
    "gfas:autosell",
    "gfas:auction",
    "gfas:vendor",
    "gfas:inbox",
    "gfas:mail",
    "gfas:history",
    "gfas:guildlog",
    "gfas:moneylog",
    "gfas:guildinfo",
    "field_kit",
    "fishing",
    "professions",
    "equipment",
    "gfas:sets",
    "quests",
    "reputation",
    "containers",
    "keys",
    "junk",
    "miscellaneous",
}

local function categoryTop(categories)
    local nodes, byKey, top = {}, {}, {}
    for _, c in ipairs(categories) do
        local n = { key = c.key, name = c.name, icon = c.icon, parent = c.parent, children = {} }
        byKey[c.key] = n
        nodes[#nodes + 1] = n
    end
    for _, n in ipairs(nodes) do
        local p = n.parent and byKey[n.parent]
        if p then
            p.children[#p.children + 1] = n
        else
            top[#top + 1] = n
        end
    end
    return top
end

local function setsView(sets)
    local view = {
        key = "gfas:sets",
        name = "Gear Sets",
        icon = "Interface\\Icons\\INV_Helmet_01",
        view = true,
        children = {},
        items = {},
    }
    for _, set in ipairs(sets) do
        view.children[#view.children + 1] = {
            key = "gfas:set:" .. tostring(set.id),
            name = set.name,
            icon = set.icon,
            view = true,
            items = set.items or {},
            children = {},
        }
        for id in pairs(set.items or {}) do
            view.items[id] = true
        end
    end
    return view
end

local function pinnedView(v)
    return {
        key = v.key,
        name = v.name,
        icon = v.icon,
        view = true,
        pinned = true,
        items = v.items,
        noCount = v.noCount,
        children = {},
    }
end

local function sortTop(top)
    local rank = {}
    for i, key in ipairs(BagLogic.TOP_ORDER) do
        rank[key] = i
    end
    local beforeJunk = (rank.junk or #BagLogic.TOP_ORDER) - 0.5
    local seen = {}
    for i, n in ipairs(top) do
        seen[n] = i
    end
    table.sort(top, function(a, b)
        local ra, rb = rank[a.key] or beforeJunk, rank[b.key] or beforeJunk
        if ra ~= rb then
            return ra < rb
        end
        return seen[a] < seen[b]
    end)
end

function BagLogic.tree(categories, sets, pinned)
    local top = categoryTop(categories)
    if sets and #sets > 0 then
        top[#top + 1] = setsView(sets)
    end
    for _, v in ipairs(pinned or {}) do
        top[#top + 1] = pinnedView(v)
    end
    sortTop(top)
    return top
end

function BagLogic.find(tree, key)
    for _, n in ipairs(tree) do
        if n.key == key then
            return n
        end
        local hit = BagLogic.find(n.children, key)
        if hit then
            return hit
        end
    end
end

function BagLogic.parentOf(tree, key, parent)
    for _, n in ipairs(tree) do
        if n.key == key then
            return parent
        end
        local hit = BagLogic.parentOf(n.children, key, n)
        if hit then
            return hit
        end
    end
end

function BagLogic.counts(entries, tree)
    local own = {}
    for _, e in ipairs(entries) do
        if e.category then
            own[e.category] = (own[e.category] or 0) + 1
        end
    end
    local out = {}
    local function walk(n)
        if n.view then
            local total = 0
            for _, e in ipairs(entries) do
                if n.items[e.itemID] then
                    total = total + 1
                end
            end
            for _, c in ipairs(n.children) do
                walk(c)
            end
            out[n.key] = total
            return 0
        end
        local total = own[n.key] or 0
        for _, c in ipairs(n.children) do
            total = total + walk(c)
        end
        out[n.key] = total
        return total
    end
    for _, n in ipairs(tree) do
        walk(n)
    end
    out.all = #entries
    return out
end

BagLogic.RECENT_MAX = 15

function BagLogic.trackRecent(recent, last, entries)
    local now = {}
    for _, e in ipairs(entries) do
        now[e.itemID] = (now[e.itemID] or 0) + (e.count or 1)
    end
    if last then
        for id, n in pairs(now) do
            if n > (last[id] or 0) then
                for i = #recent, 1, -1 do
                    if recent[i] == id then
                        table.remove(recent, i)
                    end
                end
                table.insert(recent, 1, id)
            end
        end
        while #recent > BagLogic.RECENT_MAX do
            table.remove(recent)
        end
    end
    return now
end

function BagLogic.idSet(list)
    local out = {}
    for _, id in ipairs(list) do
        out[id] = true
    end
    return out
end

function BagLogic.freeStack(e, isLocked)
    for _, st in ipairs(e.stacks or { e }) do
        if not isLocked(st.bag, st.slot) then
            return { bag = st.bag, slot = st.slot, locked = false }
        end
    end
    return { bag = e.bag, slot = e.slot, locked = true }
end
