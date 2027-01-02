local _, ns = ...
local Logic = ns.Logic

local UNIT_SECONDS = { hours = 3600, days = 86400, weeks = 604800, months = 2592000 }

Logic.UNIT_SECONDS = UNIT_SECONDS

function Logic.addSold(db, rec)
    db.sold[#db.sold + 1] = rec
end

function Logic.addBought(db, rec)
    db.bought = db.bought or {}
    db.bought[#db.bought + 1] = rec
end

function Logic.pruneSold(db, now)
    local o = db.opts
    if o.keepForever then
        return 0
    end
    local limit = (o.keepNum or 30) * (UNIT_SECONDS[o.keepUnit] or 86400)
    local removed = 0
    for _, key in ipairs({ "sold", "bought" }) do
        local kept = {}
        for _, r in ipairs(db[key] or {}) do
            if now - r.t <= limit then
                kept[#kept + 1] = r
            else
                removed = removed + 1
            end
        end
        db[key] = kept
    end
    return removed
end

function Logic.newBuybacks(old, new)
    local left = {}
    for _, o in ipairs(old or {}) do
        local k = tostring(o.itemID) .. ":" .. tostring(o.qty)
        left[k] = (left[k] or 0) + 1
    end
    local out = {}
    for _, n in ipairs(new or {}) do
        local k = tostring(n.itemID) .. ":" .. tostring(n.qty)
        if (left[k] or 0) > 0 then
            left[k] = left[k] - 1
        else
            out[#out + 1] = n
        end
    end
    return out
end

function Logic.findOwnSale(db, itemID, qty, now)
    for i = #db.sold, 1, -1 do
        local r = db.sold[i]
        if now - r.t > 10 then
            return nil
        end
        if r.itemID == itemID and r.count == qty and not r.claimed then
            return r
        end
    end
end

Logic.WHISPER_SECS = 60

function Logic.linkTarget(at)
    if at.raid then
        return "RAID"
    end
    if at.instance then
        return "INSTANCE_CHAT"
    end
    if at.party then
        return "PARTY"
    end
    local w = at.whisper
    if w and w.name and at.now - w.t <= Logic.WHISPER_SECS then
        return "WHISPER", w.name
    end
    if at.trade then
        return "CHANNEL", at.trade
    end
    return "SAY"
end

function Logic.setKeep(db, itemID, n)
    n = tonumber(n)
    db.keep[itemID] = n and n >= 1 and math.floor(n) or nil
end

function Logic.overridden(db, itemID, act)
    local o = db.override
    return act ~= nil and o ~= nil and o[itemID] == act
end

function Logic.dropOverrides(db, act)
    for id, a in pairs(db.override or {}) do
        if a == act then
            db.override[id] = nil
        end
    end
end

function Logic.setOverride(db, itemID, act)
    if not db.override then
        db.override = {}
    end
    db.override[itemID] = act
end

function Logic.partProtect(db, itemID, act)
    if Logic.overridden(db, itemID, act) then
        return nil
    end
    if db.ignore and db.ignore[itemID] ~= nil then
        return nil
    end
    return db.keep and db.keep[itemID] or nil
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

Logic.QUEUE_ACTIONS = { "auction", "vendor", "mail", "bank" }

function Logic.grayItem(db, e)
    return db.opts.grayOn
        and e.category == "junk"
        and (e.vendorUnit or 0) > 0
        and not e.inSet
        and not db.ignore[e.itemID]
end

function Logic.graySells(db, e)
    return Logic.grayItem(db, e) and not db.auto[e.itemID] and db.queue[e.itemID] == nil and not db.noGray[e.itemID]
end

function Logic.queueOf(db, itemID, e)
    if db.auto[itemID] then
        return "vendor", true
    end
    local q = db.queue[itemID]
    if q == nil then
        if e and Logic.graySells(db, e) then
            return "vendor", true
        end
        return nil
    end
    if q == "vendor" then
        return "vendor", false
    end
    if q == "once" or q == true then
        return "auction", false
    end
    if q == "always" then
        return "auction", true
    end
    local act, rest = tostring(q):match("^(%a+)(.*)$")
    return act, rest == ":always"
end

local ACT_NAME = { vendor = "Vendor", auction = "Auction", mail = "Mail", bank = "Bank" }

function Logic.tags(db, e)
    local id, out = e.itemID, {}
    if db.ignore[id] ~= nil then
        out[#out + 1] = "Protected"
    elseif db.keep and (db.keep[id] or 0) > 0 then
        out[#out + 1] = "Keep " .. db.keep[id]
    end
    if db.auto[id] then
        out[#out + 1] = "Auto-Sell"
    else
        local act, always = Logic.queueOf(db, id, e)
        if act then
            out[#out + 1] = (ACT_NAME[act] or act) .. (always and " always" or " once")
        end
    end
    if db.override and db.override[id] then
        out[#out + 1] = "Pass"
    end
    return out
end

function Logic.mailAlways(db, itemID)
    local act, always = Logic.queueOf(db, itemID)
    return act == "mail" and always == true
end

local function parkQueue(db, itemID, saved)
    if db.auto[itemID] then
        saved.auto = db.auto[itemID]
    end
    if db.queue[itemID] ~= nil and Logic.queueOf(db, itemID) ~= "bank" then
        saved.queue = db.queue[itemID]
    end
    if Logic.queueOf(db, itemID) ~= "bank" then
        Logic.setQueue(db, itemID, nil)
    end
    db.auto[itemID] = nil
end

local function parkAmounts(db, itemID, saved)
    local amt = db.queueAmt[itemID]
    if not amt then
        return
    end
    for k, v in pairs(amt) do
        if k ~= "bank" then
            saved.queueAmt = saved.queueAmt or {}
            saved.queueAmt[k] = v
        end
    end
    local bank = amt.bank
    db.queueAmt[itemID] = bank and { bank = bank } or nil
end

function Logic.unqueueRisky(db, itemID)
    if db.override then
        db.override[itemID] = nil
    end
    db.parked = db.parked or {}
    local saved = db.parked[itemID] or {}
    parkQueue(db, itemID, saved)
    parkAmounts(db, itemID, saved)
    db.parked[itemID] = next(saved) and saved or nil
end

function Logic.unpark(db, itemID)
    local saved = db.parked and db.parked[itemID]
    if not saved then
        return
    end
    db.parked[itemID] = nil
    if saved.queue ~= nil and db.queue[itemID] == nil then
        db.queue[itemID] = saved.queue
    end
    if saved.auto and db.queue[itemID] == nil then
        db.auto[itemID] = saved.auto
    end
    if saved.queueAmt then
        local amt = db.queueAmt[itemID] or {}
        for k, v in pairs(saved.queueAmt) do
            if amt[k] == nil then
                amt[k] = v
            end
        end
        db.queueAmt[itemID] = amt
    end
end

function Logic.setQueue(db, itemID, act, always)
    db.queue[itemID], db.auto[itemID] = nil, nil
    if db.override and db.override[itemID] and db.override[itemID] ~= act then
        db.override[itemID] = nil
    end
    if not act then
        return
    end
    if act == "vendor" then
        if always then
            db.auto[itemID] = true
        else
            db.queue[itemID] = "vendor"
        end
    elseif act == "auction" then
        db.queue[itemID] = always and "always" or "once"
    else
        db.queue[itemID] = always and (act .. ":always") or act
    end
end

function Logic.cycleQueue(db, itemID, act, button, e)
    local cur, always = Logic.queueOf(db, itemID, e)
    local want = button == "RightButton"
    local grayRepeat = e and act == "vendor" and want and Logic.grayItem(db, e)
    if cur == act and always == want then
        Logic.setQueue(db, itemID, nil)
        if grayRepeat then
            db.noGray[itemID] = true
        end
    elseif grayRepeat then
        Logic.setQueue(db, itemID, nil)
        db.noGray[itemID] = nil
    else
        Logic.setQueue(db, itemID, act, want)
    end
end

function Logic.dropLosers(db, entries, opts)
    local out = {}
    for _, e in ipairs(entries) do
        local amt = db.queueAmt and db.queueAmt[e.itemID]
        local queued = Logic.queueOf(db, e.itemID) == "auction" or (amt and amt.auction)
        local p = queued and not e.bound and not e.handPriced and e.vendorUnit and Logic.profitEa(e, opts)
        if p and p < 0 then
            if Logic.queueOf(db, e.itemID) == "auction" then
                Logic.setQueue(db, e.itemID, nil)
            end
            if amt then
                amt.auction = nil
                if next(amt) == nil then
                    db.queueAmt[e.itemID] = nil
                end
            end
            out[#out + 1] = e.name or ("item " .. e.itemID)
        end
    end
    return out
end
