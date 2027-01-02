local _, ns = ...
local Icons = ns.Icons

local P = {}
ns.SendPlan = P

P.PER_MAIL = 12
P.POSTAGE = 30
P.NEEDS = "Needs A Person"

local SSD = SignedSealedDelivered.API

P.letters = {}

function P.keyOf(name, forPost)
    if not name then
        return "needs"
    end
    return (forPost and "post:" or "") .. SSD.NameKey(name)
end

function P.itemName(row)
    return row.name or (row.link and row.link:match("%[(.-)%]")) or "?"
end

function P.stacksOf(it)
    return #ns.mailPlan(it.row, it.give)
end

function P.mailsOf(it)
    return math.max(1, math.ceil(P.stacksOf(it) / P.PER_MAIL))
end

local function blank(g)
    return {
        key = P.keyOf(g.name, g.forPost),
        name = g.name or false,
        forPost = g.forPost or false,
        own = g.name and ns.isOwnCharacter(g.name) or false,
        items = {},
        stacks = 0,
        count = 0,
        mails = 0,
    }
end

local function addItems(p, g)
    for _, it in ipairs(g.items) do
        if it.give > 0 then
            p.items[#p.items + 1] = it
            p.stacks = p.stacks + P.stacksOf(it)
            p.count = p.count + it.give
            p.mails = p.mails + P.mailsOf(it)
        end
    end
end

function P.people(groups, extra)
    local out, byKey = {}, {}
    local function into(g, keepEmpty)
        local key = P.keyOf(g.name, g.forPost)
        local p = byKey[key] or blank(g)
        addItems(p, g)
        if not byKey[key] and (keepEmpty or #p.items > 0) then
            byKey[key] = p
            out[#out + 1] = p
        end
    end
    for _, g in ipairs(extra or {}) do
        into(g, true)
    end
    for _, g in ipairs(groups or {}) do
        into(g, false)
    end
    local needs = byKey.needs
    for i = #out, 1, -1 do
        if out[i] == needs then
            table.remove(out, i)
        end
    end
    return out, needs
end

function P.letter(p)
    local l = P.letters[p.key]
    if not l then
        l = { mode = "none", gold = 0, body = "", prices = {} }
        P.letters[p.key] = l
    end
    l.subject = l.subject or P.subject(p)
    return l
end

function P.subject(p)
    local first = p.items[1]
    if not first then
        return "Going for a Song"
    end
    local name = P.itemName(first.row) .. " (" .. first.give .. ")"
    return #p.items == 1 and name or (name .. " and " .. (#p.items - 1) .. " more")
end

function P.price(it, l)
    local set = l and l.prices[it.row.itemID]
    if set then
        return set
    end
    local unit = ns.marketPrice and ns.marketPrice(it.row.link, it.row.itemID)
    return math.floor((unit or 0) * it.give)
end

function P.mailCount(p, l)
    if l.mode == "cod" then
        return p.mails
    end
    return math.max(p.mails, (l.mode == "gold" and l.gold > 0) and 1 or 0)
end

function P.line(p)
    local l = P.letter(p)
    local n = P.mailCount(p, l)
    local mails = n .. (n == 1 and " mail" or " mails")
    if l.mode == "cod" then
        local asks = 0
        for _, it in ipairs(p.items) do
            asks = asks + P.price(it, l)
        end
        return mails .. ", Cash on Delivery " .. Icons.coins(asks)
    end
    if l.mode == "gold" and l.gold > 0 then
        return mails .. ", " .. Icons.coins(l.gold)
    end
    return mails
end

function P.totals(people)
    local t = { mails = 0, people = 0, count = 0, stacks = 0, gold = 0 }
    for _, p in ipairs(people) do
        local l = P.letter(p)
        t.mails = t.mails + P.mailCount(p, l)
        t.people = t.people + 1
        t.count, t.stacks = t.count + p.count, t.stacks + p.stacks
        t.gold = t.gold + (l.mode == "gold" and l.gold or 0)
    end
    t.postage = t.stacks * P.POSTAGE + (t.mails - math.min(t.mails, t.stacks)) * P.POSTAGE
    return t
end

function P.headLine(t)
    return t.mails
        .. (t.mails == 1 and " mail to " or " mails to ")
        .. t.people
        .. (t.people == 1 and " person" or " people")
end

function P.subLine(t)
    local what = t.count .. (t.count == 1 and " item" or " items")
    if t.gold > 0 then
        what = what .. " and " .. Icons.coins(t.gold)
    end
    return what .. ". Postage " .. Icons.coins(t.postage) .. "."
end

local function chunks(it, l, cod)
    local plan = ns.mailPlan(it.row, it.give)
    if #plan <= P.PER_MAIL then
        return { { it = it, give = it.give, cod = cod and P.price(it, l) or 0 } }
    end
    local out, price = {}, cod and P.price(it, l) or 0
    for first = 1, #plan, P.PER_MAIL do
        local give = 0
        for i = first, math.min(#plan, first + P.PER_MAIL - 1) do
            give = give + plan[i].take
        end
        out[#out + 1] = { it = it, give = give, cod = math.floor(price * give / it.give) }
    end
    return out
end

function P.jobs(p, onlyEvery)
    local l, out = P.letter(p), {}
    local cod = l.mode == "cod" and not p.own
    for _, it in ipairs(p.items) do
        if not onlyEvery or P.everyVisit(p, it) then
            for _, c in ipairs(chunks(it, l, cod)) do
                out[#out + 1] = { person = p, it = it, give = c.give, cod = c.cod, money = 0 }
            end
        end
    end
    if l.mode == "gold" and l.gold > 0 then
        if out[1] then
            out[1].money = l.gold
        else
            out[1] = { person = p, money = l.gold, cod = 0 }
        end
    end
    return out
end

function P.everyVisit(p, it)
    for _, r in ipairs(ns.Logic.mailRecipients(ns.db(), it.row.itemID)) do
        if ns.Logic.sameName(r.name, p.name) then
            return not r.once
        end
    end
    return false
end
