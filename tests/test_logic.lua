local ns = {}
assert(loadfile("Logic.lua"))("GoingForASong", ns)
local L = ns.Logic
local fails = 0
local function eq(a, b, msg)
    if a ~= b then fails = fails + 1; print("FAIL " .. msg .. ": got " .. tostring(a) .. " want " .. tostring(b)) end
end

local db = L.fillDefaults({})
local function item(over)
    local e = { itemID = 1, vendorUnit = 100, ahUnit = 100, count = 1, bound = false, inSet = false, quality = 1, boe = false }
    for k, v in pairs(over or {}) do e[k] = v end
    return e
end

local function rec(over, age) return L.recommend(item(over), db, age) end
-- cut: 100c AH after 5% is 95c, profit -5c, below 20% of 100c
eq(rec(), "vendor", "AH below vendor says vendor")
eq(rec({ ahUnit = 150 }), "auction", "good profit says auction")
eq(rec({ ahUnit = 126 }), "vendor", "just under percent limit says vendor")
eq(rec({ ahUnit = 127 }), "auction", "just over percent limit says auction")
eq(rec({ ahUnit = false }), "scan", "can be listed but no AH price says scan")
local noAH = item(); noAH.ahUnit = nil
eq(L.recommend(noAH, db), "scan", "nil AH price says scan")
eq(rec({ bound = true }), "", "soulbound has no recommendation")
eq(rec({ bound = true, ahUnit = nil }), "", "soulbound with no price has no recommendation")
eq(rec({ inSet = true }), "vendor", "gear set items still get a recommendation")
eq(rec({ boe = true, quality = 3 }), "vendor", "bind on equip rare still gets a recommendation")
eq(rec({ vendorUnit = 0, ahUnit = false }), "scan", "unsellable item with no AH price asks for a scan")
eq(rec({ vendorUnit = 0, ahUnit = 500 }), "auction", "unsellable item with an AH price is for auction")
eq(rec({}, 4 * 86400), "scan", "stale price says scan")
eq(rec({}, 2 * 86400), "vendor", "fresh price is fine")
db.opts.staleNum, db.opts.staleUnit = 30, "minutes"
eq(rec({}, 3600), "scan", "an hour is stale when the limit is minutes")
db.opts.staleNum, db.opts.staleUnit = 3, "days"
eq(rec({}, 2), "vendor", "fresh price ok")
db.opts.staleOn = false
eq(rec({}, 30 * 86400), "vendor", "stale check off")
db.opts.staleOn = true
db.opts.limitMode = "amount"; db.opts.limitCopper = 200
eq(rec({ vendorUnit = 100, ahUnit = 300, count = 20 }), "vendor", "amount per item: profit 185 under 200")
db.opts.basis = "stack"
eq(rec({ vendorUnit = 100, ahUnit = 300, count = 20 }), "auction", "amount per stack: profit 3700 over 200")
db.opts.basis = "item"; db.opts.limitMode = "percent"
db.opts.safety = true
eq(rec({ ahUnit = 150 }), "auction", "safety: 45 - 20 = 25 still over 20")
eq(rec({ ahUnit = 140 }), "vendor", "safety: 33 - 20 = 13 under 20")
db.opts.safety = false
db.opts.cutOn = false
eq(rec({ ahUnit = 119 }), "vendor", "no cut: profit 19 under 20")
eq(rec({ ahUnit = 121 }), "auction", "no cut: profit 21 over 20")
db.opts.cutOn = true

-- break-even chance: potion 11c vendor, 18c AH: profit 6.1, deposit 2.2 -> 26.5% rounds to 27
eq(L.needPct(item({ vendorUnit = 11, ahUnit = 18 }), db.opts), 27, "needPct potion")
eq(L.needPct(item({ vendorUnit = 5000, ahUnit = 5500 }), db.opts), 82, "needPct robe")
eq(L.needPct(item({ ahUnit = 90 }), db.opts), nil, "needPct nil when AH pays less")

-- warnings and per-item do not ask again
local e = item({ itemID = 7, inSet = true, setNames = "Feral", bound = true, quality = 3, vendorUnit = 100 })
local w = L.warnings(e, db)
eq(#w, 3, "set, bound, quality")
L.acknowledge(db, 7, w)
eq(#L.warnings(e, db), 0, "acknowledged warnings stay quiet")
e.setNames = "Balance"
eq(#L.warnings(e, db), 1, "different set asks again")
eq(#L.warnings(item({ itemID = 8 }), db), 0, "plain item no warnings")
eq(#L.warnings(item({ itemID = 9, bound = true, unusable = true, quality = 4 }), db), 0, "bound item the character cannot use is not risky")
db.opts.warnQualityOn = false
eq(#L.warnings(item({ itemID = 9, quality = 5 }), db), 0, "quality never")
db.opts.warnValueOn = true
eq(#L.warnings(item({ itemID = 10, vendorUnit = 30000, count = 2 }), db), 1, "big stack value")

-- auto-sell targets: gear set never, grays when enabled
local list = { item({ itemID = 20, quality = 0 }), item({ itemID = 21, quality = 1 }), item({ itemID = 22, quality = 0, inSet = true }) }
db.auto[21] = true
local t = L.autoTargets(list, db)
eq(#t, 2, "auto + gray, set excluded")
db.opts.grayOn = false
eq(#L.autoTargets(list, db), 1, "grays off")

-- ago and colors
eq(L.ago(30), "just now", "ago now")
eq(L.ago(8040), "2h 14m ago", "ago hours")
eq(L.ago(90061), "1d 1h ago", "ago days")

-- grouping
local es = { item({ category = "Armor", categoryOrder = 2 }), item({ category = "Consumables", categoryOrder = 3 }), item({ category = "Armor", categoryOrder = 2 }) }
local g = L.groupByCategory(es, { "Weapons", "Armor", "Consumables" }, true)
eq(#g, 2, "empty hidden"); eq(g[1].name, "Armor", "order"); eq(#g[1].items, 2, "items grouped")
eq(#L.groupByCategory(es, { "Weapons", "Armor", "Consumables" }, false), 3, "empty shown")

-- sold history grouping and pruning
local sdb = L.fillDefaults({})
local day = function(t) return os.date("%Y-%m-%d", t) end
local now = os.time()
L.addSold(sdb, { t = now - 100, session = "A", total = 10, name = "x" })
L.addSold(sdb, { t = now - 200, session = "B", total = 20, name = "y" })
L.addSold(sdb, { t = now - 86400 - 500, session = "B", total = 5, name = "z" })
L.addSold(sdb, { t = now - 5 * 86400, session = "B", total = 7, name = "w" })
local sg = L.soldGroups(sdb, "A", now, day, function(k) return k end)
eq(sg[1].title, "This session", "first group")
eq(sg[1].total, 10, "session total")
sdb.opts.keepForever = false; sdb.opts.keepNum = 2; sdb.opts.keepUnit = "days"
eq(L.pruneSold(sdb, now), 1, "prune old")

-- buyback marks the newest matching sale and drops it from the totals
local bdb = L.fillDefaults({})
L.addSold(bdb, { t = now - 50, session = "A", itemID = 9, count = 5, total = 15, name = "p" })
L.addSold(bdb, { t = now - 40, session = "A", itemID = 9, count = 5, total = 15, name = "p" })
local marked = L.markBuyback(bdb, 9, 5, now)
eq(marked == bdb.sold[2], true, "newest sale marked")
eq(bdb.sold[1].back, nil, "older sale untouched")
eq(L.markBuyback(bdb, 9, 7, now), nil, "wrong quantity not marked")
local bg = L.soldGroups(bdb, "A", now, day, function(k) return k end)
eq(bg[1].count, 1, "bought back item not counted"); eq(bg[1].total, 15, "bought back total removed")

-- auction mail subjects
do
    local k, n, c = L.parseAuctionMail("Auction successful: Linen Cloth (5)")
    eq(k .. n .. c, "soldLinen Cloth5", "sold mail parsed")
    k, n, c = L.parseAuctionMail("Auction expired: Medium Armor Kit")
    eq(k .. n .. c, "expiredMedium Armor Kit1", "expired mail without a count")
    eq(L.parseAuctionMail("Auction won: Linen Cloth"), nil, "won mail is not ours")
    eq(L.parseAuctionMail("Hello"), nil, "other mail ignored")
    local seen = { [L.mailKey("s", 100, 29.5, 1000)] = true }
    eq(L.seenMail(seen, L.mailKey("s", 100, 29.5, 1000)), true, "same mail seen")
    eq(L.seenMail(seen, L.mailKey("s", 100, 29.5 - 1 / 1440, 1000)), true, "one minute apart is the same mail")
    eq(L.seenMail(seen, L.mailKey("s", 101, 29.5, 1000)), false, "other money is another mail")
    eq(L.seenMail(seen, L.mailKey("s", 100, 28, 1000)), false, "other expiry is another mail")
end

-- auction stats
do
    local log = {
        { kind = "posted", name = "Kit" }, { kind = "posted", name = "Kit" }, { kind = "posted", name = "Kit" },
        { kind = "sold", name = "Kit", count = 2, received = 200 },
        { kind = "sold", name = "Kit", count = 1, received = 50 },
        { kind = "expired", name = "Kit", count = 1 },
        { kind = "sold", name = "Fish", count = 4, received = 20, itemID = 7 },
    }
    local list, by = L.auctionStats(log, nil, "received")
    eq(by.Kit.posted, 3, "posted"); eq(by.Kit.sold, 2, "sold"); eq(by.Kit.expired, 1, "expired")
    eq(by.Kit.low, 50, "low per item"); eq(by.Kit.high, 100, "high per item"); eq(by.Kit.median, 75, "median per item")
    eq(list[1].name, "Kit", "busiest item first")
    local _, g = L.auctionStats(log, function(name) return name == "Fish" and 2 or nil end, "gain")
    eq(g.Fish.median, 3, "gain is received minus vendor price"); eq(g.Kit.median, nil, "no vendor price, no gain")
end

-- a sale never moves the rows below it
do
    local a = { bag = 0, slot = 1, itemID = 9, count = 5 }
    local b = { bag = 0, slot = 2, itemID = 9, count = 4 }
    local c = { bag = 0, slot = 3, itemID = 9, count = 3 }
    local first = L.keepLayout(nil, { a, b, c })
    local after = L.keepLayout(first, { { bag = 0, slot = 3, itemID = 9, count = 3 }, { bag = 0, slot = 1, itemID = 9, count = 5 }, { bag = 0, slot = 4, itemID = 8, count = 1 } })
    eq(#after, 4, "sold row stays, new row added")
    eq(after[1].slot, 1, "first stays first"); eq(after[2].gone, true, "sold stack stays as a gone row"); eq(after[3].slot, 3, "third stays third"); eq(after[4].slot, 4, "new stack last")
    eq(#L.sellList(after, { ignore = {} }), 3, "gone rows are not counted")
end

do
    local first = L.keepLayout(nil, { { bag = 0, slot = 1, itemID = 9, count = 5 }, { bag = 0, slot = 2, itemID = 8, count = 1 } })
    local moved = L.keepLayout(first, { { bag = 0, slot = 7, itemID = 9, count = 5 }, { bag = 0, slot = 2, itemID = 8, count = 1 } })
    eq(#moved, 2, "a moved stack does not duplicate"); eq(moved[1].slot, 7, "moved stack keeps its row"); eq(moved[1].gone, nil, "moved stack is not gone")
end

do
    local d = L.fillDefaults({})
    L.setIgnored(d, 1, true); L.setIgnored(d, 2, true, { days = 3 }, 1000); L.setIgnored(d, 3, true, { levels = 5 }, 1000, 20)
    L.expireIgnores(d, 1000 + 2 * 86400, 24)
    eq(d.ignore[1] and d.ignore[2] and d.ignore[3] and true, true, "nothing expired yet")
    L.expireIgnores(d, 1000 + 3 * 86400, 24)
    eq(d.ignore[2], nil, "day rule expired"); eq(d.ignore[3] ~= nil, true, "level rule not yet")
    L.expireIgnores(d, 1000 + 3 * 86400, 25)
    eq(d.ignore[3], nil, "level rule expired"); eq(d.ignore[1], true, "always stays")
    eq(L.ignoreLeft({ untilT = 1000 + 3 * 86400 }, 1000), "3 days", "days left")
    eq(L.ignoreLeft({ untilT = 1000 + 3600 }, 1000), "1 hour", "hours left")
    eq(L.ignoreLeft({ untilLevel = 25 }, 1000), "until level 25", "level target")
    eq(L.ignoreLeft(true, 1000), nil, "always shows nothing")
end

do
    local list = L.perItem({ { itemID = 1, name = "Pants", t = 30, total = 10, count = 1 }, { itemID = 1, name = "Pants", t = 20, total = 10, count = 1 },
        { itemID = 1, name = "Pants", t = 10, total = 10, count = 1, back = 5 }, { itemID = 2, name = "Axe", t = 5, total = 7, count = 2 } })
    eq(#list, 2, "one row per item"); eq(list[1].sales, 2, "sales counted"); eq(list[1].total, 20, "money added")
    eq(list[1].back, 1, "bought back tallied apart"); eq(list[2].count, 2, "items counted"); eq(list[1].last, 30, "latest time")
end

do
    local d = L.fillAccount(L.fillProfile({}))
    d.profiles = { Me = L.fillProfile({}), Alt = L.fillProfile({}) }
    d.ignoreOwn = d.profiles.Me.ignore
    d.ignore = setmetatable({}, { __index = function(_, id) return d.ignoreOwn[id] or d.ignoreAll[id] end })
    L.setIgnored(d, 5, true)
    eq(L.ignoreScope(d, 5, 'Me'), 'This character', 'ignored here only')
    L.setIgnoreScope(d, 5, 'all', 'Me')
    eq(L.ignoreScope(d, 5, 'Me'), 'All characters', 'ignored everywhere')
    eq(#L.ignoreList(d), 1, 'listed once')
    L.setIgnoreScope(d, 5, { Alt = true }, 'Me')
    eq(L.ignoreScope(d, 5, 'Me'), 'Alt', 'ignored on Alt only')
    eq(#L.ignoreList(d), 0, 'not on this character list')
end

do
    eq(L.matches("", "x"), true, "empty search matches")
    eq(L.matches("kyun kit", "Medium Armor Kit", "Tester", "Kyun"), true, "every word found in some field")
    eq(L.matches("kyun axe", "Medium Armor Kit", "Tester", "Kyun"), false, "a missing word fails")
    eq(L.matches("ARMOR", "Medium Armor Kit"), true, "case does not matter")
end

-- what the Advisor offers to mail or post
do
    local d = L.fillDefaults({})
    local auction = item({ itemID = 1, vendorUnit = 100, ahUnit = 400 })
    local vendor = item({ itemID = 2, vendorUnit = 100, ahUnit = 100 })
    local set = item({ itemID = 3, vendorUnit = 100, ahUnit = 400, inSet = true })
    local ign = item({ itemID = 4, vendorUnit = 100, ahUnit = 400 })
    d.ignore[4] = true
    d.queue[1] = "once"; d.queue[3] = "always"
    local bound = item({ itemID = 5, vendorUnit = 100, ahUnit = 400, bound = true })
    d.queue[5] = "once"
    local out = L.auctionItems({ auction, vendor, set, ign, bound }, d)
    eq(#out, 2, "only queued items that can be auctioned"); eq(out[1].itemID, 1, "right item"); eq(out[2].itemID, 3, "queued set item too")
    eq(#L.batches({ 1, 2, 3, 4, 5 }, 2), 3, "five items in mails of two"); eq(#L.batches({ 1, 2, 3 }, 12)[1], 3, "one mail")
    eq(L.listingPrice(400, { postRule = "undercut", postUndercutNum = 1, postUndercutUnit = "copper" }), 399, "minus a copper")
    eq(L.listingPrice(100000, { postRule = "undercut", postUndercutNum = 2, postUndercutUnit = "silver" }), 99800, "minus two silver")
    eq(L.listingPrice(400, { postRule = "undercut", postUndercutNum = 5, postUndercutUnit = "percent" }), 380, "minus five percent")
    eq(L.fillProfile({ opts = { postRule = "percent", postPercent = 7 } }).opts.postUndercutUnit, "percent", "old percent rule carried over")
    eq(L.listingPrice(400, { postRule = "lowest" }), 400, "lowest found")
    eq(L.listingPrice(1, { postRule = "undercut", postUndercutNum = 1, postUndercutUnit = "copper" }), 1, "never below one copper")
    eq(L.listingPrice(nil, { postRule = "lowest" }), nil, "no price, no listing")
end

do
    local old = { { itemID = 1, qty = 1 } }
    local new = { { itemID = 1, qty = 1 }, { itemID = 2, qty = 5 }, { itemID = 2, qty = 5 } }
    eq(#L.newBuybacks(old, new), 2, "two new buyback entries")
    eq(#L.newBuybacks(new, new), 0, "no new entries when unchanged")
    local d = { sold = { { t = 100, itemID = 2, count = 5 } } }
    eq(L.findOwnSale(d, 2, 5, 103) ~= nil, true, "own recent sale found")
    eq(L.findOwnSale(d, 2, 5, 200), nil, "old sale not matched")
end
print(fails == 0 and "ok" or (fails .. " failures"))

do
    local l = {
        item({ itemID = 1, name = "Catfish", count = 8, vendorUnit = 10 }),
        item({ itemID = 2, name = "Wand", count = 1, vendorUnit = 70 }),
        item({ itemID = 1, name = "Catfish", count = 3, vendorUnit = 10 }),
        item({ itemID = 3, name = "Thread", count = 4, vendorUnit = 18 }),
    }
    L.sortByValue(l)
    eq(l[1].itemID .. l[2].itemID .. l[3].itemID .. l[4].itemID, "1132", "stacks of one item sit together")
    eq(l[1].count, 8, "biggest stack first")
end
os.exit(fails == 0 and 0 or 1)
do
    local list = { { itemID = 1, name = "A", vendorUnit = 0, count = 1, bag = 0, slot = 1 }, { itemID = 2, name = "B", vendorUnit = 5, count = 1, bag = 0, slot = 2 } }
    L.sortByValue(list)
    eq(list[1].itemID, 2, "items with no vendor price sort last without error")
end

do
    local function e(id, bag, slot, count) return { itemID = id, bag = bag, slot = slot, count = count, vendorUnit = 1 } end
    local old = { e(1, 0, 1, 5), e(2, 0, 2, 5), e(3, 0, 3, 5) }
    local fresh = { e(1, 0, 1, 5), e(2, 0, 2, 5), e(3, 0, 3, 5), e(1, 0, 9, 5) }
    local merged = L.keepLayout(old, fresh)
    eq(merged[2].itemID, 1, "a new stack joins the other stacks of its item")
    eq(merged[4].itemID, 3, "the rows after it keep their order")
end
do
    local d = L.fillDefaults({})
    d.queue[1] = "vendor"; d.queue[2] = "once"
    local entries = { { itemID = 1, vendorUnit = 5, count = 1 }, { itemID = 2, vendorUnit = 5, count = 1 } }
    local t = L.autoTargets(entries, d)
    eq(#t, 1, "an item the gamer queued for the vendor is sold at the next vendor")
    eq(t[1].how, "Queue", "vendor queue target is labelled Queue")
    local a = L.auctionItems(entries, d)
    eq(#a, 1, "vendor-queued items stay out of the Auction queue")
    eq(a[1].itemID, 2, "the Auction queue holds the auction item")
end

do
    local opts = { keys = { ignore = "BUTTON3", sellalways = "SHIFT-A" } }
    eq(L.clickAction(opts, "LeftButton"), "main", "left-click acts")
    eq(L.clickAction(opts, "RightButton"), "menu", "right-click opens the menu")
    eq(L.clickAction(opts, "MiddleButton"), "ignore", "middle mouse ignores by default")
    local action, rule = L.keyAction(opts, "SHIFT-A")
    eq(action .. rule, "sellalways", "a key gives its action and rule")
    eq(L.keyAction(opts, "CTRL-B"), nil, "an unbound key gives nothing")
    eq(L.keyName("SHIFT-A"), "Shift-A", "keys read plainly")
    eq(L.keyName("BUTTON3"), "Middle Mouse", "the middle button reads plainly")
    eq(L.keyName(nil), "Not bound", "no key reads as not bound")
    eq(L.fillProfile({}).opts.keys.ignore, "BUTTON3", "middle mouse ignores out of the box")
end
