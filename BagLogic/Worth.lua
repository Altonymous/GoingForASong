local _, ns = ...
local BagLogic = ns.BagLogic

function BagLogic.stackKey(e)
    return e.link or e.itemID
end

local REC_RANK = { auction = 1, vendor = 2, scan = 3 }

local function recRank(e)
    local r = ns.recommendation and not e.bound and ns.recommendation(e)
    return REC_RANK[r] or 4
end

BagLogic.recRank = recRank

function BagLogic.gearLevel(e)
    if (e.classID == 2 or e.classID == 4) and (e.ilvl or 0) > 0 then
        return e.ilvl
    end
end

local QUEST_CLASS = 12

local function notForSale(e, protected)
    if protected then
        return "protected"
    end
    if e.classID == QUEST_CLASS then
        return "quest"
    end
    if e.inSet then
        return "in a set"
    end
end

function BagLogic.worth(e, opts, protected)
    local why = notForSale(e, protected)
    if why then
        return nil, why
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
