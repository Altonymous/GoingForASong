local _, ns = ...
ns = ns or {}
local BagLogic = {}
ns.BagLogic = BagLogic
local Logic = ns.Logic

-- The sidebar's own order for Songbook's top-level categories; Songbook's order says where items land, not
-- where they are drawn.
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
    "gfas:guildlog",
    "gfas:moneylog",
    "gfas:guildinfo",
}

-- categories: Songbook's list ({ key, name, icon, parent }). sets: the character's equipment sets
-- ({ id, name, icon, items = { [itemID] = true } }). Returns the top-level nodes in sidebar order, each
-- { key, name, icon, children = { nodes } }. A player's own top-level category sits before Junk.
-- Gear Sets is a view, not a category: its nodes carry items, an item can sit in several sets, and every item
-- keeps its category as well.
function BagLogic.tree(categories, sets, pinned)
    local nodes, byKey, top = {}, {}, {}
    local function node(c)
        local n = { key = c.key, name = c.name, icon = c.icon, parent = c.parent, children = {} }
        byKey[c.key] = n
        nodes[#nodes + 1] = n
        return n
    end
    for _, c in ipairs(categories) do
        node(c)
    end
    for _, n in ipairs(nodes) do
        local p = n.parent and byKey[n.parent]
        if p then
            p.children[#p.children + 1] = n
        else
            top[#top + 1] = n
        end
    end
    if sets and #sets > 0 then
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
        top[#top + 1] = view
    end
    for _, v in ipairs(pinned or {}) do
        top[#top + 1] = {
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
    return top
end

-- Songbook answers whether a category sits inside another; GFAS's own views (gfas: keys) are not its to answer.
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

-- item count per key; a parent counts what its categories hold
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

-- Recent Items: the newest gains first, at most RECENT_MAX. last holds the counts of the previous read; with no
-- previous read nothing is new, so logging in does not mark the whole bag.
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

-- The game locks a stack while it sits in a trade, mail or auction, so a merged row's button moves on to the
-- next stack that is still free.
function BagLogic.freeStack(e, isLocked)
    for _, st in ipairs(e.stacks or { e }) do
        if not isLocked(st.bag, st.slot) then
            return { bag = st.bag, slot = st.slot, locked = false }
        end
    end
    return { bag = e.bag, slot = e.slot, locked = true }
end

local SLOT_TAKES = {
    [1] = "HEAD",
    [2] = "NECK",
    [3] = "SHOULDER",
    [4] = "BODY",
    [5] = "CHEST ROBE",
    [6] = "WAIST",
    [7] = "LEGS",
    [8] = "FEET",
    [9] = "WRIST",
    [10] = "HAND",
    [11] = "FINGER",
    [12] = "FINGER",
    [13] = "TRINKET",
    [14] = "TRINKET",
    [15] = "CLOAK",
    [16] = "WEAPON 2HWEAPON WEAPONMAINHAND",
    [17] = "WEAPON WEAPONOFFHAND SHIELD HOLDABLE",
    [18] = "RANGED RANGEDRIGHT THROWN RELIC",
    [19] = "TABARD",
}

-- Whether an item with this equip location can go in that character slot, so it can swap with what was there.
function BagLogic.slotTakes(invSlot, equipLoc)
    local takes = SLOT_TAKES[invSlot]
    local loc = equipLoc and equipLoc:match("^INVTYPE_(.+)$")
    if not (takes and loc) then
        return false
    end
    for t in takes:gmatch("%S+") do
        if t == loc then
            return true
        end
    end
    return false
end

-- Where a split stack goes: its own bag first, then plain bags, then a profession bag that takes the item.
-- bagList: { bag, family, free = { slots }, reagent = true for the reagent bag } in bag order; family 0 is a plain bag.
function BagLogic.splitTargets(srcBag, itemFamily, bagList, isReagent)
    local function fits(b)
        if b.reagent then
            return isReagent == true
        end
        return b.family == 0 or bit.band(itemFamily or 0, b.family) ~= 0
    end
    local order = {}
    for _, b in ipairs(bagList) do
        if b.bag == srcBag then
            order[#order + 1] = b
        end
    end
    for _, b in ipairs(bagList) do
        if b.bag ~= srcBag and b.family == 0 then
            order[#order + 1] = b
        end
    end
    for _, b in ipairs(bagList) do
        if b.bag ~= srcBag and b.family ~= 0 then
            order[#order + 1] = b
        end
    end
    local out = {}
    for _, b in ipairs(order) do
        if fits(b) then
            for _, slot in ipairs(b.free) do
                out[#out + 1] = { bag = b.bag, slot = slot }
            end
        end
    end
    return out
end

-- Only plain bags count as free: the game says the bags are full when they are, whatever the reagent bag or a
-- profession bag still has room for.
-- bagList: { free = n, slots = n, family, reagent = true for the reagent bag }.
function BagLogic.freeCounts(bagList)
    local c = { general = 0, generalSlots = 0, reagent = 0, profession = 0, hasReagent = false, hasProfession = false }
    for _, b in ipairs(bagList) do
        if b.reagent then
            c.reagent, c.hasReagent = c.reagent + (b.free or 0), true
        elseif (b.family or 0) ~= 0 then
            c.profession, c.hasProfession = c.profession + (b.free or 0), true
        else
            c.general, c.generalSlots = c.general + (b.free or 0), c.generalSlots + (b.slots or 0)
        end
    end
    return c
end

local function apart(c)
    local s = ""
    if c.hasReagent then
        s = s .. " + " .. c.reagent .. " reagent"
    end
    if c.hasProfession then
        s = s .. " + " .. c.profession .. " profession"
    end
    return s
end

function BagLogic.freeLabel(c)
    return c.general .. " Slots Free" .. apart(c)
end

function BagLogic.usedLabel(c)
    return (c.generalSlots - c.general)
        .. " / "
        .. c.generalSlots
        .. " Slots"
        .. apart(c)
        .. (apart(c) ~= "" and " free" or "")
end

-- Syndicator keeps no bag family, so a count from it cannot leave the special bags out.
function BagLogic.allBagsLabel(text)
    return text .. " (all bags)"
end

function BagLogic.splitTarget(srcBag, itemFamily, bagList, isReagent)
    local t = BagLogic.splitTargets(srcBag, itemFamily, bagList, isReagent)[1]
    if t then
        return t.bag, t.slot
    end
end

-- The most a split can take: up to a full stack, always leaving one behind.
function BagLogic.splitMax(total, maxStack)
    return math.max(math.min(total - 1, maxStack or total), 1)
end

-- How a split of n comes out of a row's stacks ({ bag, slot, count, locked }), as EllesmereUI does it:
-- a stack that already holds n only comes apart, else the smallest bigger one is split (Auto Split splits the
-- biggest), else the biggest is filled up from the rest.
function BagLogic.splitPlan(stacks, n, auto)
    local exact, over, top
    for _, st in ipairs(stacks) do
        if not st.locked then
            if st.count == n then
                exact = exact or st
            end
            if st.count > n and (not over or st.count < over.count) then
                over = st
            end
            if not top or st.count > top.count then
                top = st
            end
        end
    end
    if not top then
        return nil
    end
    if over and (auto or not exact) then
        return { mode = "split", from = auto and top or over, once = not auto }
    end
    if exact then
        return { mode = "apart", piece = exact }
    end
    local rest = {}
    for _, st in ipairs(stacks) do
        if st ~= top and not st.locked then
            rest[#rest + 1] = st
        end
    end
    return { mode = "gather", piece = top, sources = rest }
end

-- One row per item: stacks of the same item add up. Gear with another item level or suffix has another link,
-- so it keeps its own row. The first stack's bag and slot stand for the row (tooltip, clicks).
function BagLogic.merge(entries)
    local out, byKey = {}, {}
    for _, e in ipairs(entries) do
        local key = BagLogic.stackKey(e)
        local row = byKey[key]
        if row then
            row.count = row.count + (e.count or 1)
            row.stacks[#row.stacks + 1] = e
        else
            row = setmetatable({ count = e.count or 1, stacks = { e } }, { __index = e })
            byKey[key] = row
            out[#out + 1] = row
        end
    end
    return out
end

function BagLogic.stackKey(e)
    return e.link or e.itemID
end

-- Actions sorts by what is recommended: auction first, then vendor, then scan, then nothing
local REC_RANK = { auction = 1, vendor = 2, scan = 3 }
local function recRank(e)
    local r = ns.recommendation and not e.bound and ns.recommendation(e)
    return REC_RANK[r] or 4
end
BagLogic.recRank = recRank

-- only gear has an item level worth showing; trade goods carry one too, but it means nothing to the gamer
function BagLogic.gearLevel(e)
    if (e.classID == 2 or e.classID == 4) and (e.ilvl or 0) > 0 then
        return e.ilvl
    end
end

-- The most a whole stack would bring, for choosing what to destroy. A stack that should not be destroyed carries a
-- reason in place of a value; so does one with no price, which is unknown rather than worthless.
local QUEST_CLASS = 12
function BagLogic.worth(e, opts, protected)
    if protected then
        return nil, "protected"
    end
    if e.classID == QUEST_CLASS then
        return nil, "quest"
    end
    if e.inSet then
        return nil, "in a set"
    end
    local count = e.count or 1
    local vendor = (e.vendorUnit or 0) > 0 and e.vendorUnit * count or nil
    local unit = not e.bound and ns.Logic.unitPrice(e)
    local ah = unit and math.floor(ns.Logic.netAH(unit, opts or {}) * count) or nil
    if vendor and (not ah or vendor >= ah) then
        return vendor, "vendor"
    end
    if ah then
        return ah, "auction"
    end
    return nil, "no price"
end

local function ago(secs)
    if secs < 3600 then
        return "under an hour ago"
    end
    if secs < 86400 then
        local h = math.floor(secs / 3600)
        return h .. (h == 1 and " hour ago" or " hours ago")
    end
    local d = math.floor(secs / 86400)
    return d .. (d == 1 and " day ago" or " days ago")
end

-- How a stack's Worth is worked out, line by line, so the number can be checked by hand.
-- age: seconds since the auction price was seen, or nil; money(copper) formats a value.
function BagLogic.worthLines(e, opts, age, money)
    opts = opts or {}
    local count = e.count or 1
    local lines = {}
    if (e.vendorUnit or 0) > 0 then
        lines[#lines + 1] = ("Vendor: %s each x %d = %s"):format(
            money(e.vendorUnit),
            count,
            money(e.vendorUnit * count)
        )
    else
        lines[#lines + 1] = "Vendor: does not buy it"
    end
    local unit = ns.Logic.unitPrice(e)
    if e.bound then
        lines[#lines + 1] = "Auction: bound, cannot be posted"
    elseif not unit then
        lines[#lines + 1] = "Auction: no price seen"
    else
        local gross = unit * count
        local net = math.floor(ns.Logic.netAH(unit, opts) * count)
        if opts.cutOn then
            lines[#lines + 1] = ("Auction: %s each x %d = %s, less the 5%% cut = %s"):format(
                money(unit),
                count,
                money(gross),
                money(net)
            )
        else
            lines[#lines + 1] = ("Auction: %s each x %d = %s"):format(money(unit), count, money(net))
        end
        lines[#lines + 1] = "Auction price seen " .. (age and ago(age) or "at an unknown time")
    end
    local v, won = BagLogic.worth(e, opts)
    if v then
        lines[#lines + 1] = ("Worth: %s, the %s pays more"):format(
            money(v),
            won == "auction" and "auction house" or "vendor"
        )
    else
        lines[#lines + 1] = "Worth: no price, so it is listed after every priced stack"
    end
    return lines
end

-- The Make room list: one row per stack, the one to destroy first on top. Protected, quest and equipment-set
-- stacks are never offered; stacks with no price follow every priced one.
-- isIgnored hides an item from this list only, on this character; it protects nothing.
function BagLogic.makeRoom(stacks, opts, isProtected, isIgnored)
    local out = {}
    for _, e in ipairs(stacks) do
        local v, why = BagLogic.worth(e, opts, isProtected and isProtected(e.itemID))
        if (v or why == "no price") and not (isIgnored and isIgnored(e.itemID)) then
            out[#out + 1] = { e = e, worth = v, won = why }
        end
    end
    table.sort(out, function(a, b)
        if (a.worth ~= nil) ~= (b.worth ~= nil) then
            return a.worth ~= nil
        end
        if a.worth and a.worth ~= b.worth then
            return a.worth < b.worth
        end
        local an, bn = a.e.name or "", b.e.name or ""
        if an ~= bn then
            return an < bn
        end
        if a.e.bag ~= b.e.bag then
            return (a.e.bag or 0) < (b.e.bag or 0)
        end
        return (a.e.slot or 0) < (b.e.slot or 0)
    end)
    return out
end

local function sortItems(list, sortKey, descending)
    table.sort(list, function(a, b)
        local av, bv
        if sortKey == "count" then
            av, bv = a.count or 1, b.count or 1
        elseif sortKey == "profit" then
            local o = ns.db and ns.db().opts or {}
            local pa = a.vendorUnit and ns.Logic.profitEa(a, o)
            local pb = b.vendorUnit and ns.Logic.profitEa(b, o)
            av, bv =
                (pa or -math.huge) * (pa and (a.count or 1) or 1), (pb or -math.huge) * (pb and (b.count or 1) or 1)
        elseif sortKey == "actions" then
            -- negated, so the first click (most first) puts the best recommendation at the top
            av, bv = -recRank(a), -recRank(b)
        elseif sortKey == "tags" then
            local d = ns.db and ns.db()
            av, bv =
                d and table.concat(ns.Logic.tags(d, a), ",") or "", d and table.concat(ns.Logic.tags(d, b), ",") or ""
        elseif sortKey == "ilvl" then
            av, bv = BagLogic.gearLevel(a) or 0, BagLogic.gearLevel(b) or 0
        elseif sortKey == "req" then
            av, bv = a.reqLevel or 0, b.reqLevel or 0
        elseif sortKey == "vendor" then
            av, bv = (a.vendorUnit or 0) * (a.count or 1), (b.vendorUnit or 0) * (b.count or 1)
        elseif sortKey == "ah" then
            av, bv = (ns.Logic.unitPrice(a) or 0) * (a.count or 1), (ns.Logic.unitPrice(b) or 0) * (b.count or 1)
        end
        if av ~= nil and av ~= bv then
            if descending then
                return av > bv
            end
            return av < bv
        end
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
    end)
end

-- The sidebar's top part is the area you are in (All Items, or a pinned view such as Protected); its categories
-- below filter within that area. The entries an area holds:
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

-- The list to draw: { kind = "parent" | "category", node, count } headers and { kind = "item", e } rows, in sidebar
-- order. selected: a category key from the tree, or nil for every category. matches(e): the search. An item whose
-- category is not in the tree (still loading) goes under Loading at the end. hideEmpty leaves out headers with
-- nothing under them.
function BagLogic.rows(entries, tree, selected, matches, opts)
    opts = opts or {}
    if songbookPick(selected) then
        entries = picked(entries, selected)
    end
    local by = {}
    local loading = {}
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
    local out = {}
    local function emit(n, depth)
        local items = by[n.key] or {}
        if n.view and #n.children == 0 then
            items = {}
            for _, e in ipairs(entries) do
                if n.items[e.itemID] and (not matches or matches(e)) then
                    items[#items + 1] = e
                end
            end
        end
        local inside = 0
        local childRows = {}
        local saved = out
        out = childRows
        for _, c in ipairs(n.children) do
            inside = inside + emit(c, depth + 1)
        end
        out = saved
        local total = #items + inside
        if total == 0 and opts.hideEmpty then
            return 0
        end
        out[#out + 1] = { kind = #n.children > 0 and "parent" or "category", node = n, count = total, depth = depth }
        if not (opts.collapsed and opts.collapsed[n.key]) then
            sortItems(items, opts.sortKey or "name", opts.descending)
            for _, e in ipairs(items) do
                out[#out + 1] = { kind = "item", e = e, depth = depth }
                if e.stacks and #e.stacks > 1 and opts.openStacks and opts.openStacks[BagLogic.stackKey(e)] then
                    for i, st in ipairs(e.stacks) do
                        out[#out + 1] = { kind = "item", e = st, depth = depth, stack = true, parent = e, index = i }
                    end
                end
            end
            for _, r in ipairs(childRows) do
                out[#out + 1] = r
            end
        end
        return total
    end
    local roots = tree
    if selected then
        local n = BagLogic.find(tree, selected)
        roots = n and { n } or {}
    end
    -- a picked sub-category keeps its main category's header above it
    local parent = selected and BagLogic.parentOf(tree, selected)
    if parent and roots[1] then
        local at = #out + 1
        local shown = emit(roots[1], 1)
        if shown > 0 or not opts.hideEmpty then
            table.insert(out, at, { kind = "parent", node = parent, count = shown, depth = 0 })
            if opts.collapsed and opts.collapsed[parent.key] then
                for i = #out, at + 1, -1 do
                    out[i] = nil
                end
            end
        end
    else
        for _, n in ipairs(roots) do
            if selected or not n.view then
                emit(n, 0)
            end
        end
    end
    if not selected and #loading > 0 then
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
    return out
end

-- A view split into sections, each with the categories inside it. defs: { key, name, has(e), strip } in order; an
-- item goes to the first section that has it. A strip section has no header row: its title is drawn above the
-- column headers instead. Returns the rows and, per section key, its items in the order they are drawn.
function BagLogic.sections(entries, tree, selected, matches, opts, defs)
    opts = opts or {}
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
    local out, order = {}, {}
    for _, def in ipairs(defs) do
        local inner = BagLogic.rows(split[def.key], tree, selected, matches, opts)
        local items = {}
        for _, r in
            ipairs(
                BagLogic.rows(
                    split[def.key],
                    tree,
                    selected,
                    matches,
                    { hideEmpty = true, sortKey = opts.sortKey, descending = opts.descending }
                )
            )
        do
            if r.kind == "item" then
                items[#items + 1] = r.e
            end
        end
        order[def.key] = items
        local folded = opts.collapsed and opts.collapsed[def.key]
        if #items > 0 then
            out[#out + 1] = {
                kind = "parent",
                node = { key = def.key, name = def.name, children = {} },
                count = #items,
                depth = 0,
                section = true,
            }
        end
        if not folded and #items > 0 then
            for _, r in ipairs(inner) do
                r.inSection = def.key
                r.depth = (r.depth or 0) + 1
                out[#out + 1] = r
            end
        end
    end
    return out, order
end

-- The item posting goes to next: the one picked by hand while it is still queued, else the first in the queue's
-- order not skipped this visit; once every one has been skipped, the skips are forgotten and it starts over.
-- chosen is an item right-clicked anywhere in the Auction view, so it is looked for in pool (all of it), not only the queue
-- done holds what was posted this visit: an item queued every visit can still be in the bags (part of a stack posted)
function BagLogic.postNext(queue, skipped, chosen, pool, done)
    done = done or {}
    if chosen then
        for _, e in ipairs(pool or queue) do
            if BagLogic.stackKey(e) == chosen then
                return e
            end
        end
    end
    -- damaged gear cannot be posted until repaired, so posting passes it by unless picked by hand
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
    -- achievement_goblinhead; icons go by file ID
    { key = "auction", label = "Auction", icon = 463874 },
    -- inv_misc_coin_02, by file ID like the others
    { key = "vendor", label = "Vendor", icon = 133785 },
    { key = "mail", label = "Mail", icon = "Interface\\Icons\\INV_Letter_15" },
    -- achievement_guildperk_mobilebanking; newer icons load only by file ID
    { key = "bank", label = "Bank", icon = 413587 },
    { key = "protect", label = "Protect", icon = "Interface\\PetBattles\\PetBattle-LockIcon" },
}

local WEAPON, ARMOR = 2, 4

-- Uncommon to epic weapons and armor; everything else gives nothing to an enchanter.
function BagLogic.canDisenchant(e)
    local q = e.quality or 1
    return q >= 2 and q <= 4 and (e.classID == WEAPON or e.classID == ARMOR)
end

-- How one action button looks for a row. ctx: protected, queued (action key), always, rec ("vendor" or
-- "auction"). Returns enabled, queue state ("once", "always" or nil), recommended, pressed.
function BagLogic.actionState(e, act, ctx)
    if act == "protect" then
        return true, nil, false, (ctx.protected or ctx.partProtect) and true or false
    end
    -- the bank cannot lose an item, so protection leaves it alone; the others ask first (BagLogic.needsConfirm)
    if ctx.protected and act ~= "bank" and not BagLogic.CONFIRMS[act] then
        return false, nil, false, false
    end
    local enabled = true
    if act == "auction" or act == "mail" then
        enabled = not e.bound
    elseif act == "vendor" then
        enabled = (e.vendorUnit or 0) > 0
    end
    local queued = ctx.queued == act and (ctx.always and "always" or "once") or nil
    return enabled, queued, enabled and ctx.rec == act, false
end

BagLogic.CONFIRMS = { auction = true, vendor = true, mail = true }

-- An action that would reach protected ones asks first; spare ones above the protected amount go without asking,
-- and a click that takes the item off the queue never asks.
function BagLogic.needsConfirm(act, ctx)
    if not BagLogic.CONFIRMS[act] or ctx.override == act or ctx.queued == act then
        return false
    end
    return ctx.protected or (ctx.partProtect or 0) >= (ctx.held or 1)
end

-- The items a view shows, folds ignored, each once.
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

-- Queued and recommended are counted apart: queuing an item elsewhere does not change what is recommended.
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

-- The footer's filter: the items one of its counts covers.
function BagLogic.footMatch(act, e, ctx)
    if act == "protect" then
        return (ctx.protected or ctx.partProtect) and true or false
    end
    if ctx.protected then
        return (act == "bank" or ctx.override == act) and ctx.queued == act
    end
    return ctx.queued == act or recommended(act, e, ctx)
end

-- A filtered row queued for another action stays in the list, faded.
function BagLogic.footMoved(act, e, ctx)
    if not BagLogic.footMatch(act, e, ctx) then
        return true
    end
    return act ~= "protect" and ctx.queued ~= nil and ctx.queued ~= act
end

-- History: what left this character's bags, newest first. Mail and auctions are saved for the ruleset, so
-- other characters' lines are left out; an auction that expired brought the item back, so it is not listed.
-- profitMode "gain" shows an auction sale as what it brought above the vendor price, when vendorFor knows it
function BagLogic.history(sold, mailLog, auctionLog, me, known, profitMode, vendorFor)
    local out = {}
    local function add(r, how, count, gold)
        local k = known and r.name and known[r.name] or {}
        out[#out + 1] = {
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
                local gold = r.received
                if profitMode == "gain" then
                    local k = known and r.name and known[r.name] or {}
                    local v = vendorFor and vendorFor(r.name, r.itemID or k.itemID)
                    gold = v and gold and (gold - v * (r.count or 1)) or nil
                end
                add(r, "Sold at auction", r.count, gold)
            end
        end
    end
    table.sort(out, function(a, b)
        return a.t > b.t
    end)
    return out
end

local HIST_FIELD = { name = "name", count = "count", vendor = "how", ah = "t", profit = "gold" }

-- History under headers, keeping the list's own sort inside each: by day (newest first) or by category (by name).
-- groupOf(rec) gives a group's key and title; a day key must sort as text in date order.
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

-- What left since `since`, from History's rows: items and gold for each way it went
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

-- History by a column (the item list's keys); with none, newest first. Ties stay newest first.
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

-- The small line under an item's name: how it binds, then any protected amount (left in the line's own color).
-- full: the whole item is protected; keep: how many of it are; inView: the Protected view, which shows the total
-- Items on the Protected or Auto-Sell list that are not in the bags, under a header of their own, as history-style
-- rows: the only place such an item can be seen or taken off the list.
function BagLogic.ruleRows(rule, db, carried, query, collapsed)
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
    local out = {}
    for _, id in ipairs(ids) do
        if not carried[id] then
            local name, link, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(id)
            name = name or ("item " .. id)
            if (query or "") == "" or Logic.matches(query, name, "") then
                local how
                if rule == "protect" then
                    local v = db.ignore[id]
                    how = v ~= nil
                            and (Logic.ignoreScope(db, id, db.charName, 3) .. (Logic.ignoreLeft(v, time()) and (", " .. Logic.ignoreLeft(
                                v,
                                time()
                            )) or ""))
                        or ("Protected " .. db.keep[id])
                end
                out[#out + 1] = {
                    kind = "log",
                    rule = rule,
                    itemID = id,
                    name = name,
                    link = link,
                    icon = icon,
                    quality = quality or 1,
                    how = how or "",
                    t = 0,
                }
            end
        end
    end
    table.sort(out, function(a, b)
        return a.name < b.name
    end)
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

function BagLogic.underLine(e)
    if e.boe then
        return "|cff4cff6aBinds when equipped|r"
    end
    if e.bound then
        return "|cffa8a8a8" .. (e.bindText or "Soulbound") .. "|r"
    end
end

-- History for the new design: one event per item or amount of money moved, read from where each is stored (vendor
-- sales here, auctions in Going Rate, mail in Signed, Sealed, Delivered), never copied. money is copper, + in, - out.
-- eventId is source | sourceKey | part, so one stored record can never give the same event twice.
local HOW = {
    vendorSold = "Sold to vendor",
    vendorBoughtBack = "Bought back",
    vendorBought = "Bought from vendor",
    auctionPosted = "Posted",
    auctionSold = "Sold at auction",
    auctionExpired = "Expired",
    auctionCancelled = "Cancelled",
    auctionBought = "Bought",
    mailSent = "Mailed to",
    mailTaken = "Taken from",
    auctionWon = "Won at auction",
    auctionOutbid = "Outbid, refunded",
    codPaid = "Paid COD to",
    bidPlaced = "Bid placed",
}
BagLogic.EVENT_HOW = HOW
local PLACE_WORDS = { vendor = "vendor", auction = "auction house", mail = "mailbox mail" }

function BagLogic.historyEvents(src)
    local out = {}
    local function add(e)
        e.eventId = e.source .. "|" .. tostring(e.sourceKey) .. "|" .. tostring(e.part or 1)
        e.part = nil
        e.characterKey = e.characterKey or src.me
        out[#out + 1] = e
    end
    for i, r in ipairs(src.sold or {}) do
        local key = tostring(r.t) .. ":" .. tostring(r.itemID) .. ":" .. i
        add({
            source = "vendorSale",
            sourceKey = key,
            observedAt = r.t,
            eventType = "vendorSold",
            place = "vendor",
            itemId = r.itemID,
            itemLink = r.link,
            itemName = r.name,
            quantity = r.count or 1,
            money = r.total or 0,
        })
        if r.back then
            add({
                source = "vendorSale",
                sourceKey = key,
                part = 2,
                observedAt = r.back,
                eventType = "vendorBoughtBack",
                place = "vendor",
                itemId = r.itemID,
                itemLink = r.link,
                itemName = r.name,
                quantity = r.count or 1,
                money = -(r.total or 0),
            })
        end
    end
    for i, r in ipairs(src.bought or {}) do
        add({
            source = "vendorPurchase",
            sourceKey = tostring(r.t) .. ":" .. tostring(r.itemID) .. ":" .. i,
            observedAt = r.t,
            eventType = "vendorBought",
            place = "vendor",
            itemId = r.itemID,
            itemLink = r.link,
            itemName = r.name,
            quantity = r.count or 1,
            money = -(r.total or 0),
        })
    end
    for _, p in ipairs(src.posts or {}) do
        add({
            source = "ownAuction",
            sourceKey = p.auctionId or p.postedAt,
            observedAt = p.postedAt,
            eventType = "auctionPosted",
            place = "auction",
            itemId = p.itemId,
            itemName = p.itemName,
            quantity = p.quantity or 1,
            money = -(p.deposit or 0),
            characterKey = p.character,
        })
        local ended = p.outcome and p.endedAt
        if ended then
            local sold = p.outcome == "sold"
            add({
                source = "ownAuction",
                sourceKey = p.auctionId or p.postedAt,
                part = 2,
                observedAt = p.endedAt,
                eventType = sold and "auctionSold" or p.outcome == "expired" and "auctionExpired" or "auctionCancelled",
                place = "auction",
                itemId = p.itemId,
                itemName = p.itemName,
                quantity = sold and (p.soldQuantity or p.quantity) or p.quantity or 1,
                money = sold and (p.amountReceived or 0) or 0,
                characterKey = p.character,
            })
        end
    end
    for _, b in ipairs(src.purchases or {}) do
        add({
            source = "purchase",
            sourceKey = b.purchaseId or b.purchasedAt,
            observedAt = b.purchasedAt,
            eventType = "auctionBought",
            place = "auction",
            itemId = b.itemId,
            itemName = b.itemName,
            quantity = b.quantity or 1,
            money = -(b.totalPaid or 0),
            counterparty = b.sellerName,
            characterKey = b.character,
        })
    end
    -- a bid's gold leaves when it is placed, so a won auction whose bid is logged pays nothing more
    local loggedBids = {}
    for _, b in ipairs(src.bids or {}) do
        add({
            source = "bid",
            sourceKey = b.bidId or b.placedAt,
            observedAt = b.placedAt,
            eventType = "bidPlaced",
            place = "auction",
            itemId = b.itemId,
            itemName = b.itemName,
            quantity = b.quantity or 1,
            money = -(b.amount or 0),
            counterparty = b.sellerName,
            characterKey = b.character,
        })
        local key = tostring(b.itemId) .. ":" .. tostring(b.amount)
        loggedBids[key] = (loggedBids[key] or 0) + 1
    end
    for _, m in ipairs(src.sent or {}) do
        local key = m.sendRunId or m.sentAt
        for j, a in ipairs(m.attachments or {}) do
            add({
                source = "sentMail",
                sourceKey = key,
                part = j,
                observedAt = m.sentAt,
                eventType = "mailSent",
                place = "mail",
                itemId = a.itemId,
                itemLink = a.itemLink,
                quantity = a.quantity or 1,
                money = 0,
                counterparty = m.recipientName,
            })
        end
        if (m.moneyCopper or 0) > 0 then
            add({
                source = "sentMail",
                sourceKey = key,
                part = "money",
                observedAt = m.sentAt,
                eventType = "mailSent",
                place = "mail",
                quantity = 0,
                money = -m.moneyCopper,
                counterparty = m.recipientName,
            })
        end
    end
    -- an auction house mail's gold is the sale Going Rate already gives, so only other mail counts as taken
    for _, m in ipairs(src.received or {}) do
        local won = m.auction and m.auction.kind == "won"
        if won then
            local paid = m.auction.invoice and m.auction.invoice.bidCopper or 0
            local first = m.attachments and m.attachments[1]
            local key = first and (tostring(first.itemId) .. ":" .. tostring(paid))
            if key and (loggedBids[key] or 0) > 0 then
                loggedBids[key] = loggedBids[key] - 1
                paid = 0
            end
            for j, a in ipairs(m.attachments or {}) do
                if a.takenAt then
                    add({
                        source = "receivedMail",
                        sourceKey = m.receivedMailId,
                        part = j,
                        observedAt = a.takenAt,
                        eventType = "auctionWon",
                        place = "auction",
                        itemId = a.itemId,
                        itemLink = a.itemLink,
                        quantity = a.quantity or 1,
                        money = j == 1 and paid > 0 and -paid or 0,
                        counterparty = m.auction.invoice and m.auction.invoice.otherPlayerName or nil,
                    })
                end
            end
        elseif m.auction and m.auction.kind == "outbid" then
            if m.moneyTakenAt and (m.moneyCopper or 0) > 0 then
                add({
                    source = "receivedMail",
                    sourceKey = m.receivedMailId,
                    part = "money",
                    observedAt = m.moneyTakenAt,
                    eventType = "auctionOutbid",
                    place = "auction",
                    quantity = 0,
                    money = m.moneyCopper,
                })
            end
        end
        if not m.auction then
            -- a COD is paid once, when the first of its items is taken
            local firstTaken
            for _, a in ipairs(m.attachments or {}) do
                if a.takenAt and (not firstTaken or a.takenAt < firstTaken) then
                    firstTaken = a.takenAt
                end
            end
            if firstTaken and (m.codCopper or 0) > 0 then
                add({
                    source = "receivedMail",
                    sourceKey = m.receivedMailId,
                    part = "cod",
                    observedAt = firstTaken,
                    eventType = "codPaid",
                    place = "mail",
                    quantity = 0,
                    money = -m.codCopper,
                    counterparty = m.senderName,
                })
            end
            for j, a in ipairs(m.attachments or {}) do
                if a.takenAt then
                    add({
                        source = "receivedMail",
                        sourceKey = m.receivedMailId,
                        part = j,
                        observedAt = a.takenAt,
                        eventType = "mailTaken",
                        place = "mail",
                        itemId = a.itemId,
                        itemLink = a.itemLink,
                        quantity = a.quantity or 1,
                        money = 0,
                        counterparty = m.senderName,
                    })
                end
            end
            if m.moneyTakenAt and (m.moneyCopper or 0) > 0 then
                add({
                    source = "receivedMail",
                    sourceKey = m.receivedMailId,
                    part = "money",
                    observedAt = m.moneyTakenAt,
                    eventType = "mailTaken",
                    place = "mail",
                    quantity = 0,
                    money = m.moneyCopper,
                    counterparty = m.senderName,
                })
            end
        end
    end
    table.sort(out, function(a, b)
        if (a.observedAt or 0) ~= (b.observedAt or 0) then
            return (a.observedAt or 0) > (b.observedAt or 0)
        end
        return a.eventId < b.eventId
    end)
    return out
end

-- History's list rows from events; info(itemId) gives name, icon and quality. place narrows them to one place.
function BagLogic.eventRows(events, info, place, query, matches)
    local rows = {}
    for _, e in ipairs(events) do
        if not place or e.place == place then
            local name, icon, quality
            if e.itemId or e.itemLink then
                name, icon, quality = info(e.itemLink or e.itemId)
            end
            name = e.itemId and (e.itemName or name) or "Gold"
            local how = HOW[e.eventType] .. (e.counterparty and (" " .. e.counterparty) or "")
            -- the place's name is searched too, so "vendor" or "mailbox" narrows the whole History to one place
            if not query or query == "" or matches(query, name or "", how .. " " .. PLACE_WORDS[e.place]) then
                rows[#rows + 1] = {
                    kind = "log",
                    t = e.observedAt or 0,
                    name = name,
                    itemID = e.itemId,
                    link = e.itemLink,
                    icon = e.itemId and icon or 133784,
                    quality = quality,
                    how = how,
                    count = e.itemId and e.quantity or nil,
                    gold = e.money ~= 0 and e.money or nil,
                    event = e,
                }
            end
        end
    end
    return rows
end

return BagLogic
