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
    return { mailLog = {}, auctionLog = {}, auctionSeen = {}, known = {} }
end

function Logic.fillRule(r)
    for k, v in pairs(Logic.ruleDefaults()) do
        if r[k] == nil then r[k] = v end
    end
    return r
end

function Logic.profileDefaults()
    return {
        ignore = {}, auto = {}, queue = {}, noAsk = {}, collapsed = {}, lastTab = "sell", sold = {},
        opts = {
            grayOn = true, autoOnOpen = true,
            keepForever = true, keepNum = 30, keepUnit = "days",
            limitMode = "percent", limitPercent = 20, limitCopper = 200,
            basis = "item", cutOn = true, safety = false, staleOn = true, staleNum = 3, staleUnit = "days",
            warnSet = true, warnBound = true, warnQualityOn = true, warnQuality = 3, warnBoE = false,
            warnValueOn = true, warnValueCopper = 50000,
            openOn = "sell", groupBy = "eui", hideEmpty = true, soldGroupBy = "eui", soldHideEmpty = true, mailGroupBy = "eui", mailHideEmpty = true, auctionGroupBy = "eui", auctionHideEmpty = true,
            mailOffer = true, postOffer = true, mailTo = "", mailAsk = true,
            postSource = "auctionator", postRule = "undercut", postUndercutNum = 1, postUndercutUnit = "copper", postHours = 8,
            mailHistForever = true, mailHistNum = 90, mailHistUnit = "days",
            auctionHistForever = true, auctionHistNum = 90, auctionHistUnit = "days", auctionProfit = "received",
            windowScale = 1,
            colTags = true, colVendor = true, colAH = true, colProfit = true, colRec = true,
        },
    }
end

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
    p.opts.keys = p.opts.keys or { ignore = "BUTTON3" }
    if p.opts.openOn == "sold" or p.opts.openOn == "mail" or p.opts.openOn == "auction" then p.opts.openOn = "history" end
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
    if p.opts.warnQualityOn == nil and p.opts.warnQuality ~= nil then
        p.opts.warnQualityOn = p.opts.warnQuality > 0
        if p.opts.warnQuality == 0 then p.opts.warnQuality = 3 end
    end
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

Logic.CLICK_ACTIONS = {
    { value = "menu", label = "Open the menu", tip = "open the menu" },
    { value = "queue", label = "Queue", tip = "queue it for your next vendor, mailbox or auction house visit" },
    { value = "main", label = "Game Default", tip = "act right away at a vendor, mailbox or auction house, or queue it anywhere else" },
    { value = "sell", label = "Sell to vendor, Once", tip = "sell to the vendor once" },
    { value = "auto", label = "Sell to vendor, Always", tip = "sell to the vendor every visit" },
    { value = "auction", label = "Auction, Once", tip = "queue it for the auction house once" },
    { value = "auctionalways", label = "Auction, Always", tip = "queue it for the auction house every visit" },
    { value = "ignore", label = "Ignore Item", tip = "ignore the item" },
    { value = "none", label = "Do nothing", tip = nil },
}

-- The keys and extra mouse buttons the gamer can give to an action. They work over an item in this window only, so
-- no game key binding is touched.
Logic.KEY_ACTIONS = {
    { id = "ignore", label = "Ignore Item", action = "ignore" },
    { id = "sellonce", label = "Sell to vendor, Once", action = "sell", rule = "once" },
    { id = "sellalways", label = "Sell to vendor, Always", action = "sell", rule = "always" },
    { id = "auctiononce", label = "Auction, Once", action = "auction", rule = "once" },
    { id = "auctionalways", label = "Auction, Always", action = "auction", rule = "always" },
}

local MOUSE_KEYS = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }

function Logic.keyAction(opts, key)
    if not key or key == "" then return nil end
    for _, a in ipairs(Logic.KEY_ACTIONS) do
        if opts.keys and opts.keys[a.id] == key then return a.action, a.rule end
    end
end

function Logic.clickAction(opts, button)
    if button == "RightButton" then return "menu" end
    if button == "LeftButton" then return "main" end
    local action, rule = Logic.keyAction(opts, MOUSE_KEYS[button])
    return action or "none", rule
end

local MOUSE_NAMES = { BUTTON3 = "Middle Mouse", BUTTON4 = "Mouse Button 4", BUTTON5 = "Mouse Button 5" }

function Logic.keyName(key)
    if not key or key == "" then return "Not bound" end
    local mods, rest = {}, key
    while true do
        local m, tail = rest:match("^(%u+)%-(.+)$")
        if not (m == "SHIFT" or m == "CTRL" or m == "ALT") then break end
        mods[#mods + 1] = m:sub(1, 1) .. m:sub(2):lower()
        rest = tail
    end
    local name = MOUSE_NAMES[rest] or (#rest == 1 and rest or rest:sub(1, 1) .. rest:sub(2):lower())
    mods[#mods + 1] = name
    return table.concat(mods, "-")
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

function Logic.profitEa(e, opts)
    if not e.ahUnit then return nil end
    local p = Logic.netAH(e.ahUnit, opts) - e.vendorUnit
    if opts.safety then p = p - Logic.depositEa(e.vendorUnit) end
    return p
end

-- share of listings that must sell for the AH to beat the vendor
function Logic.needPct(e, opts)
    if not e.ahUnit then return nil end
    local p = Logic.netAH(e.ahUnit, opts) - e.vendorUnit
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

-- ageSecs: how long ago Auctionator saw this item's price (nil when unknown)
function Logic.recommend(e, db, ageSecs)
    local o = db.opts
    if e.bound then return "" end
    if not (e.ahUnit and e.ahUnit > 0) then return "scan" end
    if o.staleOn and ageSecs and ageSecs > Logic.staleSeconds(o) then return "scan" end
    if e.vendorUnit == 0 then return "auction" end
    local profit = Logic.profitEa(e, o)
    local belowLimit
    if o.limitMode == "percent" then
        belowLimit = profit < e.vendorUnit * (o.limitPercent or 0) / 100
    else
        local scale = (o.basis == "stack") and (e.count or 1) or 1
        belowLimit = profit * scale < (o.limitCopper or 0)
    end
    return belowLimit and "vendor" or "auction"
end

-- Rows keep the places they had, so a sale never moves the rows below it. Sold stacks stay as gone rows; a new stack joins the other stacks of its item, or goes last.
function Logic.keepLayout(old, fresh)
    if not old then return fresh end
    local function key(e) return ("%s:%s:%s"):format(e.bag or "", e.slot or "", e.itemID) end
    local byKey = {}
    for _, e in ipairs(fresh) do byKey[key(e)] = e end
    local out, unmatched = {}, {}
    for i, o in ipairs(old) do
        local cur = byKey[key(o)]
        if cur then
            out[i] = cur
            byKey[key(o)] = nil
        else
            unmatched[#unmatched + 1] = i
        end
    end
    local left = {}
    for _, e in ipairs(fresh) do
        if byKey[key(e)] then left[#left + 1] = e end
    end
    -- a stack moved to another slot takes over its old row instead of leaving a gone row behind
    for _, wantCount in ipairs({ true, false }) do
        for _, i in ipairs(unmatched) do
            if not out[i] then
                for j, e in ipairs(left) do
                    if e.itemID == old[i].itemID and (not wantCount or e.count == old[i].count) then
                        out[i] = e
                        table.remove(left, j)
                        break
                    end
                end
            end
        end
    end
    local merged = {}
    for i, o in ipairs(old) do
        if not out[i] then o.gone = true end
        merged[#merged + 1] = out[i] or o
    end
    for _, e in ipairs(left) do
        local at
        for i = #merged, 1, -1 do
            if merged[i].itemID == e.itemID then at = i + 1 break end
        end
        table.insert(merged, at or (#merged + 1), e)
    end
    return merged
end

function Logic.sellList(entries, db, withGone)
    local out = {}
    for _, e in ipairs(entries) do
        if not db.ignore[e.itemID] and (withGone or not e.gone) then out[#out + 1] = e end
    end
    return out
end

function Logic.autoTargets(entries, db)
    local out = {}
    for _, e in ipairs(entries) do
        if db.auto[e.itemID] and not e.inSet and not e.gone and e.vendorUnit > 0 then out[#out + 1] = { e = e, how = "Auto" } end
    end
    for _, e in ipairs(entries) do
        if db.queue[e.itemID] == "vendor" and not e.inSet and not e.gone and e.vendorUnit > 0 and not db.auto[e.itemID] then
            out[#out + 1] = { e = e, how = "Queue" }
        end
    end
    if db.opts.grayOn then
        for _, e in ipairs(entries) do
            if e.quality == 0 and e.vendorUnit > 0 and not e.gone and not e.inSet and not db.ignore[e.itemID] and not db.auto[e.itemID] then
                out[#out + 1] = { e = e, how = "Gray" }
            end
        end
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

local QUALITY_NAMES = { [0] = "Poor", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Artifact" }
Logic.QUALITY_NAMES = QUALITY_NAMES

-- warnings that still need asking about, after the per-item "do not ask again"
function Logic.warnings(e, db)
    local o, out = db.opts, {}
    if e.bound and e.unusable then return out end
    if o.warnSet and e.inSet then
        out[#out + 1] = { key = "set:" .. tostring(e.setNames or ""), kind = "set",
            text = e.setNames and e.setNames ~= "" and ("This item is in your equipment set: " .. e.setNames .. ".") or "This item is in one of your equipment sets." }
    end
    if o.warnBound and e.bound then
        out[#out + 1] = { key = "bound", kind = "bound", text = "This item is soulbound. You can buy it back only until the buyback list moves on." }
    end
    if o.warnQualityOn and (e.quality or 0) >= (o.warnQuality or 3) then
        out[#out + 1] = { key = "quality", kind = "quality", text = "This item is " .. QUALITY_NAMES[e.quality] .. " quality." }
    end
    if o.warnBoE and e.boe then
        out[#out + 1] = { key = "boe", kind = "boe", text = "This item is bind on equip. It can still be traded or sold on the AH." }
    end
    if o.warnValueOn and e.vendorUnit * e.count > (o.warnValueCopper or 0) then
        out[#out + 1] = { key = "value", kind = "value", text = "This stack sells to the vendor for " .. Logic.plainMoney(e.vendorUnit * e.count) .. "." }
    end
    local accepted = db.noAsk[e.itemID]
    if accepted then
        local left = {}
        for _, w in ipairs(out) do
            if not accepted[w.key] then left[#left + 1] = w end
        end
        out = left
    end
    return out
end

function Logic.acknowledge(db, itemID, warnings)
    local rec = db.noAsk[itemID] or {}
    for _, w in ipairs(warnings) do rec[w.key] = true end
    db.noAsk[itemID] = rec
end

-- items to show under a category header. categories: ordered list of names or nil
function Logic.groupByCategory(entries, categories, hideEmpty)
    local byName, order = {}, {}
    if categories then
        for i, name in ipairs(categories) do
            byName[name] = { name = name, order = i, items = {} }
            order[#order + 1] = byName[name]
        end
    end
    for _, e in ipairs(entries) do
        local name = e.category or "Other"
        local g = byName[name]
        if not g then
            g = { name = name, order = e.categoryOrder or 999, items = {} }
            byName[name] = g
            order[#order + 1] = g
        end
        g.items[#g.items + 1] = e
    end
    table.sort(order, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.name < b.name
    end)
    if hideEmpty then
        local kept = {}
        for _, g in ipairs(order) do
            if #g.items > 0 then kept[#kept + 1] = g end
        end
        order = kept
    end
    return order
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
                category = r.category, categoryOrder = r.categoryOrder, sales = 0, count = 0, total = 0, back = 0, last = r.t }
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
function Logic.markBuyback(db, itemID, qty, now)
    for i = #db.sold, 1, -1 do
        local r = db.sold[i]
        if r.itemID == itemID and not r.back and (qty == nil or r.count == qty) then
            r.back = now
            return r
        end
    end
end

-- The items the gamer queued for the Auction event. "once" leaves the queue after one mail or post; "always" stays.
function Logic.auctionItems(entries, db)
    local out = {}
    for _, e in ipairs(entries) do
        local q = db.queue and db.queue[e.itemID]
        if not e.gone and not e.bound and q and q ~= "vendor" then out[#out + 1] = e end
    end
    return out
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

local function median(v)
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
        s.low, s.high, s.median = nil, nil, median(v)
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

function Logic.explain(e, db, ageSecs, stats)
    local o, lines = db.opts, {}
    local rec = Logic.recommend(e, db, ageSecs)
    if rec == "" then
        lines[1] = "Soulbound items cannot be sold on the AH."
    elseif rec == "scan" then
        lines[1] = (e.ahUnit and e.ahUnit > 0) and "The AH price is old. Scan the AH to refresh it." or "Auctionator has no price for this item yet. Scan the AH to get one."
    else
        local p = Logic.profitEa(e, o)
        local cut = o.cutOn and " after the 5% cut" or ""
        if rec == "vendor" then
            lines[1] = ("Vendor is better. The AH pays %s more each%s, which is under your limit."):format(Logic.plainMoney(math.max(0, math.floor(p))), cut)
            local need = Logic.needPct(e, o)
            if need then lines[2] = ("It would have to sell %d%% of the time to beat the vendor."):format(need) end
        elseif e.vendorUnit == 0 then
            lines[1] = ("The vendor will not buy this. The AH pays %s each."):format(Logic.plainMoney(math.floor(Logic.netAH(e.ahUnit, o))))
        else
            lines[1] = ("Auction is better. The AH pays %s more each than the vendor%s."):format(Logic.plainMoney(math.floor(p)), cut)
        end
    end
    if stats and (stats.sold + stats.expired) > 0 then
        lines[#lines + 1] = ("Your own sales of this: %d sold, %d expired."):format(stats.sold, stats.expired)
    end
    return lines
end
