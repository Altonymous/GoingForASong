local _, ns = ...
ns = ns or {}
local Logic = {}
ns.Logic = Logic

Logic.AH_CUT = 0.05
Logic.DEPOSIT_RATE = 0.2

function Logic.accountDefaults()
    return { chars = {}, profiles = {}, ignoreAll = {}, rulesets = {} }
end

-- shared by the characters of one ruleset and faction, such as PvE and Horde: they share an auction house and mail
function Logic.ruleDefaults()
    return { mailLog = {}, auctionLog = {}, auctionSeen = {}, known = {}, priceHist = {} }
end

function Logic.fillRule(r)
    for k, v in pairs(Logic.ruleDefaults()) do
        if r[k] == nil then r[k] = v end
    end
    return r
end

-- Mail and auction lines from before they named their character cannot be shown per character, so they go.
function Logic.ownLogs(r)
    if r.ownedLogs then return end
    for _, key in ipairs({ "mailLog", "auctionLog" }) do
        local kept = {}
        for _, rec in ipairs(r[key] or {}) do
            if rec.from then kept[#kept + 1] = rec end
        end
        r[key] = kept
    end
    r.ownedLogs = true
end

function Logic.profileDefaults()
    return {
        ignore = {}, auto = {}, queue = {}, queueAmt = {}, keep = {}, sold = {}, bags = {}, bank = {}, guild = {}, noGray = {},
        opts = {
            grayOn = true, autoOnOpen = true,
            keepForever = true, keepNum = 30, keepUnit = "days",
            limitMode = "percent", limitPercent = 20, limitCopper = 200,
            basis = "item", cutOn = true, safety = false, staleOn = true, staleNum = 3, staleUnit = "days",
            mailTo = "",
            postRule = "undercut", postUndercutNum = 1, postUndercutUnit = "copper", postHours = 8,
            mailHistForever = true, mailHistNum = 90, mailHistUnit = "days",
            auctionHistForever = true, auctionHistNum = 90, auctionHistUnit = "days", auctionProfit = "received",
            bagsHideEmpty = true, keepFilter = false, baitListings = 15, baitOutlier = 3, baitJump = 5, baitSlope = 50, repairFreshMins = 15, linkPreview = false,
        },
    }
end

-- Settings of the Advisor window, which the bag window replaced.
local ADVISOR_OPTS = { "openOn", "groupBy", "hideEmpty", "soldGroupBy", "soldHideEmpty", "mailGroupBy", "mailHideEmpty",
    "auctionGroupBy", "auctionHideEmpty", "mailOffer", "postOffer", "mailAsk", "postSource", "windowScale", "keys",
    "colTags", "colVendor", "colAH", "colProfit", "colRec" }

local function fillMissing(into, from)
    for k, v in pairs(from) do
        if into[k] == nil then into[k] = v end
    end
end

function Logic.fillAccount(db)
    fillMissing(db, Logic.accountDefaults())
    return db
end

function Logic.fillProfile(p)
    local d = Logic.profileDefaults()
    if p.opts then
        p.opts.clickLeft, p.opts.clickRight, p.opts.clickMiddle = nil, nil, nil
    end
    p.opts = p.opts or {}
    if p.opts.staleDays and not p.opts.staleNum then
        p.opts.staleNum, p.opts.staleUnit = p.opts.staleDays, "days"
    end
    p.opts.staleDays = nil
    if p.opts.postRule == "same" then p.opts.postRule = "lowest"
    elseif p.opts.postRule == "copper" then p.opts.postRule = "undercut" end
    if p.opts.postRule == "percent" then
        p.opts.postRule, p.opts.postUndercutUnit, p.opts.postUndercutNum = "undercut", "percent", p.opts.postPercent or 5
    end
    p.opts.postPercent = nil
    p.opts.postAsk = nil
    local o2 = p.opts
    o2.auctionMode, o2.mailOn, o2.postOn = nil, nil, nil
    if o2.histForever ~= nil then
        for _, who in ipairs({ "mail", "auction" }) do
            if o2[who .. "HistForever"] == nil then
                o2[who .. "HistForever"], o2[who .. "HistNum"], o2[who .. "HistUnit"] = o2.histForever, o2.histNum, o2.histUnit
            end
        end
        o2.histForever, o2.histNum, o2.histUnit = nil, nil, nil
    end
    for _, k in ipairs(ADVISOR_OPTS) do o2[k] = nil end
    p.collapsed, p.lastTab = nil, nil
    -- the Disenchant action was removed; its queued items would otherwise wait for nothing
    for id, q in pairs(p.queue or {}) do
        if tostring(q):match("^disenchant") then p.queue[id] = nil end
    end
    for _, amt in pairs(p.queueAmt or {}) do amt.disenchant = nil end
    -- bank and guild bank copies were kept here before Syndicator became the one source
    if p.bank then p.bank.saved = nil end
    if p.guild then p.guild.saved = nil end
    local o = d.opts
    d.opts = nil
    fillMissing(p, d)
    fillMissing(p.opts, o)
    return p
end

-- everything in one table, as the tests use it
function Logic.fillDefaults(db)
    return Logic.fillRule(Logic.fillProfile(Logic.fillAccount(db)))
end

function Logic.matches(query, ...)
    query = (query or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if query == "" then return true end
    local fields = { ... }
    for word in query:gmatch("%S+") do
        local found = false
        for _, f in ipairs(fields) do
            if tostring(f or ""):lower():find(word, 1, true) then found = true break end
        end
        if not found then return false end
    end
    return true
end

function Logic.toCopper(g, s, c)
    return (tonumber(g) or 0) * 10000 + (tonumber(s) or 0) * 100 + (tonumber(c) or 0)
end

function Logic.splitCopper(n)
    n = math.max(0, math.floor(tonumber(n) or 0))
    return math.floor(n / 10000), math.floor(n % 10000 / 100), n % 100
end

function Logic.money(n)
    if n == nil then return "|cff888888-|r" end
    local sign = n < 0 and "-" or ""
    local g, s, c = Logic.splitCopper(math.abs(n))
    local parts = {}
    if g > 0 then parts[#parts + 1] = "|cffffd700" .. g .. "g|r" end
    if s > 0 or g > 0 then parts[#parts + 1] = "|cffc0c0c0" .. s .. "s|r" end
    parts[#parts + 1] = "|cffc87533" .. c .. "c|r"
    return sign .. table.concat(parts, " ")
end

function Logic.plainMoney(n)
    local g, s, c = Logic.splitCopper(n)
    if g > 0 then return ("%dg %ds %dc"):format(g, s, c) end
    if s > 0 then return ("%ds %dc"):format(s, c) end
    return c .. "c"
end

function Logic.ago(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    if seconds < 60 then return "just now" end
    local d = math.floor(seconds / 86400)
    local h = math.floor(seconds % 86400 / 3600)
    local m = math.floor(seconds % 3600 / 60)
    if d > 0 then return ("%dd %dh ago"):format(d, h) end
    if h > 0 then return ("%dh %dm ago"):format(h, m) end
    return ("%dm ago"):format(m)
end

function Logic.agoColor(seconds)
    if seconds == nil then return 0.6, 0.6, 0.6 end
    if seconds < 12 * 3600 then return 0.5, 0.84, 0.54 end
    if seconds < 3 * 86400 then return 1, 0.75, 0.3 end
    return 1, 0.45, 0.45
end

local function ownIgnore(db) return db.ignoreOwn or db.ignore end

function Logic.ignoreList(db)
    local ids, seen = {}, {}
    for _, t in ipairs({ ownIgnore(db), db.ignoreAll or {} }) do
        for id in pairs(t) do
            if not seen[id] then seen[id] = true; ids[#ids + 1] = id end
        end
    end
    table.sort(ids)
    return ids
end

local function ignoreValue(rule, now, level)
    if rule and rule.days then return { untilT = (now or 0) + rule.days * 86400 } end
    if rule and rule.levels then return { untilLevel = (level or 1) + rule.levels } end
    return true
end

-- rule: nil ignores for good, { days = n } until then, { levels = n } until the character gains n levels.
-- It applies to this character only.
function Logic.setIgnored(db, itemID, on, rule, now, level)
    if not on then
        ownIgnore(db)[itemID] = nil
        if db.ignoreAll then db.ignoreAll[itemID] = nil end
        return
    end
    ownIgnore(db)[itemID] = ignoreValue(rule, now, level)
    db.auto[itemID] = nil
end

-- how long an ignored item stays hidden, in words; nil when it is hidden for good
function Logic.ignoreLeft(v, now)
    if type(v) ~= "table" then return nil end
    if v.untilLevel then return "until level " .. v.untilLevel end
    local secs = math.max(0, (v.untilT or now) - now)
    if secs >= 86400 then
        local days = math.ceil(secs / 86400)
        return days .. (days == 1 and " day" or " days")
    end
    local h = math.max(1, math.ceil(secs / 3600))
    return h .. (h == 1 and " hour" or " hours")
end

local function expired(v, now, level)
    return type(v) == "table" and ((v.untilT and now >= v.untilT) or (v.untilLevel and level >= v.untilLevel))
end

function Logic.expireIgnores(db, now, level)
    for _, t in ipairs({ ownIgnore(db), db.ignoreAll or {} }) do
        for id, v in pairs(t) do
            if expired(v, now, level) then t[id] = nil end
        end
    end
end

function Logic.ignoreScope(db, id, me)
    if db.ignoreAll and db.ignoreAll[id] then return "All characters" end
    local names = {}
    for name, p in pairs(db.profiles or {}) do
        if p.ignore[id] then names[#names + 1] = (name == me) and "This character" or name end
    end
    table.sort(names)
    if #names == 0 or (#names == 1 and names[1] == "This character") then return "This character" end
    return table.concat(names, ", ")
end

function Logic.ignoreSet(db, id, names)
    local set = {}
    for _, n in ipairs(names) do
        local p = db.profiles and db.profiles[n]
        if (db.ignoreAll and db.ignoreAll[id]) or (p and p.ignore[id]) then set[n] = true end
    end
    return set
end

-- scope: "me", "all", or a set of character names
function Logic.setIgnoreScope(db, id, scope, me)
    local own = ownIgnore(db)
    local v = (db.ignoreAll and db.ignoreAll[id]) or own[id]
    for _, p in pairs(db.profiles or {}) do
        v = v or p.ignore[id]
        p.ignore[id] = nil
    end
    v = v or true
    own[id] = nil
    if db.ignoreAll then db.ignoreAll[id] = nil end
    if scope == "all" then
        db.ignoreAll[id] = v
    elseif scope == "me" then
        own[id] = v
    else
        for name in pairs(scope) do
            if name == me then
                own[id] = v
            else
                db.profiles[name] = db.profiles[name] or Logic.fillProfile({})
                db.profiles[name].ignore[id] = v
            end
        end
    end
end

function Logic.setAuto(db, itemID, on)
    db.auto[itemID] = on or nil
    if on then db.ignore[itemID] = nil end
end

function Logic.count(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

function Logic.netAH(ahUnit, opts)
    return ahUnit * (opts.cutOn and (1 - Logic.AH_CUT) or 1)
end

-- the 8-hour deposit, per item; lost when a listing does not sell
function Logic.depositEa(vendorUnit)
    return vendorUnit * Logic.DEPOSIT_RATE
end

-- The one auction price everything reads: what posting it now would list at, once the live auction house has been
-- checked for it (or a price typed or picked), else Auctionator's last scan.
function Logic.unitPrice(e)
    return e.liveUnit or e.ahUnit
end

-- a repair is paid before posting, so it comes off what the auction house pays; the vendor buys it as it is
function Logic.profitEa(e, opts)
    local unit = Logic.unitPrice(e)
    if not unit then return nil end
    local p = Logic.netAH(unit, opts) - e.vendorUnit - (e.repair or 0) / math.max(1, e.count or 1)
    if opts.safety then p = p - Logic.depositEa(e.vendorUnit) end
    return p
end

-- share of listings that must sell for the AH to beat the vendor
function Logic.needPct(e, opts)
    local unit = Logic.unitPrice(e)
    if not unit then return nil end
    local p = Logic.netAH(unit, opts) - e.vendorUnit
    if p <= 0 then return nil end
    local d = Logic.depositEa(e.vendorUnit)
    if d <= 0 then return nil end
    return math.floor(100 * d / (p + d) + 0.5)
end

-- "vendor", "auction", "scan" (it can be listed but Auctionator has no usable price) or "" (it cannot be sold on the AH).
Logic.STALE_UNITS = { minutes = 60, hours = 3600, days = 86400, weeks = 604800 }

function Logic.staleSeconds(o)
    return (o.staleNum or 3) * (Logic.STALE_UNITS[o.staleUnit] or 86400)
end

local totalsCache = {}

-- Per item name: how many listings sold and expired, the gold the sales paid, and the items in each.
function Logic.listingTotals(log)
    if not log then return {} end
    if totalsCache.log == log and totalsCache.n == #log then return totalsCache.by end
    local by = {}
    for _, r in ipairs(log) do
        local t = by[r.name]
        if not t then
            t = { sold = 0, expired = 0, received = 0, soldItems = 0, expiredItems = 0 }
            by[r.name] = t
        end
        local n = r.count or 1
        if r.kind == "sold" then
            t.sold, t.received, t.soldItems = t.sold + 1, t.received + (r.received or 0), t.soldItems + n
        elseif r.kind == "expired" then
            t.expired, t.expiredItems = t.expired + 1, t.expiredItems + n
        end
    end
    totalsCache.log, totalsCache.n, totalsCache.by = log, #log, by
    return by
end

-- Share of listings that sell, leaning toward 50% until the item has a record.
local function sellRate(t) return (t.sold + 1) / (t.sold + t.expired + 2) end

-- The share of listings that must sell for the auction house to beat the vendor, 0 to 1; nil when it never does.
local function breakEven(e, opts)
    local p = Logic.netAH(Logic.unitPrice(e), opts) - e.vendorUnit
    local d = Logic.depositEa(e.vendorUnit)
    if p <= 0 or d <= 0 then return nil end
    return d / (p + d)
end

-- True when the item has failed before and its record says it sells less often than it needs to
-- to beat the vendor at today's prices.
function Logic.losesOnAuction(e, db)
    if not e.name or not Logic.unitPrice(e) or (e.vendorUnit or 0) <= 0 then return false end
    local t = Logic.listingTotals(db.auctionLog)[e.name]
    if not t or t.expired == 0 then return false end
    local need = breakEven(e, db.opts)
    return need ~= nil and sellRate(t) < need
end

-- Tooltip lines about the item's failed listings; nil when it has never failed.
function Logic.failLines(e, db)
    local t = e.name and Logic.listingTotals(db.auctionLog)[e.name]
    if not t or t.expired == 0 then return nil end
    local lines = { ("Auction record: sold %d, failed %d."):format(t.sold, t.expired) }
    if Logic.losesOnAuction(e, db) then
        lines[2] = ("At this price it has to sell %d%% of the time to beat the vendor, and it has sold %d%%."):format(
            math.floor(breakEven(e, db.opts) * 100 + 0.5), math.floor(100 * t.sold / (t.sold + t.expired) + 0.5))
    end
    return lines
end

-- ageSecs: how long ago Auctionator saw this item's price (nil when unknown)
-- ignoreRecord: leave out what the item's past listings did
function Logic.recommend(e, db, ageSecs, ignoreRecord)
    local o = db.opts
    if e.bound then return "" end
    local unit = Logic.unitPrice(e)
    if not (unit and unit > 0) then return "scan" end
    if not e.liveUnit and o.staleOn and ageSecs and ageSecs > Logic.staleSeconds(o) then return "scan" end
    if e.vendorUnit == 0 then return "auction" end
    local profit = Logic.profitEa(e, o)
    local belowLimit
    if o.limitMode == "percent" then
        belowLimit = profit < e.vendorUnit * (o.limitPercent or 0) / 100
    else
        local scale = (o.basis == "stack") and (e.count or 1) or 1
        belowLimit = profit * scale < (o.limitCopper or 0)
    end
    if belowLimit then return "vendor" end
    if not ignoreRecord and Logic.losesOnAuction(e, db) then return "vendor" end
    return "auction"
end

-- Stacks to sell so that `keep` items stay: the biggest stacks go first and the last one may be a part of a stack.
-- Returns { { e = stack, take = n }, ... }; an empty list when nothing is above the keep amount.
function Logic.sellPlan(stacks, keep)
    local total = 0
    for _, s in ipairs(stacks) do total = total + s.count end
    local left = total - (keep or 0)
    local sorted = {}
    for _, s in ipairs(stacks) do sorted[#sorted + 1] = s end
    table.sort(sorted, function(a, b) return a.count > b.count end)
    local plan = {}
    for _, s in ipairs(sorted) do
        if left <= 0 then break end
        local take = math.min(s.count, left)
        plan[#plan + 1] = { e = s, take = take }
        left = left - take
    end
    return plan
end

local function stacksOf(entries, itemID, usable)
    local out = {}
    for _, e in ipairs(entries) do
        if e.itemID == itemID and usable(e) then out[#out + 1] = e end
    end
    return out
end

function Logic.autoTargets(entries, db)
    local out, planned = {}, {}
    local map = Logic.stackActMap(entries, db)
    local function info(e) return map[e] or {} end
    -- stacks queued by amount for something else, or held back, stay out of the whole-item selling
    local function sellable(e)
        local i = info(e)
        return not e.inSet and e.vendorUnit > 0 and i.act == "vendor" and not i.amount
    end
    for _, e in ipairs(entries) do
        if db.auto[e.itemID] and sellable(e) then
            local keep = db.keep and db.keep[e.itemID]
            if not keep then
                out[#out + 1] = { e = e, how = "Auto" }
            elseif not planned[e.itemID] then
                planned[e.itemID] = true
                for _, t in ipairs(Logic.sellPlan(stacksOf(entries, e.itemID, sellable), keep)) do
                    out[#out + 1] = { e = t.e, how = "Auto", take = t.take < t.e.count and t.take or nil }
                end
            end
        end
    end
    for _, e in ipairs(entries) do
        local i = info(e)
        local queued = i.act == "vendor" and (i.amount or (db.queue[e.itemID] == "vendor" and not db.auto[e.itemID]))
        if queued and not e.inSet and e.vendorUnit > 0 then
            out[#out + 1] = { e = e, how = "Queue" }
        end
    end
    for _, e in ipairs(entries) do
        if Logic.graySells(db, e) and sellable(e) then out[#out + 1] = { e = e, how = "Gray" } end
    end
    return out
end

-- most valuable item first; stacks of the same item stay together, biggest stack first
function Logic.sortByValue(list)
    local best = {}
    for _, e in ipairs(list) do
        local v = e.vendorUnit * e.count
        if v > (best[e.itemID] or -1) then best[e.itemID] = v end
    end
    table.sort(list, function(a, b)
        if a.itemID ~= b.itemID then
            local av, bv = best[a.itemID], best[b.itemID]
            if av ~= bv then return av > bv end
            local an, bn = a.name or "", b.name or ""
            if an ~= bn then return an < bn end
            return a.itemID < b.itemID
        end
        if a.count ~= b.count then return a.count > b.count end
        if a.bag ~= b.bag then return (a.bag or 0) < (b.bag or 0) end
        return (a.slot or 0) < (b.slot or 0)
    end)
    return list
end

function Logic.sum(list)
    local total = 0
    for _, e in ipairs(list) do total = total + e.vendorUnit * e.count end
    return total
end

-- Categories that only hold other categories take no items themselves, so they get no header.
function Logic.leafCategories(categories)
    local isParent = {}
    for _, c in ipairs(categories) do
        if c.parent then isParent[c.parent] = true end
    end
    local out = {}
    for _, c in ipairs(categories) do
        if not isParent[c.key] then out[#out + 1] = c end
    end
    return out
end

-- History saved a category name from EllesmereUI; it now keeps a Songbook key. A name that matches a category
-- becomes its key; anything else is cleared, so the record is asked about again.
function Logic.convertCategoryKeys(records, categories)
    local known, byName = {}, {}
    for _, c in ipairs(categories) do
        known[c.key] = true
        if type(c.name) == "string" then byName[c.name:lower()] = c.key end
    end
    for _, r in ipairs(records or {}) do
        local was = r.category
        if was ~= nil and not known[was] then
            r.category = type(was) == "string" and byName[was:lower()] or nil
        end
        r.categoryOrder = nil
    end
end

local EUI_SAME = { ilvlMin = true, ilvlMax = true, classID = true, subClassID = true }
local BINDS = { bop = true, boe = true, warbound = true }

-- An EllesmereUI rule set ({ all, any, none }) as one Songbook rule. Returns the rule (nil for none) and
-- whether it came over whole; false when it holds something a Songbook rule cannot say.
function Logic.ellesmereRule(set)
    if type(set) ~= "table" then return nil, true end
    if (type(set.any) == "table" and next(set.any)) or (type(set.none) == "table" and next(set.none)) then return nil, false end
    local all = set.all
    if type(all) ~= "table" then return nil, true end
    local rule = {}
    for field, v in pairs(all) do
        local empty = v == false or (type(v) == "table" and next(v) == nil)
        if empty or field == "namesAll" then
        elseif EUI_SAME[field] and type(v) == "number" then
            rule[field] = v
        elseif field == "quality" and type(v) == "table" then
            local lo, hi, n = nil, nil, 0
            for q, on in pairs(v) do
                if on and type(q) == "number" then
                    n = n + 1
                    lo, hi = math.min(lo or q, q), math.max(hi or q, q)
                end
            end
            if n > 0 then
                if hi - lo + 1 ~= n then return nil, false end
                rule.qualityMin, rule.qualityMax = lo, hi
            end
        elseif field == "bind" and BINDS[v] then
            rule.bind = v
        elseif field == "expansion" and type(v) == "number" then
            rule.expansion = v
        elseif field == "name" and type(v) == "string" then
            if rule.name then return nil, false end
            rule.name = v
        elseif field == "names" and type(v) == "table" then
            local list = {}
            for _, n in ipairs(v) do
                if type(n) ~= "table" or n.how or type(n.text) ~= "string" then return nil, false end
                list[#list + 1] = n.text
            end
            if rule.name or (all.namesAll and #list > 1) then return nil, false end
            rule.name = #list == 1 and list[1] or list
        else
            return nil, false
        end
    end
    if next(rule) == nil then return nil, true end
    return rule, true
end

-- EllesmereUI's built-in categories and the Songbook default that took their place
Logic.EUI_TO_KEY = {
    ["Junk"] = "junk", ["Camp Items"] = "camp", ["Consumables"] = "potions", ["Gear Enhancements"] = "imbues",
    ["Professions"] = "tools", ["Trade Goods"] = "materials",
    ["Weapons / Trinkets"] = "weapons", ["Armor"] = "armor", ["Miscellaneous"] = "miscellaneous",
}

-- raw: { key, name, icon, user, set, items } per EllesmereUI category. categories: Songbook's list.
-- currentOf(itemID): the item's Songbook key now, or nil while it loads.
-- A player's own category comes over whole, unless a default has its name. An item put by hand in a built-in
-- one (or in such a same-named one) is moved only when Songbook's defaults would leave it in Miscellaneous:
-- the defaults now file the rest, quest items and junk among them, by what they are, and pinning would stop that.
-- Quest items are never moved: asked about without a bag slot, Songbook files some of them under
-- Miscellaneous, and a pin would keep them out of Quest Starters and Finished.
-- Returns the list for AddCategories, the names whose rule did not come, and the items left to the defaults.
function Logic.ellesmereImport(raw, categories, currentOf)
    local nameOf, keyByName = {}, {}
    for _, c in ipairs(categories) do
        nameOf[c.key] = c.name
        if type(c.name) == "string" then keyByName[c.name:lower()] = c.key end
    end
    local list, lost, leftAlone = {}, {}, {}
    local merged = {}
    for _, c in ipairs(raw) do
        local name = type(c.name) == "string" and c.name:match("^%s*(.-)%s*$") or ""
        local items = type(c.items) == "table" and c.items or {}
        local target = c.user and keyByName[name:lower()] or (not c.user and Logic.EUI_TO_KEY[c.key]) or nil
        if c.user and not target and name ~= "" and #name <= 40 then
            local entry = { name = name, icon = type(c.icon) == "number" and c.icon or nil, items = #items > 0 and items or nil }
            local rule, whole = Logic.ellesmereRule(c.set)
            entry.rule = rule
            if not whole then lost[#lost + 1] = name end
            list[#list + 1] = entry
        elseif target and nameOf[target] then
            for _, id in ipairs(items) do
                if currentOf(id) == "miscellaneous" then
                    local entry = merged[target]
                    if not entry then
                        entry = { name = nameOf[target], items = {} }
                        merged[target] = entry
                        list[#list + 1] = entry
                    end
                    entry.items[#entry.items + 1] = id
                else
                    leftAlone[#leftAlone + 1] = id
                end
            end
        end
    end
    return list, lost, leftAlone
end

local UNIT_SECONDS = { hours = 3600, days = 86400, weeks = 604800, months = 2592000 }
Logic.UNIT_SECONDS = UNIT_SECONDS

function Logic.addSold(db, rec)
    db.sold[#db.sold + 1] = rec
end

function Logic.pruneSold(db, now)
    local o = db.opts
    if o.keepForever then return 0 end
    local limit = (o.keepNum or 30) * (UNIT_SECONDS[o.keepUnit] or 86400)
    local kept, removed = {}, 0
    for _, r in ipairs(db.sold) do
        if now - r.t <= limit then kept[#kept + 1] = r else removed = removed + 1 end
    end
    db.sold = kept
    return removed
end

-- newest first: this session, then earlier today, then one group per day.
-- dayKey(t) returns a sortable day string; label(dayKey) its heading. amount(r) is what each record adds to the group total.
function Logic.dayGroups(list, sessionID, now, dayKey, label, amount)
    local groups, byKey = {}, {}
    local today, yesterday = dayKey(now), dayKey(now - 86400)
    local function add(key, title, order, r)
        local g = byKey[key]
        if not g then
            g = { key = key, title = title, order = order, items = {}, total = 0, count = 0 }
            byKey[key] = g
            groups[#groups + 1] = g
        end
        g.items[#g.items + 1] = r
        if not r.back then
            g.total = g.total + (amount(r) or 0)
            g.count = g.count + 1
        end
    end
    for i = #list, 1, -1 do
        local r = list[i]
        local dk = dayKey(r.t)
        if sessionID and r.session == sessionID then
            add("session", "This session", 0, r)
        elseif dk == today then
            add("today", sessionID and "Earlier today" or "Today", 1, r)
        elseif dk == yesterday then
            add("yesterday", "Yesterday", 2, r)
        else
            add(dk, label(dk), 3, r)
        end
    end
    table.sort(groups, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.key > b.key
    end)
    return groups
end

function Logic.soldGroups(db, sessionID, now, dayKey, label)
    return Logic.dayGroups(db.sold, sessionID, now, dayKey, label, function(r) return r.total end)
end

-- one entry per item from records listed newest first: sales and items counted, money added, latest time.
-- Bought back sales are not counted; they are tallied in back.
function Logic.perItem(records)
    local by, out = {}, {}
    for _, r in ipairs(records) do
        local k = r.itemID or r.name
        local a = by[k]
        if not a then
            a = { itemID = r.itemID, name = r.name, icon = r.icon, quality = r.quality, link = r.link, to = r.to,
                category = r.category, sales = 0, count = 0, total = 0, back = 0, last = r.t }
            by[k] = a
            out[#out + 1] = a
        end
        if r.back then
            a.back = a.back + 1
        else
            a.sales = a.sales + 1
            a.count = a.count + (r.count or 1)
            a.total = a.total + (r.total or 0)
        end
        if r.t > a.last then a.last = r.t end
    end
    return out
end

-- entries in the new vendor buyback list that the old list did not have (matched by item and quantity)
function Logic.newBuybacks(old, new)
    local left = {}
    for _, o in ipairs(old or {}) do
        local k = tostring(o.itemID) .. ":" .. tostring(o.qty)
        left[k] = (left[k] or 0) + 1
    end
    local out = {}
    for _, n in ipairs(new or {}) do
        local k = tostring(n.itemID) .. ":" .. tostring(n.qty)
        if (left[k] or 0) > 0 then left[k] = left[k] - 1 else out[#out + 1] = n end
    end
    return out
end

-- a sale already recorded by this addon in the last few seconds, not yet claimed by a buyback entry
function Logic.findOwnSale(db, itemID, qty, now)
    for i = #db.sold, 1, -1 do
        local r = db.sold[i]
        if now - r.t > 10 then return nil end
        if r.itemID == itemID and r.count == qty and not r.claimed then return r end
    end
end

-- the newest matching sale that was not already bought back
-- Where a Ctrl+Shift+clicked link goes: the group first, then whoever a whisper was last swapped with in the
-- last minute, then Trade where it exists, else Say. at: { raid, instance, party, whisper = { name, t }, now, trade }.
Logic.WHISPER_SECS = 60

function Logic.linkTarget(at)
    if at.raid then return "RAID" end
    if at.instance then return "INSTANCE_CHAT" end
    if at.party then return "PARTY" end
    local w = at.whisper
    if w and w.name and at.now - w.t <= Logic.WHISPER_SECS then return "WHISPER", w.name end
    if at.trade then return "CHANNEL", at.trade end
    return "SAY"
end

-- 0 or nothing clears it, so an item keeps none unless asked.
function Logic.setKeep(db, itemID, n)
    n = tonumber(n)
    db.keep[itemID] = n and n >= 1 and math.floor(n) or nil
end

function Logic.markBuyback(db, itemID, qty, now)
    for i = #db.sold, 1, -1 do
        local r = db.sold[i]
        if r.itemID == itemID and not r.back and (qty == nil or r.count == qty) then
            r.back = now
            return r
        end
    end
end

-- One queue entry per item: which action it waits for, once or every visit. Vendor every visit is the
-- Auto-Sell List; auction keeps its older "once" and "always" values, which saved data already holds.
Logic.QUEUE_ACTIONS = { "auction", "vendor", "mail", "bank" }

function Logic.grayItem(db, e)
    return db.opts.grayOn and e.quality == 0 and (e.vendorUnit or 0) > 0 and not e.inSet and not db.ignore[e.itemID]
end

-- A gray sells every visit unless it is queued for something else or was taken off by hand.
function Logic.graySells(db, e)
    return Logic.grayItem(db, e) and not db.auto[e.itemID] and db.queue[e.itemID] == nil and not db.noGray[e.itemID]
end

-- Pass the entry to count a gray that sells on its own as queued for the vendor every visit.
function Logic.queueOf(db, itemID, e)
    if db.auto[itemID] then return "vendor", true end
    local q = db.queue[itemID]
    if q == nil then
        if e and Logic.graySells(db, e) then return "vendor", true end
        return nil
    end
    if q == "vendor" then return "vendor", false end
    if q == "once" or q == true then return "auction", false end
    if q == "always" then return "auction", true end
    local act, rest = tostring(q):match("^(%a+)(.*)$")
    return act, rest == ":always"
end

function Logic.setQueue(db, itemID, act, always)
    db.queue[itemID], db.auto[itemID] = nil, nil
    if not act then return end
    if act == "vendor" then
        if always then db.auto[itemID] = true else db.queue[itemID] = "vendor" end
    elseif act == "auction" then
        db.queue[itemID] = always and "always" or "once"
    else
        db.queue[itemID] = always and (act .. ":always") or act
    end
end

-- Left-click turns "once" on or off, right-click "every visit".
function Logic.cycleQueue(db, itemID, act, button, e)
    local cur, always = Logic.queueOf(db, itemID, e)
    local want = button == "RightButton"
    local grayRepeat = e and act == "vendor" and want and Logic.grayItem(db, e)
    if cur == act and always == want then
        Logic.setQueue(db, itemID, nil)
        if grayRepeat then db.noGray[itemID] = true end
    elseif grayRepeat then
        Logic.setQueue(db, itemID, nil)
        db.noGray[itemID] = nil
    else
        Logic.setQueue(db, itemID, act, want)
    end
end

-- An item queued for auction that now earns less there than from a vendor (a repair, a fallen price) leaves the
-- auction queue, so its recommendation (Vendor) shows again. Returns the names taken off.
function Logic.dropLosers(db, entries, opts)
    local out = {}
    for _, e in ipairs(entries) do
        local amt = db.queueAmt and db.queueAmt[e.itemID]
        local queued = Logic.queueOf(db, e.itemID) == "auction" or (amt and amt.auction)
        -- a price being typed or picked is the gamer's call, not a reason to take the item off
        local p = queued and not e.bound and not e.handPriced and e.vendorUnit and Logic.profitEa(e, opts)
        if p and p < 0 then
            if Logic.queueOf(db, e.itemID) == "auction" then Logic.setQueue(db, e.itemID, nil) end
            if amt then
                amt.auction = nil
                if next(amt) == nil then db.queueAmt[e.itemID] = nil end
            end
            out[#out + 1] = e.name or ("item " .. e.itemID)
        end
    end
    return out
end

-- Mail and bank entries that are done once leave the queue; every-visit entries stay.
function Logic.doneOnce(db, itemID, act)
    local cur, always = Logic.queueOf(db, itemID)
    if cur == act and not always then Logic.setQueue(db, itemID, nil) end
    local amt = db.queueAmt and db.queueAmt[itemID]
    if amt then
        amt[act] = nil
        if next(amt) == nil then db.queueAmt[itemID] = nil end
    end
end

-- Part of an item queued by amount: queueAmt[itemID][act] = { n = count, at = { [slot key] = true } }, where
-- "keep" holds stacks back from the whole-item queue. The game keeps no lasting id for a stack and a sort
-- moves them, so the amount is what counts; at only says which stacks to mark first.
local AMT_ORDER = { "auction", "vendor", "mail", "bank", "keep" }

function Logic.slotKey(e) return (e.bag or 0) * 1000 + (e.slot or 0) end

-- For each stack of one item, in order: { act, always, amount } (amount: queued by amount, not whole).
function Logic.stackActs(db, itemID, stacks, e)
    local left = {}
    for k, a in pairs(db.queueAmt and db.queueAmt[itemID] or {}) do left[k] = a end
    local whole, always = Logic.queueOf(db, itemID, e)
    local out, used = {}, {}
    local function take(i, k)
        local n = stacks[i].count or 1
        local a = left[k]
        out[i] = { act = k ~= "keep" and k or nil, amount = true }
        left[k] = { n = a.n - n, at = a.at }
    end
    for i, st in ipairs(stacks) do
        for _, k in ipairs(AMT_ORDER) do
            local a = left[k]
            if a and a.at[Logic.slotKey(st)] and a.n >= (st.count or 1) then take(i, k) break end
        end
    end
    for i, st in ipairs(stacks) do
        if not out[i] then
            for _, k in ipairs(AMT_ORDER) do
                local a = left[k]
                if a and a.n >= (st.count or 1) then take(i, k) break end
            end
        end
        out[i] = out[i] or { act = whole, always = always }
    end
    return out
end

-- A stack row's button: that stack goes to act, or back out of it when it already goes there.
function Logic.toggleStack(db, itemID, stacks, i, act, e)
    local cur = Logic.stackActs(db, itemID, stacks, e)[i]
    local st = stacks[i]
    local n, key = st.count or 1, Logic.slotKey(st)
    local amt = db.queueAmt[itemID] or {}
    db.queueAmt[itemID] = amt
    local function add(k, d)
        local a = amt[k] or { n = 0, at = {} }
        a.n = a.n + d
        a.at[key] = d > 0 or nil
        amt[k] = a.n > 0 and a or nil
    end
    if cur.amount then add(cur.act or "keep", -n) end
    local want = cur.act ~= act and act or nil
    local whole = Logic.queueOf(db, itemID, e)
    if want == nil then
        if whole then add("keep", n) end
    elseif want ~= whole then
        add(want, n)
    end
    if next(amt) == nil then db.queueAmt[itemID] = nil end
end

-- What one stack queued by amount took from that amount once it is done.
function Logic.spendAmt(db, e, act)
    local amt = db.queueAmt and db.queueAmt[e.itemID]
    local a = amt and amt[act]
    if not a then return end
    a.n = a.n - (e.count or 1)
    a.at[Logic.slotKey(e)] = nil
    if a.n <= 0 then amt[act] = nil end
    if next(amt) == nil then db.queueAmt[e.itemID] = nil end
end

-- Every stack's queue, by entry, for a flat list of bag entries.
function Logic.stackActMap(entries, db)
    local groups, order = {}, {}
    for _, e in ipairs(entries) do
        local g = groups[e.itemID]
        if not g then g = {}; groups[e.itemID] = g; order[#order + 1] = e.itemID end
        g[#g + 1] = e
    end
    local map = {}
    for _, id in ipairs(order) do
        local g = groups[id]
        for i, info in ipairs(Logic.stackActs(db, id, g, g[1])) do map[g[i]] = info end
    end
    return map
end

function Logic.queuedFor(entries, db, act)
    local out = {}
    local map = Logic.stackActMap(entries, db)
    for _, e in ipairs(entries) do
        if map[e].act == act and not db.ignore[e.itemID] then out[#out + 1] = e end
    end
    return out
end

-- The items the gamer queued for the Auction event. "once" leaves the queue after one mail or post; "always" stays.
function Logic.auctionItems(entries, db)
    local out, totals = {}, {}
    for _, e in ipairs(entries) do
        totals[e.itemID] = (totals[e.itemID] or 0) + e.count
    end
    local map = Logic.stackActMap(entries, db)
    for _, e in ipairs(entries) do
        local info = map[e]
        local keep = info.always and db.keep and db.keep[e.itemID]
        local held = keep and totals[e.itemID] <= keep
        if not e.bound and info.act == "auction" and (info.amount or not held) then out[#out + 1] = e end
    end
    return out
end

-- Queued auction gear worth repairing: profitEa already takes the repair off, so above zero it still beats the vendor.
-- Spending gold on a repair is only trusted on a recent price; the rest comes back as stale to ask for a scan.
function Logic.toRepair(entries, db, opts, ageOf)
    local fresh, stale = {}, {}
    local limit = (opts.repairFreshMins or 15) * 60
    for _, e in ipairs(Logic.auctionItems(entries, db)) do
        if e.damaged and (e.repair or 0) > 0 and e.vendorUnit and Logic.profitEa(e, opts) > 0 then
            local age = ageOf(e)
            if age and age <= limit then fresh[#fresh + 1] = e else stale[#stale + 1] = e end
        end
    end
    return fresh, stale
end

-- What an auction house price is compared with: the lowest prices seen on earlier visits, newest last.
Logic.HIST_KEEP, Logic.HIST_GAP = 20, 6 * 3600

function Logic.recordPrice(hist, key, price, now)
    if not key or not price or price <= 0 then return end
    local list = hist[key] or {}
    hist[key] = list
    local last = list[#list]
    if last and now - last.t < Logic.HIST_GAP then
        last.t, last.p = now, price
    else
        list[#list + 1] = { t = now, p = price }
    end
    while #list > Logic.HIST_KEEP do table.remove(list, 1) end
end

-- The usual price: the middle of every earlier price known. Needs at least two, so one odd scan is never "usual".
function Logic.typicalPrice(own, others)
    local v = {}
    for _, r in ipairs(own or {}) do v[#v + 1] = r.p end
    for _, p in ipairs(others or {}) do if p and p > 0 then v[#v + 1] = p end end
    if #v < 2 then return nil end
    return Logic.median(v)
end

-- What to list at when nobody on the auction house sells the item: the last scan, else the last price this addon saw.
function Logic.historyPrice(ahUnit, own)
    if ahUnit and ahUnit > 0 then return ahUnit end
    local last = own and own[#own]
    return last and last.p or nil
end

function Logic.batches(list, size)
    local out = {}
    for i, v in ipairs(list) do
        local b = math.ceil(i / size)
        out[b] = out[b] or {}
        out[b][#out[b] + 1] = v
    end
    return out
end

Logic.COIN_COPPER = { copper = 1, silver = 100, gold = 10000 }

-- Bait: cheap listings placed to drag the price down, often several close together so each looks like a normal step.
-- Listings priced far over the middle price (gold selling, scams) are left out, however many there are, and only the
-- cheapest few of the rest count. Within the
-- cheapest half of those, the jump between neighbours that best clears its bar splits bait from the market. The
-- bar rises with the share of items under the jump: a handful under a wall needs a small jump, hundreds a big one.
function Logic.markBait(tiers, opts)
    opts = opts or {}
    local limit = opts.baitListings or 15
    local base, slope = (opts.baitJump or 5) / 100, (opts.baitSlope or 50) / 100
    local all = {}
    for _, t in ipairs(tiers) do
        t.bait = nil
        if not t.mine then all[#all + 1] = t end
    end
    -- the middle listing's price; by listing, not by item, so one huge pile at an absurd price cannot become the middle
    local middle = all[math.ceil((#all + 1) / 2)]
    local cap = middle and middle.price * (opts.baitOutlier or 3)
    local others, total = {}, 0
    for _, t in ipairs(all) do
        if #others >= limit or t.price > cap then break end
        others[#others + 1] = t
        total = total + t.qty
    end
    -- of the jumps that clear their bar, the one clearing it by most is where bait ends
    local cum, at, best = 0, nil, 0
    for i = 1, #others - 1 do
        cum = cum + others[i].qty
        if cum > total / 2 then break end
        local over = (1 - others[i].price / others[i + 1].price) - (base + slope * cum / total)
        if over >= 0 and (not at or over > best) then at, best = i, over end
    end
    for i = 1, at or 0 do others[i].bait = true end
    return tiers
end

function Logic.listingPrice(ahUnit, opts)
    if not ahUnit or ahUnit <= 0 then return nil end
    local price = ahUnit
    if opts.postRule == "undercut" then
        local n = opts.postUndercutNum or 1
        if opts.postUndercutUnit == "percent" then
            price = math.floor(ahUnit * (100 - n) / 100)
        else
            price = ahUnit - n * (Logic.COIN_COPPER[opts.postUndercutUnit] or 1)
        end
    end
    return math.max(1, price)
end

-- 2, 8 and 24 hour listings are the values 1, 2 and 3 the game takes
Logic.POST_HOURS = { [2] = 1, [8] = 2, [24] = 3 }

-- which is "mail" or "auction": each history has its own keep-time setting
function Logic.pruneLog(list, now, opts, which)
    if opts[which .. "HistForever"] ~= false then return list end
    local limit = (opts[which .. "HistNum"] or 90) * (UNIT_SECONDS[opts[which .. "HistUnit"]] or 86400)
    local kept = {}
    for _, r in ipairs(list) do
        if now - r.t <= limit then kept[#kept + 1] = r end
    end
    return kept
end

-- "Auction successful: Name (3)" and "Auction expired: Name (3)"; the count defaults to 1
function Logic.parseAuctionMail(subject)
    local kind, rest = (subject or ""):match("^Auction (%a+): (.+)$")
    if not rest then return nil end
    if kind ~= "successful" and kind ~= "expired" then return nil end
    local name, n = rest:match("^(.-)%s*%((%d+)%)$")
    if not name then name, n = rest, 1 end
    return kind == "successful" and "sold" or "expired", name, tonumber(n) or 1
end

-- a mail keeps the same expiry time however often the mailbox is opened, so it names the mail
function Logic.mailKey(subject, money, daysLeft, now)
    return ("%s|%d|%d"):format(subject or "", money or 0, math.floor((now + (daysLeft or 0) * 86400) / 60 + 0.5))
end

function Logic.seenMail(seen, key)
    if seen[key] then return true end
    local s, m, e = key:match("^(.*)|(%d+)|(%d+)$")
    e = tonumber(e)
    for d = -1, 1, 2 do
        if seen[("%s|%s|%d"):format(s, m, e + d)] then return true end
    end
    return false
end

function Logic.median(v)
    table.sort(v)
    local n = #v
    if n == 0 then return nil end
    if n % 2 == 1 then return v[(n + 1) / 2] end
    return math.floor((v[n / 2] + v[n / 2 + 1]) / 2)
end

-- one row per item: posted, sold and expired counts and the low, median and high gold per item.
-- vendorFor(name) is the vendor price per item or nil; mode "gain" subtracts it from what was received.
function Logic.auctionStats(log, vendorFor, mode)
    local by, order = {}, {}
    for _, r in ipairs(log) do
        local s = by[r.name]
        if not s then
            s = { name = r.name, posted = 0, sold = 0, expired = 0, values = {} }
            by[r.name] = s
            order[#order + 1] = s
        end
        s.itemID = s.itemID or r.itemID
        if r.kind == "posted" then s.posted = s.posted + 1
        elseif r.kind == "expired" then s.expired = s.expired + 1
        elseif r.kind == "sold" then
            s.sold = s.sold + 1
            local each = (r.received or 0) / math.max(1, r.count or 1)
            if mode == "gain" then
                local v = vendorFor and vendorFor(r.name, r.itemID)
                each = v and (each - v) or nil
            end
            if each then s.values[#s.values + 1] = math.floor(each) end
        end
    end
    for _, s in ipairs(order) do
        local v = s.values
        s.low, s.high, s.median = nil, nil, Logic.median(v)
        for _, x in ipairs(v) do
            if not s.low or x < s.low then s.low = x end
            if not s.high or x > s.high then s.high = x end
        end
    end
    table.sort(order, function(a, b)
        local at, bt = a.posted + a.sold + a.expired, b.posted + b.sold + b.expired
        if at ~= bt then return at > bt end
        return a.name < b.name
    end)
    return order, by
end

function Logic.explain(e, db, ageSecs)
    local o, lines = db.opts, {}
    local rec = Logic.recommend(e, db, ageSecs)
    local byRecord = rec == "vendor" and Logic.recommend(e, db, ageSecs, true) == "auction"
    if rec == "" then
        lines[1] = "Soulbound items cannot be sold on the AH."
    elseif rec == "scan" then
        lines[1] = (e.ahUnit and e.ahUnit > 0) and "The AH price is old. Scan the AH to refresh it." or "Auctionator has no price for this item yet. Scan the AH to get one."
    else
        local p = Logic.profitEa(e, o)
        local cut = o.cutOn and " after the 5% cut" or ""
        if byRecord then
            lines[1] = "Vendor is the safer choice. This item has not sold often enough at the auction house to beat the vendor."
        elseif rec == "vendor" then
            lines[1] = ("Vendor is better. The AH pays %s more each%s, which is under your limit."):format(Logic.plainMoney(math.max(0, math.floor(p))), cut)
            local need = Logic.needPct(e, o)
            if need then lines[2] = ("It would have to sell %d%% of the time to beat the vendor."):format(need) end
        elseif e.vendorUnit == 0 then
            lines[1] = ("The vendor will not buy this. The AH pays %s each."):format(Logic.plainMoney(math.floor(Logic.netAH(Logic.unitPrice(e), o))))
        else
            lines[1] = ("Auction is better. The AH pays %s more each than the vendor%s."):format(Logic.plainMoney(math.floor(p)), cut)
        end
    end
    return lines
end
