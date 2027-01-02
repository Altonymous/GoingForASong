local ns = {}
assert(loadfile("tests/ssd_names.lua"))()
assert(loadfile("Logic.lua"))("GoingForASong", ns)
local L = ns.Logic
local fails = 0
local function eq(a, b, msg)
    if a ~= b then
        fails = fails + 1
        print("FAIL " .. msg .. ": got " .. tostring(a) .. " want " .. tostring(b))
    end
end

local db = L.fillDefaults({})
local function item(over)
    local e = {
        itemID = 1,
        vendorUnit = 100,
        ahUnit = 100,
        count = 1,
        bound = false,
        inSet = false,
        quality = 1,
        boe = false,
    }
    for k, v in pairs(over or {}) do
        e[k] = v
    end
    return e
end

local function rec(over, age)
    return L.recommend(item(over), db, age)
end
-- cut: 100c AH after 5% is 95c, profit -5c, below 20% of 100c
eq(rec(), "vendor", "AH below vendor says vendor")
eq(rec({ ahUnit = 150 }), "auction", "good profit says auction")
eq(rec({ ahUnit = 126 }), "vendor", "just under percent limit says vendor")
eq(rec({ ahUnit = 127 }), "auction", "just over percent limit says auction")
eq(rec({ ahUnit = false }), "scan", "can be listed but no AH price says scan")
local noAH = item()
noAH.ahUnit = nil
eq(L.recommend(noAH, db), "scan", "nil AH price says scan")
local unloaded = item()
unloaded.vendorUnit = nil
eq(L.recommend(unloaded, db), "scan", "an unloaded sell price says scan")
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
db.opts.limitMode = "amount"
db.opts.limitCopper = 200
eq(rec({ vendorUnit = 100, ahUnit = 300, count = 20 }), "vendor", "amount per item: profit 185 under 200")
db.opts.basis = "stack"
eq(rec({ vendorUnit = 100, ahUnit = 300, count = 20 }), "auction", "amount per stack: profit 3700 over 200")
db.opts.basis = "item"
db.opts.limitMode = "percent"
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
local list = {
    item({ itemID = 20, quality = 0, category = "junk" }),
    item({ itemID = 21, quality = 1 }),
    item({ itemID = 22, quality = 0, category = "junk", inSet = true }),
}
db.auto[21] = true
local t = L.autoTargets(list, db)
eq(#t, 2, "auto + gray, set excluded")
db.opts.grayOn = false
eq(#L.autoTargets(list, db), 1, "grays off")
db.opts.grayOn = true
eq(
    L.grayItem(db, item({ itemID = 23, quality = 1, category = "junk" })) and true,
    true,
    "a white filed in Junk by hand sells as junk"
)
eq(
    L.grayItem(db, item({ itemID = 24, quality = 0, category = "transmog" })) and true or false,
    false,
    "a gray moved out of Junk does not"
)

-- ago and colors
eq(L.ago(30), "just now", "ago now")
eq(L.ago(8040), "2h 14m ago", "ago hours")
eq(L.ago(90061), "1d 1h ago", "ago days")

-- categories
local cats = {
    { key = "weapons", name = "Weapons" },
    { key = "armor", name = "Armor" },
    { key = "supplies", name = "Supplies" },
    { key = "miscellaneous", name = "Miscellaneous" },
}
local leaves = L.leafCategories({
    { key = "field_kit", name = "Field Kit" },
    { key = "camp", name = "Camp", parent = "field_kit" },
    { key = "junk", name = "Junk" },
})
eq(#leaves, 2, "a parent gets no header")
eq(leaves[1].key, "camp", "its children do")

local pf = L.fillProfile({
    lastTab = "sell",
    collapsed = {},
    opts = { groupBy = "category", keys = {}, colRec = true, grayOn = false },
})
eq(pf.opts.groupBy, nil, "Advisor settings are dropped")
eq(pf.opts.keys, nil, "its keys too")
eq(pf.lastTab, nil, "and its tab")
eq(pf.opts.grayOn, false, "other settings stay")

-- sold history grouping and pruning
local sdb = L.fillDefaults({})
local day = function(t)
    return os.date("%Y-%m-%d", t)
end
local now = os.time()
L.addSold(sdb, { t = now - 100, session = "A", total = 10, name = "x" })
L.addSold(sdb, { t = now - 200, session = "B", total = 20, name = "y" })
L.addSold(sdb, { t = now - 86400 - 500, session = "B", total = 5, name = "z" })
L.addSold(sdb, { t = now - 5 * 86400, session = "B", total = 7, name = "w" })
local sg = L.soldGroups(sdb, "A", now, day, function(k)
    return k
end)
eq(sg[1].title, "This session", "first group")
eq(sg[1].total, 10, "session total")
sdb.opts.keepForever = false
sdb.opts.keepNum = 2
sdb.opts.keepUnit = "days"
eq(L.pruneSold(sdb, now), 1, "prune old")

-- buyback marks the newest matching sale and drops it from the totals
local bdb = L.fillDefaults({})
L.addSold(bdb, { t = now - 50, session = "A", itemID = 9, count = 5, total = 15, name = "p" })
L.addSold(bdb, { t = now - 40, session = "A", itemID = 9, count = 5, total = 15, name = "p" })
local marked = L.markBuyback(bdb, 9, 5, now)
eq(marked == bdb.sold[2], true, "newest sale marked")
eq(bdb.sold[1].back, nil, "older sale untouched")
eq(L.markBuyback(bdb, 9, 7, now), nil, "wrong quantity not marked")
local bg = L.soldGroups(bdb, "A", now, day, function(k)
    return k
end)
eq(bg[1].count, 1, "bought back item not counted")
eq(bg[1].total, 15, "bought back total removed")

-- auction stats
do
    local log = {
        { kind = "posted", name = "Kit" },
        { kind = "posted", name = "Kit" },
        { kind = "posted", name = "Kit" },
        { kind = "sold", name = "Kit", count = 2, received = 200 },
        { kind = "sold", name = "Kit", count = 1, received = 50 },
        { kind = "expired", name = "Kit", count = 1 },
        { kind = "sold", name = "Fish", count = 4, received = 20, itemID = 7 },
    }
    local list, by = L.auctionStats(log, nil, "received")
    eq(by.Kit.posted, 3, "posted")
    eq(by.Kit.sold, 2, "sold")
    eq(by.Kit.expired, 1, "expired")
    eq(by.Kit.low, 50, "low per item")
    eq(by.Kit.high, 100, "high per item")
    eq(by.Kit.median, 75, "median per item")
    eq(list[1].name, "Kit", "busiest item first")
    local _, g = L.auctionStats(log, function(name)
        return name == "Fish" and 2 or nil
    end, "gain")
    eq(g.Fish.median, 3, "gain is received minus vendor price")
    eq(g.Kit.median, nil, "no vendor price, no gain")
end

do
    local d = L.fillDefaults({})
    L.setIgnored(d, 1, true)
    L.setIgnored(d, 2, true, { days = 3 }, 1000)
    L.setIgnored(d, 3, true, { levels = 5 }, 1000, 20)
    L.expireIgnores(d, 1000 + 2 * 86400, 24)
    eq(d.ignore[1] and d.ignore[2] and d.ignore[3] and true, true, "nothing expired yet")
    L.expireIgnores(d, 1000 + 3 * 86400, 24)
    eq(d.ignore[2], nil, "day rule expired")
    eq(d.ignore[3] ~= nil, true, "level rule not yet")
    L.expireIgnores(d, 1000 + 3 * 86400, 25)
    eq(d.ignore[3], nil, "level rule expired")
    eq(d.ignore[1], true, "always stays")
    eq(L.ignoreLeft({ untilT = 1000 + 3 * 86400 }, 1000), "3 days", "days left")
    eq(L.ignoreLeft({ untilT = 1000 + 3600 }, 1000), "1 hour", "hours left")
    eq(L.ignoreLeft({ untilLevel = 25 }, 1000), "until level 25", "level target")
    eq(L.ignoreLeft(true, 1000), nil, "always shows nothing")
end

do
    local list = L.perItem({
        { itemID = 1, name = "Pants", t = 30, total = 10, count = 1 },
        { itemID = 1, name = "Pants", t = 20, total = 10, count = 1 },
        { itemID = 1, name = "Pants", t = 10, total = 10, count = 1, back = 5 },
        { itemID = 2, name = "Axe", t = 5, total = 7, count = 2 },
    })
    eq(#list, 2, "one row per item")
    eq(list[1].sales, 2, "sales counted")
    eq(list[1].total, 20, "money added")
    eq(list[1].back, 1, "bought back tallied apart")
    eq(list[2].count, 2, "items counted")
    eq(list[1].last, 30, "latest time")
end

do
    local d = L.fillAccount(L.fillProfile({}))
    d.profiles = { Me = L.fillProfile({}), Alt = L.fillProfile({}) }
    d.charName, d.charKey = "Me", "Me Self-PvE"
    d.profiles.Alt.charKey = "Alt Other-PvE"
    d.ignore = L.protectView(d)
    local function on(id, name)
        return L.covers(L.protection(d, id), L.keyOfProfile(d, name))
    end
    local function rec(id)
        return L.protection(d, id)
    end
    L.setIgnored(d, 5, true)
    eq(
        rec(5).mode .. ":" .. tostring(rec(5).characters["Me Self-PvE"]),
        "only:true",
        "Protect on this character is only {me}"
    )
    eq(L.ignoreScope(d, 5, "Me"), "This character", "ignored here only")
    L.setIgnoreScope(d, 5, "all", "Me")
    eq(rec(5).mode .. ":" .. tostring(next(rec(5).characters)), "all:nil", "All characters is all {}")
    eq(L.ignoreScope(d, 5, "Me"), "All characters", "ignored everywhere")
    eq(#L.ignoreList(d), 1, "listed once")
    L.setIgnoreScope(d, 5, { Alt = true }, "Me")
    eq(
        rec(5).mode .. ":" .. tostring(rec(5).characters["Alt Other-PvE"]),
        "only:true",
        "Some characters is only {the ticked ones}, by key"
    )
    eq(L.ignoreScope(d, 5, "Me"), "Alt", "ignored on Alt only")
    eq(#L.ignoreList(d), 0, "not on this character list")
    L.setIgnoreScope(d, 6, "all", "Me")
    L.setIgnored(d, 6, false)
    eq(d.ignore[6], nil, "unprotecting an everywhere item lifts it on this character")
    eq(
        tostring(rec(6).characters["Me Self-PvE"]) .. tostring(on(6, "Alt")),
        "truetrue",
        "mode all adds me to the exceptions; Alt stays covered"
    )
    eq(L.ignoreScope(d, 6, "Me"), "All characters except this character", "the scope names who it was lifted on")
    eq(#L.ignoreList(d), 0, "it leaves this character list")
    L.setIgnored(d, 6, true)
    eq(
        rec(6).mode .. ":" .. tostring(next(rec(6).characters)),
        "all:nil",
        "protecting it again here takes me off the exceptions"
    )
    L.setIgnored(d, 6, true, { days = 1 }, 0, 1)
    eq(tostring(rec(6).untilAt), "nil", "protecting an item already protected here does nothing")
    rec(6).characters = { ["Alt Other-PvE"] = true, ["Me Self-PvE"] = true }
    L.setIgnored(d, 6, true)
    eq(
        tostring(rec(6).characters["Me Self-PvE"]) .. tostring(rec(6).characters["Alt Other-PvE"]),
        "niltrue",
        "other characters stay excepted"
    )
    L.setIgnoreScope(d, 6, "none", "Me")
    eq(rec(6), nil, "unprotecting on all characters deletes the record")
    L.setIgnoreScope(d, 7, { Me = true, Alt = true }, "Me")
    L.setIgnored(d, 7, false)
    eq(tostring(on(7, "Me")) .. tostring(on(7, "Alt")), "falsetrue", "mode only: unprotect here removes me")
    d.charName, d.charKey = "Alt", "Alt Other-PvE"
    L.setIgnored(d, 7, false)
    eq(rec(7), nil, "and an empty set deletes the record")
    d.charName, d.charKey = "Me", "Me Self-PvE"
    local alt = d.profiles.Alt
    alt.queue[8], alt.auto[9] = "mail", true
    L.setIgnoreScope(d, 8, "all", "Me")
    L.setIgnoreScope(d, 9, "all", "Me")
    eq(
        tostring(alt.queue[8]) .. tostring(alt.auto[9]),
        "nilnil",
        "protecting for all characters sets aside another character queue and Auto-Sell"
    )
    L.setIgnoreScope(d, 8, "none", "Me")
    eq(alt.queue[8], "mail", "unprotecting on all characters brings that character queue back")
    L.setIgnoreScope(d, 8, { Alt = true }, "Me")
    eq(alt.queue[8], nil, "protecting on a chosen character sets its queue aside")
    L.setIgnoreScope(d, 8, "me", "Me")
    eq(alt.queue[8], "mail", "and moving the protection off it brings the queue back")
    rec(9).untilAt = 10
    L.expireIgnores(d, 20, 1)
    eq(
        tostring(alt.auto[9]) .. tostring(rec(9)),
        "truenil",
        "a record running out brings back Auto-Sell on every character it covered"
    )
    alt.queue[8], alt.auto[9] = nil, nil
    L.setIgnoreScope(d, 8, "none", "Me")
    L.protectWhole(d, 10, "all", { days = 3 }, 100, 1)
    eq(tostring(on(10, "Alt")) .. tostring(rec(10).untilAt), "true259300", "All characters for 3 days")
    L.protectWhole(d, 10, "all", "keep", 200, 1)
    eq(rec(10).untilAt, 259300, "keep leaves the timer running")
    L.protectWhole(d, 10, "here", { levels = 5 }, 300, 20)
    eq(
        tostring(on(10, "Alt")) .. tostring(rec(10).untilLevel),
        "false25",
        "here narrows it to this character, until 5 levels on"
    )
    d.charName, d.charKey = "Alt", "Alt Other-PvE"
    L.expireIgnores(d, 300, 30)
    eq(rec(10) ~= nil, true, "a level limit counts only on the character that set it")
    d.charName, d.charKey = "Me", "Me Self-PvE"
    L.protectWhole(d, 10, "here", nil, 300, 20)
    eq(tostring(rec(10).untilLevel) .. tostring(d.ignore[10]), "niltrue", "until I unprotect it replaces the limit")
    L.setIgnoreScope(d, 10, "none", "Me")
    L.protectWhole(d, 12, { Alt = true, Me = true }, { days = 7 }, 0, 1)
    eq(
        tostring(on(12, "Me")) .. tostring(on(12, "Alt")) .. tostring(rec(12).untilAt),
        "truetrue604800",
        "some characters, one limit for the record"
    )
    eq(L.ignoreScope(d, 12, "Me"), "Alt, This character", "the scope names them")
    eq(L.ignoreScope(d, 12, "Me", 1), "2 characters", "past the most names it gives a count")
    local w = L.protectedWhere(d, 12)
    eq(type(w) == "table" and tostring(w.Alt) .. tostring(w.Me), "truetrue", "the box opens on those characters")
    L.protectWhole(d, 12, "here", "keep", 0, 1)
    eq(
        tostring(on(12, "Alt")) .. tostring(rec(12).untilAt),
        "false604800",
        "here narrows a set to this character, keeping the timer"
    )
    L.protectWhole(d, 12, {}, nil, 0, 1)
    eq(rec(12).untilAt, 604800, "nobody chosen changes nothing")
    eq(L.protectedWhere(d, 12), "here", "an item protected only here opens on here")
    L.setIgnoreScope(d, 12, "none", "Me")
    eq(table.concat(L.characterNames(d, "New"), ","), "Alt,Me,New", "every character with a profile, and this one")
    L.setIgnoreScope(d, 13, { Alt = true }, "Me")
    L.setIgnored(d, 13, true)
    L.setIgnored(d, 13, false)
    eq(on(13, "Alt"), true, "unprotecting here leaves another character protection alone")
    d.ignore[14] = { untilT = 50 }
    eq(
        tostring(rec(14).untilAt) .. tostring(d.ignore[14].untilT),
        "5050",
        "writing the view protects here with its limit"
    )
    d.ignore[14] = nil
    eq(rec(14), nil, "and clearing it unprotects")
end

-- the old per-character lists, the all-characters list and its exceptions become one record per item
do
    local acct = {
        profiles = {
            Me = { ignore = { [1] = true, [2] = { untilT = 500 }, [4] = true } },
            Alt = { ignore = { [1] = { untilT = 300 }, [2] = { untilT = 900 }, [3] = { untilLevel = 30 }, [4] = true } },
            Gone = { ignore = { [5] = true } },
        },
        ignoreAll = { [4] = true, [6] = { untilT = 70 } },
        ignoreExcept = { [4] = { Alt = true, Gone = true }, [6] = { Me = true } },
    }
    local keys = { Me = "Me Self-PvE", Alt = "Alt Other-PvP" }
    L.migrateProtect(acct, function(n)
        return keys[n]
    end)
    local p = acct.protect
    eq(
        p[1].mode .. ":" .. tostring(p[1].characters["Me Self-PvE"]) .. ":" .. tostring(p[1].untilAt),
        "only:true:nil",
        "a character protection becomes only {that character}; for good wins over a limit elsewhere"
    )
    eq(
        tostring(p[2].characters["Me Self-PvE"]) .. tostring(p[2].characters["Alt Other-PvP"]) .. p[2].untilAt,
        "truetrue900",
        "the same item on two characters is one record, the later limit kept"
    )
    eq(p[3].untilLevel .. ":" .. p[3].levelOf, "30:Alt Other-PvP", "a level limit keeps the character it counts on")
    eq(
        tostring(p[4].mode)
            .. ":"
            .. tostring(p[4].characters["Alt Other-PvP"])
            .. ":"
            .. tostring(p[4].characters["?Gone"]),
        "all:nil:true",
        "all characters keeps its exceptions, less a character that protected it itself"
    )
    eq(p[5].characters["?Gone"], true, "a character Syndicator does not know is kept by name until it logs in")
    eq(
        p[6].mode .. ":" .. tostring(p[6].characters["Me Self-PvE"]) .. ":" .. p[6].untilAt,
        "all:true:70",
        "an exception and a limit on all characters carry over"
    )
    eq(
        tostring(acct.ignoreAll) .. tostring(acct.ignoreExcept) .. tostring(acct.profiles.Me.ignore),
        "nilnilnil",
        "the old fields go"
    )
    eq(acct.profiles.Alt.charKey, "Alt Other-PvP", "each known character keeps its key")
    L.claimKey(acct, "Gone", "Gone Again-PvE")
    eq(
        tostring(p[5].characters["?Gone"]) .. tostring(p[5].characters["Gone Again-PvE"]),
        "niltrue",
        "logging in swaps the name for the key"
    )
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
    d.queue[1] = "once"
    d.queue[3] = "always"
    local bound = item({ itemID = 5, vendorUnit = 100, ahUnit = 400, bound = true })
    d.queue[5] = "once"
    local out = L.auctionItems({ auction, vendor, set, ign, bound }, d)
    eq(#out, 2, "only queued items that can be auctioned")
    eq(out[1].itemID, 1, "right item")
    eq(out[2].itemID, 3, "queued set item too")
    eq(#L.batches({ 1, 2, 3, 4, 5 }, 2), 3, "five items in mails of two")
    eq(#L.batches({ 1, 2, 3 }, 12)[1], 3, "one mail")
    eq(
        L.listingPrice(400, { postRule = "undercut", postUndercutNum = 1, postUndercutUnit = "copper" }),
        399,
        "minus a copper"
    )
    eq(
        L.listingPrice(100000, { postRule = "undercut", postUndercutNum = 2, postUndercutUnit = "silver" }),
        99800,
        "minus two silver"
    )
    eq(
        L.listingPrice(400, { postRule = "undercut", postUndercutNum = 5, postUndercutUnit = "percent" }),
        380,
        "minus five percent"
    )
    eq(
        L.fillProfile({ opts = { postRule = "percent", postPercent = 7 } }).opts.postUndercutUnit,
        "percent",
        "old percent rule carried over"
    )
    eq(L.listingPrice(400, { postRule = "lowest" }), 400, "lowest found")
    eq(
        L.listingPrice(1, { postRule = "undercut", postUndercutNum = 1, postUndercutUnit = "copper" }),
        1,
        "never below one copper"
    )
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
    local function logOf(...)
        return { ... }
    end
    local sold = function()
        return { kind = "sold", name = "Widget", count = 1, received = 140 }
    end
    local expired = function()
        return { kind = "expired", name = "Widget", count = 1 }
    end
    local function dbWith(log)
        local d = L.fillDefaults({})
        d.auctionLog = log
        return d
    end
    local function recWith(log, over)
        return L.recommend(item(over or { name = "Widget", ahUnit = 150 }), dbWith(log))
    end
    -- ahUnit 150: 142.5 after the cut, profit 42.5c against a 20c deposit, so it must sell 32% of the time
    eq(recWith({}), "auction", "no history leaves a good item on auction")
    eq(recWith(logOf(sold(), sold())), "auction", "sales alone never block auction")
    eq(recWith(logOf(expired())), "auction", "one failure alone does not block a profitable item")
    eq(
        recWith(logOf(expired(), expired(), expired(), expired())),
        "vendor",
        "a record far under the break-even rate says vendor"
    )
    eq(recWith(logOf(sold(), expired(), expired())), "auction", "a record just above break-even stays on auction")
    eq(
        recWith(logOf(expired(), expired(), expired(), expired()), { name = "Other", ahUnit = 150 }),
        "auction",
        "other items are not affected"
    )
    eq(
        recWith(logOf(expired(), expired(), expired(), expired()), { name = "Widget", ahUnit = 5000 }),
        "auction",
        "a huge profit outweighs failures"
    )
    eq(
        L.recommend(item({ name = "Widget", ahUnit = 150 }), { opts = L.fillDefaults({}).opts }),
        "auction",
        "no log is fine"
    )

    local e = item({ name = "Widget", ahUnit = 150 })
    eq(L.failLines(e, dbWith(logOf(sold()))), nil, "no failures, no tooltip lines")
    local lines = L.failLines(e, dbWith(logOf(sold(), expired(), expired(), expired(), expired())))
    eq(lines[1], "Auction record: sold 1, failed 4.", "record line")
    eq(lines[2], "At this price it has to sell 32% of the time to beat the vendor, and it has sold 20%.", "reason line")
    eq(#L.failLines(e, dbWith(logOf(sold(), sold(), expired()))), 1, "no reason line while it still pays")
    eq(
        L.losesOnAuction(item({ name = "Widget", vendorUnit = 0 }), dbWith(logOf(expired()))),
        false,
        "unsellable to the vendor is never flagged"
    )

    local text = table.concat(
        L.explain(item({ name = "Widget", ahUnit = 150 }), dbWith(logOf(expired(), expired(), expired(), expired()))),
        " "
    )
    eq(text:find("safer choice", 1, true) ~= nil, true, "explain says why vendor won")
end

-- one queue entry per item, per action, once or every visit
do
    local d = L.fillDefaults({})
    local function st(id)
        local a, al = L.queueOf(d, id)
        return tostring(a) .. (al and "+" or "")
    end
    L.cycleQueue(d, 7, "mail", "LeftButton")
    eq(st(7), "mail", "left-click queues once")
    L.cycleQueue(d, 7, "mail", "LeftButton")
    eq(st(7), "nil", "left-click again: off")
    L.cycleQueue(d, 7, "mail", "LeftButton")
    L.cycleQueue(d, 7, "mail", "RightButton")
    eq(st(7), "mail+", "right-click turns once into every visit")
    L.cycleQueue(d, 7, "mail", "LeftButton")
    eq(st(7), "mail", "left-click turns every visit into once")
    L.setQueue(d, 7, nil)
    L.cycleQueue(d, 7, "bank", "RightButton")
    eq(st(7), "bank+", "right-click: every visit at once")
    L.cycleQueue(d, 7, "bank", "RightButton")
    eq(st(7), "nil", "right-click again: off")
    L.cycleQueue(d, 7, "vendor", "LeftButton")
    L.cycleQueue(d, 7, "auction", "LeftButton")
    eq(st(7), "auction", "another action replaces the queued one")
    L.cycleQueue(d, 7, "vendor", "RightButton")
    eq(d.auto[7], true, "vendor every visit is the Auto-Sell List")
    eq(d.queue[7], nil, "and nothing else")
    L.setQueue(d, 8, "auction", true)
    eq(d.queue[8], "always", "auction keeps its saved values")
    d.queue[9] = true
    eq(st(9), "auction", "an old true means auction once")
    L.setQueue(d, 10, "mail", false)
    L.doneOnce(d, 10, "mail")
    eq(st(10), "nil", "a once entry leaves when done")
    L.setQueue(d, 11, "bank", true)
    L.doneOnce(d, 11, "bank")
    eq(st(11), "bank+", "an every-visit entry stays")
    local es = { { itemID = 11, count = 1 }, { itemID = 8, count = 1 } }
    eq(#L.queuedFor(es, d, "bank"), 1, "queued for the bank")
    eq(#L.auctionItems(es, d), 1, "bank items stay out of the auction queue")
    d.ignore[11] = true
    eq(#L.queuedFor(es, d, "bank"), 1, "a protected item still goes to the bank")
    L.unqueueRisky(d, 11)
    eq(st(11), "bank+", "protecting keeps the bank queue")
    L.unqueueRisky(d, 8)
    eq(st(8), "nil", "and drops the others")
    d.queueAmt[12] = { bank = { n = 2 }, mail = { n = 1 } }
    L.unqueueRisky(d, 12)
    eq(d.queueAmt[12].mail, nil, "an amount for mail goes")
    eq(d.queueAmt[12].bank.n, 2, "an amount for the bank stays")
    d.ignore[11] = nil
    d.parked = {}
    L.setQueue(d, 13, "auction", true)
    d.auto[14] = true
    d.queueAmt[15] = { mail = { n = 3 } }
    d.override = { [13] = "auction" }
    for _, id in ipairs({ 13, 14, 15 }) do
        L.setIgnored(d, id, true)
    end
    eq(st(13) .. st(14) .. tostring(d.queueAmt[15]), "nilnilnil", "protecting the whole item sets its queues aside")
    eq(d.override[13], nil, "and drops a one-time pass")
    for _, id in ipairs({ 13, 14, 15 }) do
        L.setIgnored(d, id, false)
    end
    eq(d.queue[13], "always", "Unprotect brings back the auction queue")
    eq(d.auto[14], true, "and the Auto-Sell entry")
    eq(d.queueAmt[15].mail.n, 3, "and a queued amount")
    eq(d.override[13], nil, "but not the pass")
    L.setIgnored(d, 13, true)
    L.setQueue(d, 13, "mail")
    L.setIgnored(d, 13, false)
    eq(d.queue[13], "mail", "a queue set while protected wins over the one set aside")
    L.setQueue(d, 13, nil)
    L.setIgnored(d, 16, true, { days = 1 }, 1000)
    d.parked[16] = { queue = "vendor" }
    L.expireIgnores(d, 1000 + 2 * 86400, 1)
    eq(d.queue[16], "vendor", "a protection that runs out brings its queue back too")
    d.queue[16] = nil
end

-- grays sell every visit on their own, and show it
do
    local d = L.fillDefaults({})
    local gray = { itemID = 20, quality = 0, category = "junk", vendorUnit = 5, count = 1 }
    local function st()
        local a, al = L.queueOf(d, 20, gray)
        return tostring(a) .. (al and "+" or "")
    end
    eq(st(), "vendor+", "a gray reads as vendor every visit")
    eq((L.queueOf(d, 20)), nil, "but only when the entry is passed")
    L.cycleQueue(d, 20, "vendor", "RightButton", gray)
    eq(st(), "nil", "right-click takes it off")
    eq(d.noGray[20], true, "and remembers that")
    eq(#L.autoTargets({ gray }, d), 0, "so it no longer sells")
    L.cycleQueue(d, 20, "vendor", "RightButton", gray)
    eq(st(), "vendor+", "right-click puts it back")
    eq(d.auto[20], nil, "without the Auto-Sell List")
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
    local list = {
        { itemID = 1, name = "A", vendorUnit = 0, count = 1, bag = 0, slot = 1 },
        { itemID = 2, name = "B", vendorUnit = 5, count = 1, bag = 0, slot = 2 },
    }
    L.sortByValue(list)
    eq(list[1].itemID, 2, "items with no vendor price sort last without error")
end

do
    local d = L.fillDefaults({})
    d.queue[1] = "vendor"
    d.queue[2] = "once"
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
    local function stacks()
        return {
            { itemID = 5, count = 20, bag = 0, slot = 1, vendorUnit = 1 },
            { itemID = 5, count = 20, bag = 0, slot = 2, vendorUnit = 1 },
            { itemID = 5, count = 2, bag = 0, slot = 3, vendorUnit = 1 },
        }
    end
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
    local sword =
        { itemID = 7, name = "Sword", ahUnit = 1950, vendorUnit = 1916, count = 1, repair = 90, damaged = true }
    local bow = { itemID = 8, name = "Bow", ahUnit = 3100, vendorUnit = 2426, count = 1, repair = 105, damaged = true }
    local hat = { itemID = 9, name = "Hat", ahUnit = 5000, vendorUnit = 1557, count = 1, repair = 99, damaged = true }
    local whole = { itemID = 10, name = "Mace", ahUnit = 5000, vendorUnit = 1557, count = 1 }
    for id = 7, 10 do
        if id ~= 9 then
            L.setQueue(d, id, "auction")
        end
    end
    local fresh = L.toRepair({ sword, bow, hat, whole }, d, o, function()
        return 60
    end)
    eq(#fresh == 1 and fresh[1].name, "Bow", "only queued, damaged gear that still profits after repair is offered")
    local now, stale = L.toRepair({ bow }, d, o, function()
        return 16 * 60
    end)
    eq(#now == 0 and #stale == 1 and stale[1].name, "Bow", "a price over 15 minutes old asks for a scan")
    local _, unknown = L.toRepair({ bow }, d, o, function()
        return nil
    end)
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

do
    local d = { ignore = {}, keep = { [3] = 2, [4] = 5 } }
    d.ignore[4] = true
    eq(L.partProtect(d, 3), 2, "the amount protected")
    eq(L.partProtect(d, 4), nil, "an item protected in full has no amount")
    eq(L.partProtect(d, 9), nil, "nor one with none protected")
    L.setOverride(d, 3, "vendor")
    eq(L.partProtect(d, 3, "vendor"), nil, "passed through for selling, nothing is held back from it")
    eq(L.partProtect(d, 3, "auction"), 2, "but still from posting")
    d.queue, d.auto = {}, {}
    L.clearOnce(d, 3, "vendor")
    eq(d.override[3], nil, "the pass ends with that action")
end

-- who an item is mailed to
do
    local d = L.fillProfile({})
    eq(type(d.mailFor), "table", "profiles keep mail picks")
    eq(L.mailLine(L.mailRecipients(d, 1), 20), nil, "nobody picked, no line")
    L.addMailRecipient(d, 1, "Bob", nil, true)
    eq(L.mailLine(L.mailRecipients(d, 1), 20), "Mail to Bob", "one pick for all of it")
    eq(L.mailLine(L.mailRecipients(d, 1), 20, true), "Mail to Bob, guessed", "a guess says so")
    L.addMailRecipient(d, 2, "Mira", 4, true)
    L.addMailRecipient(d, 2, "Bob", 4, false)
    local sh = L.mailShares(L.mailRecipients(d, 2), 7)
    eq(
        sh[1].give .. "," .. sh[2].give .. "," .. sh[2].short,
        "4,3,1",
        "first in full, the next what is left, and the shortfall"
    )
    eq(
        L.mailLine(L.mailRecipients(d, 2), 7),
        "Mail to Mira 4, Bob 4 |cffff8a1f(1 short)|r",
        "the line names each and the shortfall"
    )
    L.addMailRecipient(d, 2, "bob-Thrall", 2, false)
    eq(#L.mailRecipients(d, 2) .. L.mailRecipients(d, 2)[2].amount, "22", "picking someone again replaces them")
    L.mailSent(d, 2, "Bob", 1)
    eq(L.mailRecipients(d, 2)[2].amount, 1, "a once pick sent short keeps what is missing")
    L.mailSent(d, 2, "Bob", 1)
    eq(#L.mailRecipients(d, 2), 1, "and goes once it has it all")
    L.mailSent(d, 2, "Mira", 4)
    eq(#L.mailRecipients(d, 2), 1, "a remembered pick stays")
    L.removeMailRecipient(d, 2, "Mira")
    eq(d.mailFor[2], nil, "the last one off clears the item")
    L.addMailRecipient(d, 2, "Mira", 4, true)
    L.addMailRecipient(d, 2, "Bob", 4, true)
    L.setQueue(d, 1, "mail")
    L.setQueue(d, 2, "mail")
    L.setQueue(d, 3, "mail")
    local rows =
        { { itemID = 1, count = 20 }, { itemID = 2, count = 7 }, { itemID = 3, count = 1 }, { itemID = 4, count = 2 } }
    local g = L.mailGroups(d, rows, function(r)
        return r.count
    end)
    local names = {}
    for _, x in ipairs(g) do
        names[#names + 1] = tostring(x.name) .. "=" .. x.count
    end
    eq(table.concat(names, ","), "Bob=23,Mira=4,nil=0", "one group per recipient, nobody picked last in its own")
    eq(g[1].items[2].give .. "," .. g[1].items[2].short, "3,1", "a split item goes in each group with its share")
    local d2 = L.fillDefaults({})
    L.addMailRecipient(d2, 5, "Crawler Christ", 1, true)
    L.addMailRecipient(d2, 6, "CrawlerChrist-RPPvP", 1, true)
    L.setQueue(d2, 5, "mail")
    L.setQueue(d2, 6, "mail")
    eq(#L.mailGroups(d2, { { itemID = 5, count = 1 }, { itemID = 6, count = 1 } }, function(r)
        return r.count
    end), 1, "one group for a name however its spaces and suffix are written")
end

-- the Inbox
do
    local sold = {
        kind = "auction",
        auction = { kind = "sold" },
        moneyCopper = 900,
        moneyLeftCopper = 900,
        expiresAt = 500,
        attachments = {},
    }
    local cod =
        { kind = "cod", senderName = "Tidepods", codCopper = 100, expiresAt = 10, attachments = { { itemLink = "x" } } }
    local letter = { kind = "player", senderName = "Bob", moneyCopper = 0, expiresAt = 20, attachments = {} }
    local herbs =
        { senderName = "Mira", expiresAt = 30, attachments = { { itemLink = "y" }, { itemLink = "z", takenAt = 1 } } }
    local game = { kind = "game", senderName = "Customer Support", expiresAt = 40, attachments = {} }
    local own = { kind = "own", senderName = "Crawler Christ", attachments = {} }
    eq(
        L.inboxKind(sold) .. L.inboxKind(cod) .. L.inboxKind(letter) .. L.inboxKind(game),
        "soldcodplayersgame",
        "each mail has its kind"
    )
    eq(L.inboxKind(own), "players", "your own characters' mail groups with players")
    eq(L.inboxKind(herbs), "players", "and so does mail the library has not typed")
    local n, soon, money = L.inboxSummary({ sold, cod, letter }, 0)
    eq(n .. "," .. soon .. "," .. money, "3,3,900", "how many, how many expire soon, money to collect")
    eq(table.concat(L.collectKinds(nil), ","), "auction,own,player,game", "Open All collects every kind but COD")
    eq(table.concat(L.collectKinds("expired"), ","), "auction:expired", "an auction filter collects its auction kind")
    eq(table.concat(L.collectKinds("players"), ","), "player,own", "Players takes player and own mail")
    eq(table.concat(L.collectKinds("game"), ","), "game", "Game takes game mail")
    eq(L.collectKinds("cod"), nil, "COD cannot be collected, as it pays")
    eq(L.attachmentsLeft(herbs), 1, "taken attachments do not count")
end

-- the profession guess for Mail
do
    local S = L.SKILL
    local db = {
        profiles = {
            Me = { professions = { [S.tailoring] = 100 } },
            Alt = { professions = { [S.tailoring] = 50 } },
            Smith = { professions = { [S.blacksmithing] = 80 } },
            Miner = { professions = { [S.engineering] = 10 } },
        },
    }
    eq(L.professionGuess(db, 7, 5, "Me"), "Alt", "cloth goes to the one other tailor")
    db.profiles.Medic = { professions = { [S.firstAid] = 100 } }
    eq(
        L.professionGuess(db, 7, 5, "Me"),
        "Alt",
        "First Aid does not make a cloth user: the tailor is still the only one"
    )
    db.profiles.Medic = nil
    eq(L.professionGuess(db, 7, 7, "Me"), nil, "metal has two users here, so no guess")
    eq(
        L.professionGuess(db, 7, 7, "Me", function(n)
            return n ~= "Miner"
        end),
        "Smith",
        "one that cannot get your mail does not count"
    )
    eq(L.professionGuess(db, 2, 0, "Me"), nil, "gear is never guessed")
    eq(L.professionGuess(db, 9, 4, "Me"), "Smith", "a Blacksmithing recipe goes to the smith")
    local d = { mailFor = {} }
    L.addMailRecipient(d, 5, "Alt", nil, false, true)
    eq(L.mailLine(L.mailRecipients(d, 5), 3), "Mail to Alt, guessed", "the mail line says it was guessed")
    L.addMailRecipient(d, 5, "Bob", nil, true)
    eq(#L.mailRecipients(d, 5), 1, "a pick of your own replaces the guess")
    eq(L.mailRecipients(d, 5)[1].name, "Bob", "with who you picked")
    local text = L.encodeProfessions({ [197] = 60, [185] = 10 })
    eq(text, "P1:185,197", "professions go to friends as their skill line IDs")
    local back = L.decodeProfessions(text)
    eq(back[197] and back[185] and L.professionNames(back), "Cooking, Tailoring", "and read back by name")
    eq(L.decodeProfessions("hello"), nil, "anything else is ignored")
    local db2 = { profiles = { Me = {}, Kaz = { professions = { [S.enchanting] = 100 } }, Alt = { professions = {} } } }
    eq(L.disenchanter(db2, "", "Me"), "Kaz", "the one Enchanter is the Disenchanter")
    eq(select(2, L.disenchanter(db2, "", "Me")), true, "as a guess")
    eq(L.disenchanter(db2, "Alt", "Me"), "Alt", "unless one is set")
    eq(L.disenchanter(db2, "", "Kaz"), nil, "and never the one playing")
    eq(
        L.disenchantable(4, 2) and L.disenchantable(2, 4) and not L.disenchantable(4, 1) and not L.disenchantable(7, 3),
        true,
        "green to epic weapons and armour can be disenchanted"
    )
    local d3 = { mailFor = {} }
    L.addMailRecipient(d3, 9, "Kaz", nil, true, nil, true)
    eq(
        L.mailLine(L.mailRecipients(d3, 9), 1),
        "Disenchant: mail to Kaz (Enchanter)",
        "the line says it goes to be disenchanted"
    )
    d3.mailFor = {}
    L.addMailRecipient(d3, 9, "Dee", nil, true, nil, "set")
    eq(
        L.mailLine(L.mailRecipients(d3, 9), 1),
        "Disenchant: mail to Dee (Disenchanter)",
        "a Disenchanter set in Settings says so"
    )
    local data = {
        {
            class = 4,
            quality = 2,
            minLevel = 5,
            maxLevel = 15,
            skill = 1,
            results = {
                { itemID = 10940, chance = 80, minQuantity = 1, maxQuantity = 2 },
                { itemID = 10938, chance = 20, minQuantity = 1, maxQuantity = 2 },
            },
        },
    }
    local prices = { [10940] = 100, [10938] = 500 }
    local value, skill = L.disenchantValue(data, 4, 2, 10, function(id)
        return prices[id]
    end)
    eq(value, 270, "disenchant value: chance times the average amount times the price, summed")
    eq(skill, 1, "with the Enchanting skill it needs")
    eq(
        L.disenchantValue(data, 4, 2, 30, function(id)
            return prices[id]
        end),
        nil,
        "no bracket, no value"
    )
    eq(
        L.disenchantValue(data, 4, 2, 10, function(id)
            return id == 10940 and 100 or nil
        end),
        nil,
        "nor with a material unpriced"
    )
end

do
    local d = L.fillDefaults({})
    d.queue[1], d.queue[2], d.queue[3] = "mail:always", "mail", "always"
    eq(L.mailAlways(d, 1), true, "mail every visit reopens the picker as every visit")
    eq(L.mailAlways(d, 2), false, "mail once stays once")
    eq(L.mailAlways(d, 3), false, "auction every visit is not mail")
end

do
    local d = L.fillDefaults({})
    local e = { itemID = 9, count = 1 }
    eq(#L.tags(d, e), 0, "an item with no rule has no tags")
    d.queue[9] = "mail:always"
    d.keep[9] = 3
    eq(table.concat(L.tags(d, e), ","), "Keep 3,Mail always", "tags list the amount kept and the queue")
    d.ignore[9] = { by = "t" }
    d.auto[9], d.override = true, { [9] = "auction" }
    eq(table.concat(L.tags(d, e), ","), "Protected,Auto-Sell,Pass", "protection, Auto-Sell and a pass")
    d.ignore[9], d.auto[9], d.keep[9], d.override = nil, nil, nil, nil
    d.queue[9] = "vendor"
    eq(table.concat(L.tags(d, e), ","), "Vendor once", "a queue once says once")
end

do
    local rs = {
        ["RP PvP Horde"] = { mailLog = { { t = 1 } }, auctionLog = {} },
        ["RP PvE Alliance"] = { mailLog = { { t = 2 } } },
        ["Hardcore Horde"] = { mailLog = { { t = 3 } }, auctionLog = { { t = 4 } } },
        ["HC Horde"] = { mailLog = { { t = 5 } }, auctionLog = {}, priceHist = { [7] = {} } },
        ["PvE Horde"] = { mailLog = { { t = 6 } } },
    }
    L.renameRulesets(rs)
    eq(rs["RP PvP Horde"], nil, "the old RP PvP key goes")
    eq(rs["RPPvP Horde"] and rs["RPPvP Horde"].mailLog[1].t, 1, "and its data is under RPPvP")
    eq(rs["RP Alliance"] and rs["RP Alliance"].mailLog[1].t, 2, "RP PvE becomes RP")
    eq(rs["Hardcore Horde"], nil, "the old Hardcore key goes")
    local hc = rs["HC Horde"]
    eq(hc.priceHist[7] ~= nil, true, "when both exist the library-word entry is kept")
    eq(#hc.mailLog .. ":" .. hc.mailLog[1].t .. hc.mailLog[2].t, "2:53", "and the old mail log is added to it")
    eq(rs["PvE Horde"].mailLog[1].t, 6, "a key in the library's words is left alone")
end

eq(
    L.sameName("Crawler\194\160Christ-RPPvP", "crawler christ"),
    true,
    "names match through the mail library's rule, no-break space too"
)
eq(L.sameName("", ""), false, "an empty name matches nobody")

do
    local f = L.rekeyFriends({
        ["crawler christ"] = { at = 5, skills = "old" },
        crawlerchrist = { at = 9, skills = "new" },
        ["mira bell"] = { at = 3 },
        ["kaz"] = { at = 1 },
    })
    eq(f["crawler christ"], nil, "a friend key with a space goes")
    eq(f.crawlerchrist.skills, "new", "and on a collision the newer share is kept")
    local g =
        L.rekeyFriends({ ["crawler christ"] = { at = 9, skills = "new" }, crawlerchrist = { at = 5, skills = "old" } })
    eq(g.crawlerchrist.skills, "new", "whichever key held it")
    eq(f.mirabell and f.mirabell.at, 3, "a two-word friend is re-keyed")
    eq(f.kaz and f.kaz.at, 1, "a one-word friend keeps its share")
end

do
    eq(L.ruleDefaults().priceHist, nil, "a new market has no price table")
end

do
    assert(loadfile("Dock.lua"))("GoingForASong", ns)
    local D = ns.Dock
    local inv = { left = 100, top = 700, width = 1020, height = 600 }
    local function at(l, t, w, h)
        return { left = l, top = t, width = w or 800, height = h or 600 }
    end
    eq(D.snapSide(at(1130, 700), inv), "right", "a panel within 20 units of Inventory's right edge joins on the right")
    eq(D.snapSide(at(1141, 700), inv), nil, "21 units off it does not")
    eq(D.snapSide(at(-710, 650), inv), "left", "the left edge joins the same way")
    eq(D.snapSide(at(1130, 90), inv), nil, "facing edges that do not overlap along their length do not join")
    eq(D.snapSide(at(150, 1310), inv, 20, 1440), "top", "above, when both fit the screen's height")
    eq(D.snapSide(at(150, 1310), inv, 20, 1000), nil, "and never above or below when they do not")
    eq(D.snapSide(at(150, 95), inv, 20, 1440), "bottom", "below the same way")
    local r = D.place("right", inv, 800, 600)
    eq(r.left .. "," .. r.top, "1120,700", "docked on the right it touches flush, lined up at the top")
    r = D.place("left", inv, 800, 500)
    eq(
        r.left .. "," .. r.top .. "," .. r.height,
        "-700,700,600",
        "on the left its own width sits before Inventory, at Inventory's height"
    )
    r = D.place("top", inv, 800, 500)
    eq(r.left .. "," .. r.top .. "," .. r.width, "100,1200,1020", "above, at Inventory's width")
    r = D.place("bottom", inv, 800, 500)
    eq(r.left .. "," .. r.top, "100,100", "below, under Inventory's bottom edge")
    eq(D.firstSide(inv, 800, 600, 2560, 1440), "right", "the first time it opens on the right where it fits")
    eq(D.firstSide(at(1500, 700, 1020), 800, 600, 2560, 1440), "left", "else on the left")
    eq(D.firstSide(at(300, 700, 1020), 800, 600, 1365, 768), nil, "and separated when neither fits")
    eq(D.opposite.left, "right", "a side's opposite, for Inventory joining the panel")
end

print(fails == 0 and "ok" or (fails .. " failures"))
os.exit(fails == 0 and 0 or 1)
