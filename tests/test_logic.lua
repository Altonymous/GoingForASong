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

-- categories
local cats = { { key = "weapons", name = "Weapons" }, { key = "armor", name = "Armor" }, { key = "supplies", name = "Supplies" },
    { key = "miscellaneous", name = "Miscellaneous" } }
local leaves = L.leafCategories({ { key = "field_kit", name = "Field Kit" }, { key = "camp", name = "Camp", parent = "field_kit" }, { key = "junk", name = "Junk" } })
eq(#leaves, 2, "a parent gets no header"); eq(leaves[1].key, "camp", "its children do")

-- history keeps Songbook keys
local recs = { { category = "Armor", categoryOrder = 2 }, { category = "armor" }, { category = "Camp Items" }, {} }
L.convertCategoryKeys(recs, cats)
eq(recs[1].category, "armor", "a name becomes its key"); eq(recs[1].categoryOrder, nil, "the old order goes")
eq(recs[2].category, "armor", "a key stays"); eq(recs[3].category, nil, "an unknown name is cleared"); eq(recs[4].category, nil, "none stays none")

-- EllesmereUI rule sets as one Songbook rule
local r, whole = L.ellesmereRule({ all = { classID = 4, subClassID = 2, quality = { [2] = true, [3] = true }, bind = "boe", ilvlMin = 20 } })
eq(whole, true, "plain rule comes whole"); eq(r.classID, 4, "class"); eq(r.subClassID, 2, "subclass")
eq(r.qualityMin, 2, "quality low"); eq(r.qualityMax, 3, "quality high"); eq(r.bind, "boe", "bind"); eq(r.ilvlMin, 20, "ilvl")
r, whole = L.ellesmereRule({ all = { names = { { text = "Potion" }, { text = "Elixir" } } } })
eq(whole, true, "any of several names"); eq(type(r.name), "table", "names become a list"); eq(r.name[2], "Elixir", "second name")
r, whole = L.ellesmereRule({ all = { quality = { [0] = true, [3] = true } } })
eq(r, nil, "a gap in qualities cannot be one range"); eq(whole, false, "and is reported")
r, whole = L.ellesmereRule({ all = { classID = 2 }, any = { { quality = { [1] = true } } } })
eq(whole, false, "Match Any Of cannot come")
r, whole = L.ellesmereRule({ all = { inSet = true } })
eq(whole, false, "an equipment set condition cannot come")
r, whole = L.ellesmereRule({ all = { inSet = false, slots = {} } })
eq(r, nil, "off conditions are no rule"); eq(whole, true, "and nothing is lost")
eq(select(2, L.ellesmereRule(nil)), true, "no rule set is fine")
local ccats = { { key = "junk", name = "Junk" }, { key = "camp", name = "Camp", parent = "field_kit" },
    { key = "tools", name = "Tools" }, { key = "materials", name = "Materials" }, { key = "quests", name = "Quests" }, { key = "fishing", name = "Fishing" }, { key = "tackle", name = "Tackle", parent = "fishing" },
    { key = "miscellaneous", name = "Miscellaneous" } }
local now = { [6948] = "miscellaneous", [211527] = "miscellaneous", [7005] = "tools", [6256] = "tackle", [216483] = "miscellaneous" }
local list, lost, left = L.ellesmereImport({
    { key = "Junk", name = "Junk", items = { 3448, 7074 } },
    { key = "Camp Items", name = "Camp Items", items = { 6948, 211527, 279950 } },
    { key = "Trade Goods", name = "Trade Goods", items = { 7005 } },
    { key = "Quest Items", name = "Quest Items", items = { 216483 } },
    { key = "Custom_1", name = "Fishing", icon = 136245, user = true, items = { 6256 } },
    { key = "Custom_2", name = " Herbs ", icon = 136065, user = true, set = { all = { classID = 7, subClassID = 9 } }, items = { 765 } },
    { key = "Custom_3", name = "Odd", icon = "atlas-name", user = true, set = { all = { tracks = { hero = true } } } },
    { key = "Custom_4", name = string.rep("x", 41), user = true },
    { key = "Housing", name = "Housing", items = { 1 } },
}, ccats, function(id) return now[id] end)
local byName = {}
for _, e in ipairs(list) do byName[e.name] = e end
eq(byName.Junk, nil, "items marked junk go back to the defaults")
eq(#byName.Camp.items, 2, "camp items the defaults leave in Miscellaneous come over, under the default's name")
eq(byName.Camp.items[2], 211527, "the sleeping bag among them")
eq(byName["Trade Goods"], nil, "an item the defaults already file elsewhere is left to them")
eq(byName.Fishing, nil, "a player category named like a default merges into it, and its pole is already Tackle")
eq(byName.Herbs and byName.Herbs.rule.subClassID, 9, "a new player category comes over with its rule")
eq(byName.Herbs.items[1], 765, "and its items")
eq(byName.Odd.icon, nil, "an atlas icon is left out"); eq(byName.Odd.rule, nil, "an unsupported rule is left out")
eq(lost[1], "Odd", "and named"); eq(byName.Housing, nil, "a built-in with no Songbook match is skipped")
eq(byName["Quest Items"], nil, "quest items are never moved, even from Miscellaneous")
eq(#list, 3, "Camp, Herbs, Odd"); eq(#left, 5, "five left to the defaults (279950 is still loading)")

local pf = L.fillProfile({ lastTab = "sell", collapsed = {}, opts = { groupBy = "category", keys = {}, colRec = true, grayOn = false } })
eq(pf.opts.groupBy, nil, "Advisor settings are dropped"); eq(pf.opts.keys, nil, "its keys too"); eq(pf.lastTab, nil, "and its tab")
eq(pf.opts.grayOn, false, "other settings stay")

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

-- what is ready to mail or post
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

do
    local function logOf(...) return { ... } end
    local sold = function() return { kind = "sold", name = "Widget", count = 1, received = 140 } end
    local expired = function() return { kind = "expired", name = "Widget", count = 1 } end
    local function dbWith(log)
        local d = L.fillDefaults({})
        d.auctionLog = log
        return d
    end
    local function recWith(log, over) return L.recommend(item(over or { name = "Widget", ahUnit = 150 }), dbWith(log)) end
    -- ahUnit 150: 142.5 after the cut, profit 42.5c against a 20c deposit, so it must sell 32% of the time
    eq(recWith({}), "auction", "no history leaves a good item on auction")
    eq(recWith(logOf(sold(), sold())), "auction", "sales alone never block auction")
    eq(recWith(logOf(expired())), "auction", "one failure alone does not block a profitable item")
    eq(recWith(logOf(expired(), expired(), expired(), expired())), "vendor", "a record far under the break-even rate says vendor")
    eq(recWith(logOf(sold(), expired(), expired())), "auction", "a record just above break-even stays on auction")
    eq(recWith(logOf(expired(), expired(), expired(), expired()), { name = "Other", ahUnit = 150 }), "auction", "other items are not affected")
    eq(recWith(logOf(expired(), expired(), expired(), expired()), { name = "Widget", ahUnit = 5000 }), "auction", "a huge profit outweighs failures")
    eq(L.recommend(item({ name = "Widget", ahUnit = 150 }), { opts = L.fillDefaults({}).opts }), "auction", "no log is fine")

    local e = item({ name = "Widget", ahUnit = 150 })
    eq(L.failLines(e, dbWith(logOf(sold()))), nil, "no failures, no tooltip lines")
    local lines = L.failLines(e, dbWith(logOf(sold(), expired(), expired(), expired(), expired())))
    eq(lines[1], "Auction record: sold 1, failed 4.", "record line")
    eq(lines[2], "At this price it has to sell 32% of the time to beat the vendor, and it has sold 20%.", "reason line")
    eq(#L.failLines(e, dbWith(logOf(sold(), sold(), expired()))), 1, "no reason line while it still pays")
    eq(L.losesOnAuction(item({ name = "Widget", vendorUnit = 0 }), dbWith(logOf(expired()))), false, "unsellable to the vendor is never flagged")

    local text = table.concat(L.explain(item({ name = "Widget", ahUnit = 150 }), dbWith(logOf(expired(), expired(), expired(), expired()))), " ")
    eq(text:find("safer choice", 1, true) ~= nil, true, "explain says why vendor won")
end


-- one queue entry per item, per action, once or every visit
do
    local d = L.fillDefaults({})
    local function st(id) local a, al = L.queueOf(d, id) return tostring(a) .. (al and "+" or "") end
    L.cycleQueue(d, 7, "mail", "LeftButton"); eq(st(7), "mail", "left-click queues once")
    L.cycleQueue(d, 7, "mail", "LeftButton"); eq(st(7), "nil", "left-click again: off")
    L.cycleQueue(d, 7, "mail", "LeftButton"); L.cycleQueue(d, 7, "mail", "RightButton"); eq(st(7), "mail+", "right-click turns once into every visit")
    L.cycleQueue(d, 7, "mail", "LeftButton"); eq(st(7), "mail", "left-click turns every visit into once")
    L.setQueue(d, 7, nil)
    L.cycleQueue(d, 7, "bank", "RightButton"); eq(st(7), "bank+", "right-click: every visit at once")
    L.cycleQueue(d, 7, "bank", "RightButton"); eq(st(7), "nil", "right-click again: off")
    L.cycleQueue(d, 7, "vendor", "LeftButton"); L.cycleQueue(d, 7, "auction", "LeftButton")
    eq(st(7), "auction", "another action replaces the queued one")
    L.cycleQueue(d, 7, "vendor", "RightButton"); eq(d.auto[7], true, "vendor every visit is the Auto-Sell List"); eq(d.queue[7], nil, "and nothing else")
    L.setQueue(d, 8, "auction", true); eq(d.queue[8], "always", "auction keeps its saved values")
    d.queue[9] = true; eq(st(9), "auction", "an old true means auction once")
    L.setQueue(d, 10, "mail", false); L.doneOnce(d, 10, "mail"); eq(st(10), "nil", "a once entry leaves when done")
    L.setQueue(d, 11, "bank", true); L.doneOnce(d, 11, "bank"); eq(st(11), "bank+", "an every-visit entry stays")
    local es = { { itemID = 11, count = 1 }, { itemID = 8, count = 1 } }
    eq(#L.queuedFor(es, d, "bank"), 1, "queued for the bank"); eq(#L.auctionItems(es, d), 1, "bank items stay out of the auction queue")
end

-- lines with no character are dropped once
do
    local r = { mailLog = { { t = 1 }, { t = 2, from = "Me" } }, auctionLog = { { t = 3, kind = "posted" } } }
    L.ownLogs(r)
    eq(#r.mailLog, 1, "mail with no sender goes"); eq(#r.auctionLog, 0, "auctions with no character go")
    r.auctionLog[1] = { t = 4 }
    L.ownLogs(r)
    eq(#r.auctionLog, 1, "only once")
end

-- grays sell every visit on their own, and show it
do
    local d = L.fillDefaults({})
    local gray = { itemID = 20, quality = 0, vendorUnit = 5, count = 1 }
    local function st() local a, al = L.queueOf(d, 20, gray) return tostring(a) .. (al and "+" or "") end
    eq(st(), "vendor+", "a gray reads as vendor every visit")
    eq((L.queueOf(d, 20)), nil, "but only when the entry is passed")
    L.cycleQueue(d, 20, "vendor", "RightButton", gray)
    eq(st(), "nil", "right-click takes it off"); eq(d.noGray[20], true, "and remembers that")
    eq(#L.autoTargets({ gray }, d), 0, "so it no longer sells")
    L.cycleQueue(d, 20, "vendor", "RightButton", gray)
    eq(st(), "vendor+", "right-click puts it back"); eq(d.auto[20], nil, "without the Auto-Sell List")
    L.cycleQueue(d, 20, "mail", "LeftButton", gray)
    eq(st(), "mail", "queued for mail instead")
    eq(#L.autoTargets({ gray }, d), 0, "and the vendor leaves it alone")
end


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

do
    local d = L.fillDefaults({})
    d.auto[7] = true
    local stacks = { { itemID = 7, vendorUnit = 5, count = 20 }, { itemID = 7, vendorUnit = 5, count = 5 } }
    d.keep[7] = 10
    local t = L.autoTargets(stacks, d)
    eq(#t, 1, "keep 10 of 25 sells one part-stack")
    eq(t[1].take, 15, "the excess above the keep amount is sold")
    eq(t[1].e.count, 20, "the biggest stack is used first")
    d.keep[7] = 25
    eq(#L.autoTargets(stacks, d), 0, "nothing is sold when the stock equals the keep amount")
    d.keep[7] = 5
    local whole = L.autoTargets(stacks, d)
    eq(#whole, 1, "an excess equal to one stack sells that stack")
    eq(whole[1].take, nil, "a whole stack carries no take")
    d.keep[7] = 0
    eq(#L.autoTargets(stacks, d), 2, "keep 0 sells everything")

    d.auto[7] = nil
    d.queue[7] = "always"
    d.keep[7] = 25
    eq(#L.auctionItems(stacks, d), 0, "an Always item at its keep amount is not queued")
    d.keep[7] = 24
    eq(#L.auctionItems(stacks, d), 2, "an Always item above its keep amount is queued")
    d.queue[7] = "once"
    d.keep[7] = 25
    eq(#L.auctionItems(stacks, d), 2, "a once item ignores the keep amount")
end
do
    local hist = {}
    L.recordPrice(hist, 5, 100, 1000)
    L.recordPrice(hist, 5, 90, 1000 + 3600)
    eq(#hist[5], 1, "two checks within six hours are one record")
    eq(hist[5][1].p, 90, "the newer check replaces the older")
    L.recordPrice(hist, 5, 120, 1000 + 7 * 3600)
    eq(#hist[5], 2, "a check six hours later is a new record")
    for i = 1, 30 do L.recordPrice(hist, 5, 100 + i, 100000 + i * 7 * 3600) end
    eq(#hist[5], L.HIST_KEEP, "history is capped")
    eq(L.typicalPrice({ { p = 100 } }, nil), nil, "one price is not a usual price")
    eq(L.typicalPrice({ { p = 100 }, { p = 200 } }, { 300 }), 200, "median of own and Auctionator prices")
    eq(L.historyPrice(500, { { p = 400 } }), 500, "the last scan comes first")
    eq(L.historyPrice(nil, { { p = 300 }, { p = 400 } }), 400, "the last price seen is the fallback")
    eq(L.historyPrice(nil, nil), nil, "no history gives no price")
end
do
    local list = { { itemID = 1, name = "A", vendorUnit = 0, count = 1, bag = 0, slot = 1 }, { itemID = 2, name = "B", vendorUnit = 5, count = 1, bag = 0, slot = 2 } }
    L.sortByValue(list)
    eq(list[1].itemID, 2, "items with no vendor price sort last without error")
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


-- part of an item queued by amount: each stack row queues its own count
do
    local d = L.fillProfile({})
    local function stacks() return { { itemID = 5, count = 20, bag = 0, slot = 1, vendorUnit = 1 },
        { itemID = 5, count = 20, bag = 0, slot = 2, vendorUnit = 1 }, { itemID = 5, count = 2, bag = 0, slot = 3, vendorUnit = 1 } } end
    local s = stacks()
    L.toggleStack(d, 5, s, 2, "bank")
    local acts = L.stackActs(d, 5, s)
    eq(tostring(acts[1].act) .. tostring(acts[2].act), "nilbank", "the clicked stack goes to the bank, the rest stays")
    eq(d.queueAmt[5].bank.n, 20, "the queue holds its amount")
    L.setQueue(d, 5, "auction")
    acts = L.stackActs(d, 5, s)
    eq(acts[1].act .. acts[2].act .. acts[3].act, "auctionbankauction", "the item's queue takes the rest")
    L.toggleStack(d, 5, s, 3, "auction")
    acts = L.stackActs(d, 5, s)
    eq(tostring(acts[3].act), "nil", "a stack taken off the item's queue is held back")
    eq(#L.queuedFor(s, d, "bank"), 1, "only the bank stack goes in at the bank")
    eq(#L.auctionItems(s, d), 1, "and only the rest goes to auction")
    local moved = stacks()
    moved[1].slot, moved[2].slot = 2, 1
    acts = L.stackActs(d, 5, moved)
    eq(acts[1].act, "bank", "after a sort the marked slot keeps its share")
    L.doneOnce(d, 5, "bank")
    eq(d.queueAmt[5].bank, nil, "done at the bank, its amount leaves")
    L.toggleStack(d, 5, s, 3, "auction")
    L.setQueue(d, 5, nil)
    L.toggleStack(d, 5, s, 1, "vendor")
    local t = L.autoTargets(s, d)
    eq(#t == 1 and t[1].e.slot, 1, "at a vendor only the queued stack sells")
    L.spendAmt(d, s[1], "vendor")
    eq(d.queueAmt[5], nil, "and its amount leaves once sold")
end

do
    local function tiers(list)
        local out = {}
        for _, t in ipairs(list) do out[#out + 1] = { price = t[1], qty = t[2], mine = t[3] } end
        return out
    end
    local function struck(ts)
        local out = {}
        for i, t in ipairs(ts) do if t.bait then out[#out + 1] = i end end
        return table.concat(out, ",")
    end
    local updog = tiers({ { 84, 33 }, { 140, 13 }, { 141, 13 }, { 218, 16 }, { 227, 11 }, { 268, 13 }, { 356, 7 }, { 416, 6 }, { 566, 6 }, { 610, 3 }, { 778, 5 } })
    eq(struck(L.markBait(updog)), "1", "a cheap listing well under the next is bait")
    local cluster = tiers({ { 84, 33 }, { 87, 21 }, { 94, 19 }, { 140, 13 }, { 141, 13 }, { 218, 16 }, { 227, 11 }, { 268, 13 }, { 416, 12 }, { 566, 6 }, { 610, 3 }, { 778, 5 }, { 880, 5 }, { 972, 4 }, { 1033, 3 }, { 1296, 3 }, { 1742, 2 }, { 1794, 2 } })
    eq(struck(L.markBait(cluster)), "1,2,3", "bait close together is struck below its jump")
    eq(struck(L.markBait(tiers({ { 25, 28 }, { 31, 23 }, { 54, 15 }, { 94, 9 }, { 133, 3 }, { 144, 10 }, { 153, 13 }, { 333, 3 }, { 380, 5 }, { 699, 1 }, { 825, 1 }, { 1250, 2 }, { 741200, 1 } }))), "1,2", "a manual's cheap pair is bait")
    eq(struck(L.markBait(tiers({ { 822, 4 }, { 965, 474 }, { 970, 1 }, { 971, 1 }, { 1200, 36 }, { 1261, 53 }, { 4900, 157 }, { 500000, 5 } }))), "1", "a handful under a wall needs only a small jump")
    local potion = tiers({ { 35, 134 }, { 36, 45 }, { 37, 28 }, { 38, 33 }, { 39, 17 }, { 40, 147 }, { 45, 8 }, { 50, 116 }, { 57, 7 }, { 58, 22 }, { 59, 81 }, { 60, 4 }, { 65, 179 }, { 69, 3 }, { 75, 68 }, { 77, 65 }, { 82, 6 }, { 83, 76 } })
    eq(struck(L.markBait(potion)), "", "hundreds under a modest step are the market")
    local crate = tiers({ { 3498, 10 }, { 3499, 7 }, { 3500, 18 }, { 3600, 3 }, { 3699, 25 }, { 3700, 2 }, { 3900, 3 }, { 3905, 2 }, { 3908, 2 }, { 3999, 1 }, { 4000, 43 }, { 4100, 20 }, { 4567, 1 }, { 4568, 2 }, { 4569, 3 }, { 4969, 3 }, { 4970, 4 }, { 4999, 1 } })
    eq(struck(L.markBait(crate)), "", "small steady steps are the market")
    eq(struck(L.markBait(tiers({ { 822, 4 }, { 965, 474 }, { 1000000, 5000 } }))), "1", "a huge pile at an absurd price is left out")
    eq(struck(L.markBait(tiers({ { 822, 4 }, { 965, 300 }, { 1200, 50 }, { 500000, 400 } }))), "1", "however many there are")
    eq(struck(L.markBait(tiers({ { 50, 1, true }, { 60, 1 }, { 100, 20 } }))), "2", "your own listing is never bait and is passed over")
    eq(struck(L.markBait(tiers({ { 84, 33 }, { 140, 13 }, { 141, 100 } }), { baitJump = 50 })), "", "the jump is the player's setting")
end

do
    local o = L.fillDefaults({}).opts
    local e = { ahUnit = 1000, vendorUnit = 500, count = 1 }
    local before = L.profitEa(e, o)
    e.repair = 200
    eq(before - L.profitEa(e, o), 200, "a repair comes off the auction profit")
end
do
    local d = L.fillDefaults({})
    local o = d.opts
    local sword = { itemID = 7, name = "Sword", ahUnit = 1950, vendorUnit = 1916, count = 1, repair = 90 }
    local hat = { itemID = 8, name = "Hat", ahUnit = 5000, vendorUnit = 1557, count = 1, repair = 99 }
    L.setQueue(d, 7, "auction")
    L.setQueue(d, 8, "auction", true)
    local out = L.dropLosers(d, { sword, hat }, o)
    eq(#out == 1 and out[1], "Sword", "an item that now loses at auction leaves the queue")
    eq(L.queueOf(d, 7), nil, "and is not queued for anything")
    eq(L.queueOf(d, 8), "auction", "a winner stays queued")
end

do
    local d = L.fillDefaults({})
    local o = d.opts
    local sword = { itemID = 7, name = "Sword", ahUnit = 1950, vendorUnit = 1916, count = 1, repair = 90, damaged = true }
    local bow = { itemID = 8, name = "Bow", ahUnit = 3100, vendorUnit = 2426, count = 1, repair = 105, damaged = true }
    local hat = { itemID = 9, name = "Hat", ahUnit = 5000, vendorUnit = 1557, count = 1, repair = 99, damaged = true }
    local whole = { itemID = 10, name = "Mace", ahUnit = 5000, vendorUnit = 1557, count = 1 }
    for id = 7, 10 do if id ~= 9 then L.setQueue(d, id, "auction") end end
    local fresh = L.toRepair({ sword, bow, hat, whole }, d, o, function() return 60 end)
    eq(#fresh == 1 and fresh[1].name, "Bow", "only queued, damaged gear that still profits after repair is offered")
    local now, stale = L.toRepair({ bow }, d, o, function() return 16 * 60 end)
    eq(#now == 0 and #stale == 1 and stale[1].name, "Bow", "a price over 15 minutes old asks for a scan")
    local _, unknown = L.toRepair({ bow }, d, o, function() return nil end)
    eq(#unknown, 1, "a price of unknown age asks for a scan too")
end

do
    local w = { name = "Pal", t = 100 }
    eq(L.linkTarget({ raid = true, party = true, whisper = w, now = 110, trade = 2 }), "RAID", "a raid comes first")
    eq(L.linkTarget({ instance = true, now = 0 }), "INSTANCE_CHAT", "a dungeon-finder group uses instance chat")
    eq(L.linkTarget({ party = true, whisper = w, now = 110 }), "PARTY", "then the party")
    local t, who = L.linkTarget({ whisper = w, now = 160, trade = 2 })
    eq(t .. ":" .. who, "WHISPER:Pal", "then a whisper from the last minute")
    local c, id = L.linkTarget({ whisper = w, now = 161, trade = 2 })
    eq(c .. ":" .. id, "CHANNEL:2", "an older whisper gives way to Trade")
    eq(L.linkTarget({ now = 0 }), "SAY", "with nothing else, Say")
end

do
    local d = { keep = {} }
    L.setKeep(d, 5, "3")
    eq(d.keep[5], 3, "a keep amount is saved")
    L.setKeep(d, 5, 0)
    eq(d.keep[5], nil, "0 clears it")
end

print(fails == 0 and "ok" or (fails .. " failures"))
os.exit(fails == 0 and 0 or 1)
