local ns = {}
assert(loadfile("Logic.lua"))("GoingForASong", ns)
local L = ns.Logic
local fails = 0
local function eq(a, b, msg)
    if a ~= b then fails = fails + 1; print("FAIL " .. msg .. ": got " .. tostring(a) .. " want " .. tostring(b)) end
end

local db = L.fillDefaults({})
db.opts.queueOn = true
local function item(over)
    local e = { itemID = 1, vendorUnit = 100, ahUnit = 100, count = 1, bound = false, inSet = false, quality = 1, boe = false }
    for k, v in pairs(over or {}) do e[k] = v end
    return e
end

-- cut: 100c AH after 5% is 95c, profit -5c, below 20% of 100c
eq(L.queueable(item(), db), true, "AH below vendor is queued")
-- profit 45c is over 20% of vendor (20c): kept for AH
eq(L.queueable(item({ ahUnit = 150 }), db), false, "good profit kept for AH")
-- exactly 20% over after cut: 120c net needs ahUnit 126.3; 126 gives 119.7 profit 19.7 < 20
eq(L.queueable(item({ ahUnit = 126 }), db), true, "just under percent limit queued")
eq(L.queueable(item({ ahUnit = 127 }), db), false, "just over percent limit kept")
-- no AH price never queues
local noAH = item(); noAH.ahUnit = nil
eq(L.queueable(noAH, db), false, "no AH price")
eq(L.queueable(item({ bound = true }), db), false, "soulbound")
eq(L.queueable(item({ inSet = true }), db), false, "gear set")
db.ignore[1] = true
eq(L.queueable(item(), db), false, "ignored")
db.ignore[1] = nil
db.auto[1] = true
eq(L.queueable(item(), db), false, "on auto-sell")
db.auto[1] = nil
-- stale price
eq(L.queueable(item(), db, 4), false, "stale price skipped")
eq(L.queueable(item(), db, 2), true, "fresh price ok")
db.opts.staleOn = false
eq(L.queueable(item(), db, 30), true, "stale check off")
db.opts.staleOn = true
-- amount mode per item and per stack
db.opts.limitMode = "amount"; db.opts.limitCopper = 200
eq(L.queueable(item({ vendorUnit = 100, ahUnit = 300, count = 20 }), db), true, "amount per item: profit 185 under 200")
db.opts.basis = "stack"
eq(L.queueable(item({ vendorUnit = 100, ahUnit = 300, count = 20 }), db), false, "amount per stack: profit 3700 over 200")
db.opts.basis = "item"; db.opts.limitMode = "percent"
-- safety checkbox lowers profit by one deposit (20c at vendor 100c)
db.opts.safety = true
eq(L.queueable(item({ ahUnit = 150 }), db), false, "safety: 45 - 20 = 25 still over 20")
eq(L.queueable(item({ ahUnit = 140 }), db), true, "safety: 33 - 20 = 13 under 20")
db.opts.safety = false
-- cut off
db.opts.cutOn = false
eq(L.queueable(item({ ahUnit = 119 }), db), true, "no cut: profit 19 under 20")
eq(L.queueable(item({ ahUnit = 121 }), db), false, "no cut: profit 21 over 20")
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
db.opts.warnQuality = 0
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

-- ForeverMail stats
local st = L.sellStats({ { subject = "Auction successful: Linen Cloth" }, { subject = "Auction expired: Linen Cloth (20)" }, { subject = "Auction successful: Linen Cloth (5)" } })
eq(st["Linen Cloth"].sold, 2, "sold count"); eq(st["Linen Cloth"].total, 3, "total listings")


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
