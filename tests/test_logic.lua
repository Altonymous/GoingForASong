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

-- grouping
local cats = { { key = "weapons", name = "Weapons" }, { key = "armor", name = "Armor" }, { key = "supplies", name = "Supplies" },
    { key = "miscellaneous", name = "Miscellaneous" } }
local es = { item({ category = "armor" }), item({ category = "supplies" }), item({ category = "armor" }) }
local g = L.groupByCategory(es, cats, true)
eq(#g, 2, "empty hidden"); eq(g[1].name, "Armor", "order"); eq(g[1].key, "armor", "group key"); eq(#g[1].items, 2, "items grouped")
eq(#L.groupByCategory(es, cats, false), 4, "empty shown")
g = L.groupByCategory({ item({ category = nil }), item({ category = "custom:9" }) }, cats, true)
eq(#g, 1, "loading and unknown keys share one group"); eq(g[1].key, "gfas:loading", "under Loading"); eq(#g[1].items, 2, "both there")
local leaves = L.leafCategories({ { key = "field_kit", name = "Field Kit" }, { key = "camp", name = "Camp", parent = "field_kit" }, { key = "junk", name = "Junk" } })
eq(#leaves, 2, "a parent gets no header"); eq(leaves[1].key, "camp", "its children do")

-- history keeps Categorizor keys
local recs = { { category = "Armor", categoryOrder = 2 }, { category = "armor" }, { category = "Camp Items" }, {} }
L.convertCategoryKeys(recs, cats)
eq(recs[1].category, "armor", "a name becomes its key"); eq(recs[1].categoryOrder, nil, "the old order goes")
eq(recs[2].category, "armor", "a key stays"); eq(recs[3].category, nil, "an unknown name is cleared"); eq(recs[4].category, nil, "none stays none")

-- EllesmereUI rule sets as one Categorizor rule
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
    { key = "tools", name = "Tools" }, { key = "materials", name = "Materials" }, { key = "quest_items", name = "Quest Items" }, { key = "fishing", name = "Fishing" }, { key = "tackle", name = "Tackle", parent = "fishing" },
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
eq(lost[1], "Odd", "and named"); eq(byName.Housing, nil, "a built-in with no Categorizor match is skipped")
eq(byName["Quest Items"], nil, "quest items are never moved, even from Miscellaneous")
eq(#list, 3, "Camp, Herbs, Odd"); eq(#left, 5, "five left to the defaults (279950 is still loading)")

local pf = L.fillProfile({ opts = { groupBy = "eui", soldGroupBy = "eui", mailGroupBy = "day" } })
eq(pf.opts.groupBy, "category", "EllesmereUI grouping becomes Categories"); eq(pf.opts.soldGroupBy, "category", "for history too")
eq(pf.opts.mailGroupBy, "day", "other choices stay")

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

do
    local opts = L.fillDefaults({}).opts
    local function e(name, vendor, ah, count, extra)
        local t = item({ name = name, vendorUnit = vendor, ahUnit = ah, count = count or 1 })
        for k, v in pairs(extra or {}) do t[k] = v end
        return t
    end
    local a, b, c, d = e("Bolt", 10, 100), e("Axe", 50, 80, 2), e("Cloth", 5, false), e("Dust", 5, 5000, 1, { bound = true })
    local list = { a, b, c, d }
    local function names(l) local out = {} for i, x in ipairs(l) do out[i] = x.name end return table.concat(out, ",") end
    local function by(key, desc, rec)
        return names(L.sortEntries(list, desc, function(x) return L.sortValue(key, x, opts, rec and rec[x.name]) end))
    end
    eq(by("name", false), "Axe,Bolt,Cloth,Dust", "name sorts A to Z")
    eq(by("name", true), "Dust,Cloth,Bolt,Axe", "name sorts Z to A")
    eq(by("vendor", true), "Axe,Bolt,Cloth,Dust", "vendor biggest stack total first, ties keep their order")
    eq(by("ah", true), "Dust,Axe,Bolt,Cloth", "AH biggest first, no price last")
    eq(by("ah", false), "Bolt,Axe,Dust,Cloth", "AH smallest first still puts no price last")
    eq(by("flags", false), "Dust,Bolt,Axe,Cloth", "soulbound items come before untagged ones")
    eq(by("rec", false, { Bolt = "vendor", Axe = "auction", Cloth = "scan", Dust = "" }), "Axe,Bolt,Cloth,Dust", "recommendation: auction, vendor, scan, then none")
    eq(names(list), "Bolt,Axe,Cloth,Dust", "the original list is not changed")

    local s = L.nextSort(nil, "name")
    eq(s.key .. tostring(s.desc), "namefalse", "first click on a text column sorts A to Z")
    s = L.nextSort(s, "name")
    eq(tostring(s.desc), "true", "second click reverses it")
    eq(L.nextSort(s, "name"), nil, "third click clears the sort")
    s = L.nextSort(nil, "profit")
    eq(tostring(s.desc), "true", "money columns sort biggest first")
    s = L.nextSort(s, "profit")
    eq(tostring(s.desc), "false", "second click on a money column reverses it")
    eq(L.nextSort(s, "profit"), nil, "third click clears it")
    eq(L.nextSort({ key = "name", desc = false }, "vendor").key, "vendor", "another column starts over")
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
