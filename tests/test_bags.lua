local ns = {}
assert(loadfile("tests/ssd_names.lua"))()
assert(loadfile("tests/load_logic.lua"))(ns, "Logic")
assert(loadfile("tests/load_logic.lua"))(ns, "BagLogic")
local B = ns.BagLogic
local fails = 0
local function eq(a, b, msg)
    if a ~= b then
        fails = fails + 1
        print("FAIL " .. msg .. ": got " .. tostring(a) .. " want " .. tostring(b))
    end
end

local cats = {
    { key = "junk", name = "Junk" },
    { key = "quest_starters", name = "Quest Starters", parent = "quests" },
    { key = "custom:1", name = "Herbs" },
    { key = "camp", name = "Camp", parent = "field_kit" },
    { key = "supplies", name = "Supplies", parent = "field_kit" },
    { key = "materials", name = "Materials", parent = "professions" },
    { key = "field_kit", name = "Field Kit" },
    { key = "professions", name = "Professions" },
    { key = "quests", name = "Quests" },
    { key = "miscellaneous", name = "Miscellaneous" },
}
local tree = B.tree(cats)
local keys = {}
for i, n in ipairs(tree) do
    keys[i] = n.key
end
eq(
    table.concat(keys, ","),
    "field_kit,professions,quests,custom:1,junk,miscellaneous",
    "top level in sidebar order, the player's own before Junk"
)
eq(tree[1].children[1].key, "camp", "children keep Songbook's order")
eq(#tree[1].children, 2, "both children under Field Kit")
eq(B.find(tree, "materials").name, "Materials", "find a child")
local parentOf = {}
for _, c in ipairs(cats) do
    parentOf[c.key] = c.parent
end
B.setInside(function(key, top)
    while key do
        if key == top then
            return true
        end
        key = parentOf[key]
    end
    return false
end)

local function it(name, key, over)
    local e = { name = name, category = key, count = 1, vendorUnit = 10, bag = 0, slot = 1 }
    for k, v in pairs(over or {}) do
        e[k] = v
    end
    return e
end
local entries = {
    it("Tent", "camp"),
    it("Potion", "supplies", { count = 5 }),
    it("Bread", "supplies"),
    it("Silk", "materials"),
    it("Odd", nil),
    it("Old", "custom:9"),
}
local c = B.counts(entries, tree)
eq(c.field_kit, 3, "parent count adds its children")
eq(c.supplies, 2, "child count")
eq(c.all, 6, "all items")

local rows = B.rows(entries, tree, nil, nil, { hideEmpty = true })
eq(rows[1].kind, "parent", "Field Kit header first")
eq(rows[1].count, 3, "with its count")
eq(rows[2].kind, "category", "then Camp")
eq(rows[2].node.key, "camp", "Camp")
eq(rows[3].e.name, "Tent", "Camp's item")
eq(rows[4].node.key, "supplies", "then Supplies")
eq(rows[5].e.name, "Bread", "sorted by name")
eq(rows[6].e.name, "Potion", "Potion after Bread")
eq(rows[7].node.key, "professions", "Professions next")
do
    local fieldKit = 0
    for _, r in ipairs(B.rows(entries, tree, "field_kit", nil, { hideEmpty = true })) do
        if r.kind == "item" then
            fieldKit = fieldKit + 1
        end
    end
    eq(fieldKit, 3, "a picked category lists what Songbook says is inside it")
    eq(#B.shown(entries, tree, "field_kit"), 3, "and so do the footer counts")
    B.setInside(function(key, top)
        return key == top
    end)
    eq(#B.shown(entries, tree, "field_kit"), 0, "Songbook decides, not the sidebar tree")
    B.setInside(function(key, top)
        while key do
            if key == top then
                return true
            end
            key = parentOf[key]
        end
        return false
    end)
end
local last = rows[#rows]
eq(last.kind, "item", "loading items at the end")
eq(rows[#rows - 2].node.key, "gfas:loading", "under Loading")
eq(rows[#rows - 2].count, 2, "missing and unknown categories")

rows = B.rows(entries, tree, "field_kit", nil, { hideEmpty = true })
eq(rows[1].node.key, "field_kit", "selecting a parent shows it")
eq(#rows, 6, "and only its categories, no Loading")
rows = B.rows(entries, tree, "supplies", function(e)
    return e.name == "Potion"
end, { hideEmpty = true })
eq(#rows, 3, "search inside a category")
eq(rows[3].e.name, "Potion", "the match")
eq(rows[1].node.key, "field_kit", "a picked sub-category keeps its main category's header")
eq(rows[1].count, 1, "counting what shows")
eq(rows[2].depth, 1, "the sub-category sits under it as in All Items")
rows = B.rows(entries, tree, nil, nil, { hideEmpty = true, collapsed = { field_kit = true } })
eq(rows[2].node.key, "professions", "a collapsed header hides what is under it")
rows = B.rows(entries, tree, "supplies", nil, { sortKey = "count", descending = true })
eq(rows[3].e.name, "Potion", "sort by count, most first")
do
    local recs = { Potion = "vendor", Bandage = "auction" }
    ns.recommendation = function(e)
        return recs[e.name]
    end
    local two = {
        { itemID = 1, category = "supplies", name = "Potion", count = 1 },
        { itemID = 2, category = "supplies", name = "Bandage", count = 1 },
        { itemID = 3, category = "supplies", name = "Aaa", count = 1 },
    }
    local r = B.rows(two, tree, "supplies", nil, { sortKey = "actions", descending = true })
    eq(r[3].e.name, "Bandage", "sort by recommendation: auction first")
    eq(r[4].e.name, "Potion", "then vendor")
    eq(r[5].e.name, "Aaa", "then nothing recommended")
    ns.recommendation = nil
end
do
    local tags = { Potion = { "Auction always" }, Bandage = { "Vendor once" } }
    ns.db = function()
        return {}
    end
    ns.Logic = ns.Logic or {}
    local realTags = ns.Logic.tags
    ns.Logic.tags = function(_, e)
        return tags[e.name] or {}
    end
    local three = {
        { itemID = 1, category = "supplies", name = "Potion", count = 1, classID = 4, ilvl = 20 },
        { itemID = 2, category = "supplies", name = "Bandage", count = 1, classID = 7, ilvl = 50 },
        { itemID = 3, category = "supplies", name = "Aaa", count = 1, classID = 2, ilvl = 30 },
    }
    local r = B.rows(three, tree, "supplies", nil, { sortKey = "tags" })
    eq(r[3].e.name .. r[4].e.name .. r[5].e.name, "AaaPotionBandage", "sort by tags: untagged first, then by tag")
    r = B.rows(three, tree, "supplies", nil, { sortKey = "ilvl", descending = true })
    eq(r[3].e.name .. r[4].e.name .. r[5].e.name, "AaaPotionBandage", "sort by item level counts only gear")
    ns.Logic.tags, ns.db = realTags, nil
end
rows = B.rows(entries, tree, "field_kit", nil, { hideEmpty = false })
eq(#rows, 6, "nothing empty there to show")
rows = B.rows({}, tree, nil, nil, { hideEmpty = false })
eq(rows[1].count, 0, "empty headers shown when asked")

local stree = B.tree(cats, {
    { id = 1, name = "Feral", icon = 5, items = { [10] = true, [11] = true } },
    { id = 2, name = "Fishing", items = { [11] = true } },
})
local skeys = {}
for i, n in ipairs(stree) do
    skeys[i] = n.key
end
eq(
    table.concat(skeys, ","),
    "field_kit,professions,gfas:sets,quests,custom:1,junk,miscellaneous",
    "Gear Sets after the categories it borrows from"
)
local gear = {
    it("Claws", "armor", { itemID = 10 }),
    it("Pole", "weapons", { itemID = 11 }),
    it("Tent", "camp", { itemID = 12 }),
}
local sc = B.counts(gear, stree)
eq(sc["gfas:set:1"], 2, "a set counts its items")
eq(sc["gfas:set:2"], 1, "an item in two sets counts in each")
eq(sc["gfas:sets"], 2, "Gear Sets counts each item once")
eq(sc.all, 3, "All Items unchanged")
rows = B.rows(gear, stree, nil, nil, { hideEmpty = true })
local seenSets = false
for _, r in ipairs(rows) do
    if r.kind ~= "item" and r.node.view then
        seenSets = true
    end
end
eq(seenSets, false, "All Items lists each item once, under its category")
rows = B.rows(gear, stree, "gfas:sets", nil, { hideEmpty = true })
eq(rows[1].node.key, "gfas:sets", "Gear Sets selected")
eq(rows[2].node.name, "Feral", "then each set")
eq(rows[3].e.name, "Claws", "with its items")
eq(rows[5].node.name, "Fishing", "the second set")
eq(rows[6].e.name, "Pole", "the pole shows in both sets")
eq(#rows, 6, "and nothing else")
rows = B.rows(gear, stree, "gfas:set:2", nil, { hideEmpty = true })
eq(#rows, 3, "one set selected, under Gear Sets")
eq(rows[1].node.key, "gfas:sets", "Gear Sets on top")
eq(rows[3].e.name, "Pole", "its item")

local merged = B.merge({
    { itemID = 1, link = "a", name = "Potion", count = 3, bag = 0, slot = 2 },
    { itemID = 1, link = "a", name = "Potion", count = 5, bag = 1, slot = 4 },
    { itemID = 2, link = "b1", name = "Sword", count = 1 },
    { itemID = 2, link = "b2", name = "Sword", count = 1 },
})
eq(#merged, 3, "two potion stacks become one row, two swords stay apart")
eq(merged[1].count, 8, "the counts add up")
eq(merged[1].bag .. ":" .. merged[1].slot, "0:2", "the first stack stands for the row")
eq(#merged[1].stacks, 2, "the row knows its stacks")
do
    local mtree = { { key = "potions", name = "Potions", children = {} } }
    local m = B.merge({
        { itemID = 1, link = "a", name = "Potion", count = 3, bag = 0, slot = 2, category = "potions" },
        { itemID = 1, link = "a", name = "Potion", count = 5, bag = 1, slot = 4, category = "potions" },
    })
    eq(#B.rows(m, mtree, nil, nil, {}), 2, "a merged row shows its stacks only when opened")
    local open = B.rows(m, mtree, nil, nil, { openStacks = { a = true } })
    eq(#open, 4, "opened, each stack gets a row under it")
    eq(open[3].stack and open[3].e.count, 3, "a stack row holds that one stack")
    eq(open[4].e.slot, 4, "in bag order")
end

do
    local q = { it("Letter", "quests"), it("Note", "quest_starters") }
    local qc = B.counts(q, tree)
    eq(qc.quests, 2, "Quests counts its own items and its sub-categories'")
    local qr = B.rows(q, tree, "quests", nil, { hideEmpty = true })
    eq(qr[1].node.key, "quests", "Quests header")
    eq(qr[2].e.name, "Letter", "its own item sits right under it")
    eq(qr[3].node.key, "quest_starters", "then its sub-category")
    eq(qr[4].e.name, "Note", "with its item")
end

do
    local robe = { quality = 2, classID = 4, vendorUnit = 50 }
    local en, q, rec = B.actionState(robe, "auction", { rec = "auction", queued = "auction", always = true })
    eq(en, true, "auction on")
    eq(q, "always", "queued every visit")
    eq(rec, true, "and recommended")
    eq((B.actionState({ bound = true }, "auction", {})), false, "a bound item cannot be auctioned")
    eq((B.actionState({ bound = true }, "mail", {})), false, "or mailed")
    eq((B.actionState({ vendorUnit = 0 }, "vendor", {})), false, "nothing to sell to a vendor")
    eq((B.actionState(robe, "mail", { protected = true })), true, "protected: Mail still works, after a confirm")
    eq(B.needsConfirm("vendor", { protected = true }), true, "selling a protected item asks first")
    eq(B.needsConfirm("vendor", { partProtect = 3, held = 5 }), false, "spares above the amount sell without asking")
    eq(B.needsConfirm("auction", { partProtect = 5, held = 5 }), true, "with none spare it asks")
    eq(B.needsConfirm("auction", { protected = true, override = "auction" }), false, "not again once passed through")
    eq(B.needsConfirm("auction", { protected = true, queued = "auction" }), false, "nor to take it off the queue")
    eq(B.needsConfirm("bank", { protected = true }), false, "the bank never asks")
    local bankOn, bankQ = B.actionState(robe, "bank", { protected = true, queued = "bank" })
    eq(bankOn, true, "protected: the bank still takes it")
    eq(bankQ, "once", "and shows it queued")
    eq(
        B.footMatch("bank", robe, { protected = true, queued = "bank" }),
        true,
        "the bank count includes a protected item"
    )
    local _, _, _, pressed = B.actionState(robe, "protect", { protected = true })
    eq(pressed, true, "the padlock shows pressed")
    local _, q2 = B.actionState(robe, "mail", { queued = "bank" })
    eq(q2, nil, "only the queued action shows a mark")
end

do
    local items = {
        { itemID = 1, count = 2, vendorUnit = 10, ahUnit = 100, quality = 1 },
        { itemID = 2, count = 1, vendorUnit = 40, quality = 1 },
        { itemID = 3, count = 1, vendorUnit = 40, quality = 1 },
        { itemID = 4, count = 1, vendorUnit = 40, quality = 1 },
        { itemID = 5, count = 1, vendorUnit = 0, quality = 1 },
    }
    local ctx = {
        [1] = { queued = "auction", rec = "auction" },
        [2] = { rec = "vendor" },
        [3] = { queued = "mail", rec = "vendor" },
        [4] = { protected = true },
        [5] = { rec = "vendor" },
    }
    local fc = B.footCounts(items, function(e)
        return ctx[e.itemID]
    end, function(v)
        return v * 0.95
    end)
    eq(fc.auction.queued, 1, "a queued item counts under its action")
    eq(fc.auction.rec, 1, "and under its recommendation too")
    eq(fc.vendor.rec, 2, "queuing elsewhere leaves the recommendation; one that cannot be done is not counted")
    eq(fc.mail.queued, 1, "queued for mail")
    eq(fc.vendor.queued, 0, "nothing queued for the vendor")
    eq(fc.protected, 1, "protected items counted apart")
    eq(fc.value.queued.auction, 190, "auction value after the cut")
    eq(fc.value.rec.vendor, 80, "vendor value of the recommended")
    eq(B.footMatch("vendor", items[3], ctx[3]), true, "the Vendor filter keeps an item queued elsewhere")
    eq(B.footMoved("vendor", items[3], ctx[3]), true, "but shows it moved")
    eq(B.footMoved("vendor", items[2], ctx[2]), false, "a recommended item not queued is not moved")
    eq(B.footMatch("mail", items[3], ctx[3]), true, "the Mail filter keeps a queued item")
    eq(B.footMatch("protect", items[4], ctx[4]), true, "the Protected filter keeps protected items")
    eq(B.footMatch("vendor", items[4], ctx[4]), false, "and no other filter does")
end

do
    local recent = {}
    local lastSeen = B.trackRecent(recent, nil, { { itemID = 1, count = 5 }, { itemID = 2, count = 1 } })
    eq(#recent, 0, "the first read marks nothing")
    lastSeen = B.trackRecent(
        recent,
        lastSeen,
        { { itemID = 1, count = 3 }, { itemID = 1, count = 3 }, { itemID = 2, count = 1 }, { itemID = 3, count = 1 } }
    )
    eq(recent[1] ~= nil and #recent, 2, "a new item and a bigger stack are recent")
    lastSeen = B.trackRecent(
        recent,
        lastSeen,
        { { itemID = 1, count = 6 }, { itemID = 2, count = 2 }, { itemID = 3, count = 1 } }
    )
    eq(recent[1], 2, "the newest gain goes first")
    eq(#recent, 3, "and an item is listed once")
    for id = 10, 30 do
        lastSeen = B.trackRecent(recent, lastSeen, { { itemID = id, count = 1 } })
    end
    eq(#recent, B.RECENT_MAX, "the list keeps the newest few")
    local pinTree = B.tree({ { key = "junk", name = "Junk" } }, nil, {
        { key = "gfas:recent", name = "Recent Items", items = { [7] = true } },
        { key = "gfas:protected", name = "Protected", items = {} },
    })
    eq(pinTree[1].key, "gfas:recent", "Recent Items heads the sidebar")
    eq(pinTree[2].key, "gfas:protected", "then Protected")
    local pinRows = B.rows({ { itemID = 7, category = "junk", name = "Rag" } }, pinTree, nil)
    eq(#pinRows, 2, "All Items does not list a view's items twice")
    pinRows = B.rows({ { itemID = 7, category = "junk", name = "Rag" } }, pinTree, "gfas:recent")
    eq(pinRows[2] and pinRows[2].e.itemID, 7, "Recent Items shows its items")
end

do
    local h = B.history(
        { { t = 30, name = "Rag", count = 2, total = 8 } },
        { { t = 20, name = "Ore", count = 5, to = "Alt", from = "Me" }, { t = 25, name = "Hide", from = "Other" } },
        {
            { t = 10, kind = "posted", name = "Ring", count = 1, from = "Me" },
            { t = 40, kind = "sold", name = "Ring", received = 500, from = "Me" },
            { t = 5, kind = "expired", name = "Ring", from = "Me" },
            { t = 50, kind = "sold", name = "Gem", received = 9, from = "Other" },
        },
        "Me",
        { Ring = { itemID = 9, icon = 99 } }
    )
    eq(#h, 4, "sales, own mail and auctions, not expiries or others' lines")
    eq(h[1].how, "Sold at auction", "newest first")
    eq(h[1].gold, 500, "with what it brought")
    eq(h[1].itemID, 9, "an auction row finds its item by name")
    eq(h[2].how, "Sold", "a vendor sale")
    eq(h[3].how, "Mailed to Alt", "mail names who got it")
    eq(h[4].how, "Posted", "a posting")
    local g = B.history(
        {},
        {},
        {
            { t = 40, kind = "sold", name = "Ring", count = 2, received = 500, from = "Me" },
            { t = 30, kind = "sold", name = "Odd", received = 50, from = "Me" },
        },
        "Me",
        { Ring = { itemID = 9 } },
        "gain",
        function(_, id)
            return id == 9 and 100 or nil
        end
    )
    eq(g[1].gold, 300, "above vendor takes off what the vendor pays for each")
    eq(g[2].gold, nil, "and shows nothing when the vendor price is unknown")
    local list = {
        { t = 300, name = "A", cat = "Cloth" },
        { t = 200, name = "B", cat = "Ore" },
        { t = 100, name = "C", cat = "Cloth" },
    }
    local function byDay(r)
        return r.t >= 200 and "2026-12-31" or "2026-12-30", r.t >= 200 and "Today" or "Yesterday"
    end
    local dayRows = B.historyGroups(list, "day", {}, byDay)
    eq(#dayRows, 5, "a header for each day above its rows")
    eq(dayRows[1].node.name, "Today", "newest day first")
    eq(dayRows[1].count, 2, "counting its rows")
    eq(dayRows[4].node.name, "Yesterday", "then older days")
    dayRows = B.historyGroups(list, "day", { ["gfas:hist:2026-12-31"] = true }, byDay)
    eq(#dayRows, 3, "a folded day hides its rows")
    dayRows = B.historyGroups(list, "category", {}, function(r)
        return r.cat, r.cat
    end)
    eq(dayRows[1].node.name, "Cloth", "categories by name")
    eq(dayRows[2].name, "A", "keeping the sort inside")
    eq(B.historyGroups(list, "none", {}, byDay), list, "None keeps the flat list")
    local tot = B.sessionTotals({
        { t = 50, how = "Sold", count = 2, gold = 8 },
        { t = 60, how = "Sold at auction", count = 1, gold = 500 },
        { t = 70, how = "Mailed to Alt", count = 5 },
        { t = 10, how = "Sold", count = 9, gold = 90 },
        { t = 80, how = "Posted", count = 1 },
    }, 40)
    eq(tot.sold.items, 2, "this session's vendor sales, not older ones")
    eq(tot.sold.gold, 8, "with their gold")
    eq(tot.auctioned.gold, 500, "auction sales")
    eq(tot.mailed.items, 5, "and mail, not postings")
end

do
    local e = { bag = 0, slot = 1, stacks = { { bag = 0, slot = 1 }, { bag = 1, slot = 4 } } }
    local locked = { ["0:1"] = true }
    local function isLocked(b, sl)
        return locked[b .. ":" .. sl]
    end
    local at = B.freeStack(e, isLocked)
    eq(at.bag .. ":" .. at.slot, "1:4", "a locked stack hands the button to the next one")
    eq(at.locked, false, "and the row stays bright")
    locked["1:4"] = true
    at = B.freeStack(e, isLocked)
    eq(at.bag .. ":" .. at.slot .. tostring(at.locked), "0:1true", "all locked: first stack, greyed")
    eq(B.freeStack({ bag = 2, slot = 3 }, isLocked).slot, 3, "a single stack is its own")
end
do
    local list = {
        { bag = 0, family = 0, free = {} },
        { bag = 1, family = 32, free = { 3 } },
        { bag = 2, family = 0, free = { 5 } },
        { bag = 3, family = 0, free = { 1 } },
    }
    eq(table.concat({ B.splitTarget(0, 0, list) }, ":"), "2:5", "a full bag sends the split to the first plain bag")
    eq(table.concat({ B.splitTarget(3, 0, list) }, ":"), "3:1", "its own bag first")
    eq(table.concat({ B.splitTarget(1, 32, list) }, ":"), "1:3", "a herb stays in the herb bag")
    list[3].free, list[4].free = {}, {}
    eq(B.splitTarget(0, 0, list), nil, "a plain item never goes in a herb bag")
    eq(table.concat({ B.splitTarget(0, 32, list) }, ":"), "1:3", "a herb may")
end
do
    local list = { { bag = 0, family = 0, free = {} }, { bag = 5, family = 0, free = { 2 }, reagent = true } }
    eq(B.splitTarget(0, 0, list), nil, "a plain item never goes in the reagent bag, whatever family it reports")
    eq(table.concat({ B.splitTarget(0, 0, list, true) }, ":"), "5:2", "a reagent may")
end
do
    local function texts(list)
        local out = {}
        for _, e in ipairs(list) do
            out[#out + 1] = e.key .. "=" .. e.text
        end
        return table.concat(out, ",")
    end
    local bank = B.freeCounts({ { free = 0, slots = 28, family = 0 }, { free = 4, slots = 16, family = 8 } })
    eq(
        texts(B.slotEntries(bank, 0, 0, true)),
        "bank=28 / 28 used,profession=4 free",
        "a full bank with room only in a profession bag"
    )
    eq(
        texts(B.slotEntries(B.freeCounts({ { free = 10, slots = 28, family = 0 } }), 0, 0, true)),
        "bank=18 / 28 used",
        "a plain bank shows used of all its slots"
    )
    local bagsC = B.freeCounts({ { free = 2, slots = 16, family = 0 }, { free = 0, slots = 20, reagent = true } })
    eq(
        texts(B.slotEntries(bagsC, 0, 0, false)),
        "bags=2 free,reagent=0 free",
        "bags show free slots, reagent bag apart"
    )
    eq(texts(B.slotEntries(nil, 7, 80, false)), "bags=7 free", "a count without bag families is one bag count")
    eq(B.slotEntries(nil, 7, 80, false)[1].body, "Empty slots in all your bags, counted together.", "and says so")
    eq(texts(B.slotEntries(nil, 8, 72, true)), "bank=64 / 72 used", "a bank without bag families is one count")
    for _, e in ipairs(B.slotEntries(bagsC, 0, 0, false)) do
        eq(
            B.SLOT_ICONS[e.key] ~= nil and e.title ~= "" and e.body ~= "",
            true,
            e.key .. " has an icon, header and description"
        )
    end
end
do
    local o = { cutOn = true }
    eq(
        select(2, B.worth({ count = 4, vendorUnit = 25, ahUnit = 100 }, o)),
        "auction",
        "the auction wins when it pays more"
    )
    eq(B.worth({ count = 4, vendorUnit = 25, ahUnit = 100 }, o), 380, "the whole stack, after the 5% cut")
    eq(B.worth({ count = 2, vendorUnit = 50, ahUnit = 40 }, o), 100, "the vendor wins when it pays more")
    eq(
        select(2, B.worth({ count = 1, vendorUnit = 5, ahUnit = 900, bound = true }, o)),
        "vendor",
        "a bound item cannot be posted"
    )
    eq(B.worth({ count = 1, vendorUnit = 0 }, o), nil, "no vendor price and no auction price is not zero")
    eq(select(2, B.worth({ count = 1, vendorUnit = 0 }, o)), "no price", "it reads no price")
    eq(select(2, B.worth({ count = 1, vendorUnit = 10, classID = 12 }, o)), "quest", "a quest item is kept out")
    eq(select(2, B.worth({ count = 1, vendorUnit = 10, inSet = true }, o)), "in a set", "gear in a set is kept out")
    eq(select(2, B.worth({ count = 1, vendorUnit = 10 }, o, true)), "protected", "a protected item is kept out")

    local bag = {
        { itemID = 1, name = "Linen", count = 20, vendorUnit = 1, bag = 0, slot = 1 },
        { itemID = 1, name = "Linen", count = 2, vendorUnit = 1, bag = 1, slot = 4 },
        { itemID = 2, name = "Tent", count = 1, vendorUnit = 500 },
        { itemID = 3, name = "Mystery", count = 1, vendorUnit = 0 },
        { itemID = 4, name = "Bread", count = 5, vendorUnit = 1, ahUnit = 10 },
        { itemID = 5, name = "Letter", count = 1, vendorUnit = 0, classID = 12 },
        { itemID = 6, name = "Set Boots", count = 1, vendorUnit = 2, inSet = true },
        { itemID = 7, name = "Lucky Charm", count = 1, vendorUnit = 1 },
    }
    local list = B.makeRoom(bag, o, function(id)
        return id == 7
    end)
    local order = {}
    for _, r in ipairs(list) do
        order[#order + 1] = r.e.name .. (r.worth and (":" .. r.worth) or "")
    end
    eq(
        table.concat(order, ","),
        "Linen:2,Linen:20,Bread:47,Tent:500,Mystery",
        "one row per stack, cheapest first, no price after; protected, quest and set gear left out"
    )
    eq(list[3].won, "auction", "each row says which price won")
    eq(list[5].won, "no price", "and an unpriced stack says so")
    local kept = B.makeRoom(bag, o, function(id)
        return id == 7
    end, function(id)
        return id == 1
    end)
    eq(kept[1].e.name, "Bread", "an ignored item leaves the list")
    local money = function(copper)
        return copper .. "c"
    end
    local lines = B.worthLines({ count = 5, vendorUnit = 1, ahUnit = 10 }, o, 2 * 86400, money)
    eq(
        table.concat(lines, " | "),
        "Vendor: 1c each x 5 = 5c | Auction: 10c each x 5 = 50c, less the 5% cut = 47c"
            .. " | Auction price seen 2 days ago | Worth: 47c, the auction house pays more",
        "the tooltip shows the sum"
    )
    lines = B.worthLines({ count = 1, vendorUnit = 4, ahUnit = 900, bound = true }, o, nil, money)
    eq(
        lines[2] .. " | " .. lines[3],
        "Auction: bound, cannot be posted | Worth: 4c, the vendor pays more",
        "a bound stack"
    )
    eq(
        B.worthLines({ count = 1, vendorUnit = 0 }, o, nil, money)[3],
        "Worth: no price, so it is listed after every priced stack",
        "an unpriced stack"
    )
end
eq(B.slotTakes(5, "INVTYPE_ROBE"), true, "a robe swaps with a chest piece")
eq(B.slotTakes(16, "INVTYPE_2HWEAPON"), true, "a two-hander takes the main hand")
eq(B.slotTakes(17, "INVTYPE_2HWEAPON"), false, "not the off hand")
eq(B.slotTakes(12, "INVTYPE_FINGER"), true, "either ring slot")
eq(B.slotTakes(1, ""), false, "a non-gear item never swaps")
do
    local a, b, third =
        { bag = 0, slot = 1, count = 20 }, { bag = 0, slot = 2, count = 5 }, { bag = 1, slot = 1, count = 8 }
    local p = B.splitPlan({ a, b, third }, 6, false)
    eq(p.mode, "split", "a stack bigger than the amount is split")
    eq(p.from, third, "Split takes the smallest stack bigger than it")
    eq(p.once, true, "once")
    p = B.splitPlan({ a, b, third }, 6, true)
    eq(p.from, a, "Auto Split takes the biggest")
    eq(p.once, false, "again and again")
    p = B.splitPlan({ a, b, third }, 5, false)
    eq(p.mode .. tostring(p.piece == b), "aparttrue", "a stack of just that size only comes apart")
    p = B.splitPlan({ { bag = 0, slot = 1, count = 4 }, { bag = 0, slot = 2, count = 3 } }, 6, false)
    eq(p.mode .. p.piece.count .. #p.sources, "gather41", "too big for any stack: the biggest is filled from the rest")
    eq(B.splitPlan({ { bag = 0, slot = 1, count = 4, locked = true } }, 2, false), nil, "locked stacks give nothing")
    eq(B.splitMax(31, 20), 20, "up to a full stack")
    eq(B.splitMax(6, 20), 5, "always one left behind")
end
do
    local h = {
        { name = "b", t = 1, gold = 5, count = 1, how = "Sold" },
        { name = "A", t = 3, count = 2, how = "Posted" },
        { name = "c", t = 2, gold = 9, count = 2, how = "Mailed to X" },
    }
    B.sortHistory(h, "name", false)
    eq(h[1].name .. h[2].name .. h[3].name, "Abc", "History by item name, any case")
    B.sortHistory(h, "profit", true)
    eq(h[1].gold, 9, "by gold, most first")
    eq(h[3].gold, nil, "no gold last")
    B.sortHistory(h, "count", true)
    eq(h[1].t .. h[2].t, "32", "equal counts stay newest first")
    eq(#B.sortHistory(h, nil), 3, "no column: left as built, newest first")
end
do
    local setTree = B.tree({ { key = "a", name = "A" }, { key = "b", name = "B" } }, {}, {})
    local e1 = { itemID = 1, name = "One", category = "a" }
    local e2 = { itemID = 2, name = "Two", category = "b" }
    local e3 = { itemID = 3, name = "Three", category = "a" }
    local queued = { [1] = true, [2] = true }
    local defs = {
        {
            key = "q",
            name = "Queued",
            has = function(e)
                return queued[e.itemID]
            end,
        },
        {
            key = "r",
            name = "Recommended",
            has = function(e)
                return e.itemID ~= 2
            end,
        },
        {
            key = "o",
            name = "Other",
            has = function()
                return true
            end,
        },
    }
    local secRows, order = B.sections({ e1, e2, e3 }, setTree, nil, nil, { hideEmpty = true, collapsed = {} }, defs)
    local seq = {}
    for _, r in ipairs(secRows) do
        seq[#seq + 1] = r.kind == "item" and r.e.name or (r.node.key .. r.depth)
    end
    eq(table.concat(seq, ","), "q0,a1,One,b1,Two,r0,a1,Three", "each section has a header that carries its categories")
    eq(#order.q .. #order.r .. #order.o, "210", "each item in its first section only; an empty section has no header")
    secRows = B.sections(
        { e1, e2, e3 },
        setTree,
        nil,
        nil,
        { hideEmpty = true, collapsed = { q = true, r = true } },
        defs
    )
    seq = {}
    for _, r in ipairs(secRows) do
        seq[#seq + 1] = r.kind == "item" and r.e.name or r.node.key
    end
    eq(table.concat(seq, ","), "q,r", "a folded section keeps only its header")
    local skipped = {}
    eq(B.postNext(order.q, skipped).name, "One", "posting starts at the top of the queue")
    skipped[1] = true
    eq(B.postNext(order.q, skipped).name, "Two", "a skipped item is passed over")
    skipped[2] = true
    eq(B.postNext(order.q, skipped).name, "One", "once all are skipped it starts over")
    eq(next(skipped), nil, "and the skips are forgotten")
    eq(B.postNext({}, {}), nil, "nothing queued, nothing next")
    eq(B.postNext(order.q, {}, 2).name, "Two", "an item picked by hand posts next")
    eq(B.postNext(order.q, {}, 9).name, "One", "a pick no longer in the bags is ignored")
    eq(B.postNext(order.q, {}, 3, { e1, e2, e3 }).name, "Three", "an unqueued item picked by hand posts next")
    eq(B.postNext(order.q, {}, nil, nil, { [1] = true }).name, "Two", "an item posted this visit is passed over")
    eq(B.postNext(order.q, {}, nil, nil, { [1] = true, [2] = true }), nil, "once all are posted nothing is next")
    e1.damaged = true
    eq(B.postNext(order.q, {}).name, "Two", "damaged gear is passed over")
    eq(B.postNext(order.q, {}, 1).name, "One", "unless picked by hand")
    e1.damaged = nil
end
do
    eq(B.underLine({ boe = true }), "|cff4cff6aBinds when equipped|r", "an unbound BoE item says so under its name")
    eq(B.underLine({ bound = true }), "|cffa8a8a8Soulbound|r", "a bound item says Soulbound")
    eq(
        B.underLine({ bound = true, bindText = "Account Bound" }),
        "|cffa8a8a8Account Bound|r",
        "in the tooltip's own words"
    )
    eq(B.underLine({}), nil, "nothing for an item that does not bind")
end
do
    local full =
        B.freeCounts({ { free = 0, family = 0 }, { free = 0, family = 0 }, { free = 8, family = 0, reagent = true } })
    eq(full.general, 0, "a full backpack with an empty reagent bag has no free slots")
    eq(full.reagent, 8, "the reagent bag's room is counted on its own")
    eq(B.slotEntries(full, 0, 0, false)[2].text, "8 free", "the footer keeps the reagent bag apart")
    local mixed = B.freeCounts({ { free = 12, family = 0 }, { free = 4, family = 8 } })
    eq(mixed.general, 12, "a profession bag's room is not free space")
    eq(B.slotEntries(mixed, 0, 0, false)[2].key, "profession", "a profession bag shows apart")
    eq(#B.slotEntries(B.freeCounts({ { free = 5, family = 0 } }), 0, 0, false), 1, "plain bags alone are one count")
end
do
    local ev = B.historyEvents({
        me = "Me-PvP",
        sold = { { t = 100, itemID = 5, name = "Broken Fang", count = 5, total = 85, back = 130 } },
        posts = {
            {
                auctionId = 7,
                itemId = 9,
                itemName = "Copper Bar",
                quantity = 18,
                deposit = 60,
                postedAt = 200,
                character = "Me-PvP",
                outcome = "sold",
                endedAt = 300,
                soldQuantity = 6,
                amountReceived = 1824,
            },
        },
        purchases = {
            { purchaseId = 3, itemId = 11, itemName = "Silk Cloth", quantity = 10, totalPaid = 4900, purchasedAt = 50 },
        },
        sent = {
            {
                sendRunId = "r1",
                sentAt = 250,
                recipientName = "Crawlersmith",
                moneyCopper = 5000,
                attachments = { { itemId = 2589, quantity = 40 }, { itemId = 2592, quantity = 20 } },
            },
        },
        received = {
            {
                receivedMailId = 4,
                senderName = "Mira",
                moneyCopper = 100,
                moneyTakenAt = 260,
                attachments = { { itemId = 785, quantity = 2, takenAt = 261 }, { itemId = 786, quantity = 1 } },
            },
            { receivedMailId = 5, auction = { kind = "sold" }, moneyCopper = 1824, moneyTakenAt = 310 },
        },
    })
    local byType, ids = {}, {}
    for _, e in ipairs(ev) do
        byType[e.eventType] = (byType[e.eventType] or 0) + 1
        eq(ids[e.eventId], nil, "each eventId once: " .. e.eventId)
        ids[e.eventId] = true
    end
    eq(#ev, 10, "one event per item or amount of gold moved")
    eq(byType.mailSent, 3, "a mail with two items and gold is three events")
    eq(byType.vendorBoughtBack, 1, "a buyback is its own event")
    eq(byType.mailTaken, 2, "only what was taken counts, and auction mail is left to the sale")
    eq(ev[1].eventType .. ":" .. ev[1].money, "auctionSold:1824", "newest first, money coming in is positive")
    local posted
    for _, e in ipairs(ev) do
        if e.eventType == "auctionPosted" then
            posted = e
        end
    end
    eq(
        posted.money .. ":" .. posted.characterKey .. ":" .. posted.place,
        "-60:Me-PvP:auction",
        "a post costs its deposit"
    )
    local logRows = B.eventRows(ev, function()
        return "Thing", 1, 2
    end, "mail")
    eq(#logRows, 5, "a place's History shows only that place")
    eq(#B.eventRows(
        ev,
        function()
            return "Thing", 1, 2
        end,
        nil,
        "vendor",
        function(q, a, b)
            return (a .. " " .. b):lower():find(q, 1, true) ~= nil
        end
    ), 2, "searching a place's name narrows History to it")
    local gold
    for _, r in ipairs(logRows) do
        if r.name == "Gold" and r.gold == -5000 then
            gold = r
        end
    end
    eq(
        gold and gold.how .. ":" .. tostring(gold.count),
        "Mailed to Crawlersmith:nil",
        "gold alone is a line of its own"
    )
end
do
    local ev = B.historyEvents({
        me = "Me-PvP",
        received = {
            {
                receivedMailId = 8,
                auction = { kind = "won", invoice = { bidCopper = 700, otherPlayerName = "Tidepods" } },
                attachments = { { itemId = 9, quantity = 3, takenAt = 400 } },
            },
            { receivedMailId = 9, auction = { kind = "outbid" }, moneyCopper = 650, moneyTakenAt = 410 },
            {
                receivedMailId = 10,
                senderName = "Tidepods",
                codCopper = 10000,
                attachments = {
                    { itemId = 5, quantity = 1, takenAt = 430 },
                    { itemId = 5, quantity = 1, takenAt = 420 },
                },
            },
        },
    })
    local got = {}
    for _, e in ipairs(ev) do
        got[#got + 1] = e.eventType .. ":" .. e.money .. ":" .. e.observedAt
    end
    eq(
        table.concat(got, ","),
        "mailTaken:0:430,mailTaken:0:420,codPaid:-10000:420,auctionOutbid:650:410,auctionWon:-700:400",
        "a won auction pays its bid, an outbid refund comes back, and a COD is paid once, when its first item is taken"
    )
    local bought = B.historyEvents({
        me = "Me-PvP",
        bought = { { t = 500, itemID = 77, name = "Salt", count = 10, total = 100 } },
    })[1]
    eq(
        bought.eventType .. ":" .. bought.quantity .. ":" .. bought.money .. ":" .. bought.place,
        "vendorBought:10:-100:vendor",
        "a vendor purchase is an event, its cost going out"
    )
    local won = {
        receivedMailId = 11,
        auction = { kind = "won", invoice = { bidCopper = 900 } },
        attachments = { { itemId = 9, quantity = 1, takenAt = 600 } },
    }
    local bid = B.historyEvents({
        me = "Me-PvP",
        received = { won },
        bids = {
            {
                bidId = 3,
                itemId = 9,
                itemName = "Thing",
                quantity = 1,
                amount = 900,
                placedAt = 550,
                sellerName = "Tidepods",
                character = "Me-PvP",
            },
            { bidId = 4, itemId = 9, quantity = 1, amount = 1200, placedAt = 560 },
        },
    })
    got = {}
    for _, e in ipairs(bid) do
        got[#got + 1] = e.eventType .. ":" .. e.money .. ":" .. e.observedAt .. ":" .. e.eventId
    end
    eq(
        table.concat(got, ","),
        "auctionWon:0:600:receivedMail|11|1,bidPlaced:-1200:560:bid|4|1,bidPlaced:-900:550:bid|3|1",
        "a bid pays when placed, and the auction it wins pays nothing more"
    )
    eq(bid[1].price, 900, "the won auction still carries what was paid, to show it")
    eq(B.EVENT_HOW.bidPlaced, "Bid placed", "a bid reads Bid placed")
end
if fails == 0 then
    print("ok")
else
    print(fails .. " failures")
    os.exit(1)
end
