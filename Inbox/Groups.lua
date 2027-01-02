local _, ns = ...
local Icons = ns.Icons

local G = {}
ns.InboxLogic = G

G.GROUPS = {
    { "sold", "Sold" },
    { "unsold", "Did not sell" },
    { "bought", "Bought and outbid" },
    { "own", "From your characters" },
    { "player", "From players" },
    { "cod", "Cash on Delivery" },
    { "game", "From the game" },
}
G.EXPIRING = 86400

local AUCTION_GROUP = { sold = "sold", expired = "unsold", cancelled = "unsold", won = "bought", outbid = "bought" }

function G.groupOf(m)
    if (m.codCopper or 0) > 0 or m.kind == "cod" then
        return "cod"
    end
    if m.auction and m.auction.kind then
        return AUCTION_GROUP[m.auction.kind] or "game"
    end
    if m.kind == "own" or m.kind == "game" then
        return m.kind
    end
    return "player"
end

function G.moneyLeft(m)
    return m.moneyLeftCopper or m.moneyCopper or 0
end

function G.itemsLeft(m)
    local n = 0
    for _, a in pairs(m.attachments or {}) do
        if not a.takenAt then
            n = n + 1
        end
    end
    return n
end

function G.hasLeft(m)
    return G.moneyLeft(m) > 0 or G.itemsLeft(m) > 0
end

function G.why(m)
    local k = m.auction and m.auction.kind
    return k == "cancelled" and "Cancelled" or "Expired"
end

local function samePost(p, a)
    local ended = p.outcome == "expired" or p.outcome == "cancelled"
    return ended and p.itemName == a.itemName and (p.quantity or 1) == (a.quantity or 1)
end

function G.deposit(m)
    local api = GoingRate and GoingRate.API
    local a = m.auction
    if not (api and api.GetPosts and a and a.itemName) then
        return nil
    end
    local seen = m.firstSeenAt or time()
    local best, gap = nil, math.huge
    for _, p in ipairs(api.GetPosts(nil, seen - 7 * 86400) or {}) do
        local d = math.abs((p.endedAt or 0) - seen)
        if samePost(p, a) and d < gap then
            best, gap = p, d
        end
    end
    return best and best.deposit or nil
end

local function itemText(n)
    return n .. (n == 1 and " item" or " items")
end

local function summaryOf(key, g)
    if key == "sold" then
        return Icons.gain(g.money)
    elseif key == "unsold" then
        local lost = Icons.cost(g.deposit)
        return g.items
            .. (g.items == 1 and " stack back, " or " stacks back, ")
            .. (g.unknown and ("at least " .. lost) or lost)
    elseif key == "bought" then
        return itemText(g.items) .. (g.money > 0 and (", " .. Icons.coins(g.money) .. " back") or "")
    elseif key == "own" then
        return "moved " .. Icons.coins(g.money) .. ", " .. itemText(g.items)
    elseif key == "player" then
        return g.letters .. (g.letters == 1 and " letter, " or " letters, ") .. itemText(g.items)
    elseif key == "cod" then
        return ""
    end
    return itemText(g.items)
end

local function addTo(g, m, key)
    g.mails[#g.mails + 1] = m
    g.money = g.money + G.moneyLeft(m)
    g.items = g.items + G.itemsLeft(m)
    g.cod = g.cod + (m.codCopper or 0)
    if key == "player" and G.itemsLeft(m) == 0 and G.moneyLeft(m) == 0 then
        g.letters = g.letters + 1
    end
    if key == "unsold" then
        local d = G.deposit(m)
        g.deposit = g.deposit + (d or 0)
        g.unknown = g.unknown or d == nil
    end
end

function G.groups(mails, keep)
    local by, out = {}, {}
    for _, m in ipairs(mails) do
        if not keep or keep(m) then
            local key = G.groupOf(m)
            by[key] = by[key] or { mails = {}, money = 0, items = 0, cod = 0, letters = 0, deposit = 0 }
            addTo(by[key], m, key)
        end
    end
    for _, def in ipairs(G.GROUPS) do
        local g = by[def[1]]
        if g then
            g.key, g.name = def[1], def[2]
            g.summary = summaryOf(def[1], g)
            out[#out + 1] = g
        end
    end
    return out
end

function G.totals(mails, now)
    local t = { money = 0, items = 0, mails = 0, expiring = 0, soon = 0, soonest = nil, cod = 0 }
    t.earned, t.returned, t.returnedItems, t.moved, t.movedItems = 0, 0, 0, 0, 0
    for _, m in ipairs(mails) do
        local key, money, items = G.groupOf(m), G.moneyLeft(m), G.itemsLeft(m)
        t.mails = t.mails + 1
        if key == "cod" then
            t.cod = t.cod + 1
        else
            t.money, t.items = t.money + money, t.items + items
        end
        if key == "sold" then
            t.earned = t.earned + money
        elseif key == "unsold" or key == "bought" then
            t.returned, t.returnedItems = t.returned + money, t.returnedItems + items
        elseif key == "own" then
            t.moved, t.movedItems = t.moved + money, t.movedItems + items
        end
        local left = (m.expiresAt or math.huge) - now
        t.soonest = math.min(t.soonest or math.huge, left)
        t.expiring = t.expiring + (left < G.EXPIRING and 1 or 0)
        t.soon = t.soon + (left < 3 * 86400 and 1 or 0)
    end
    return t
end

function G.waitingLine(t)
    local parts = {}
    if t.money > 0 then
        parts[#parts + 1] = Icons.coins(t.money)
    end
    if t.items > 0 then
        parts[#parts + 1] = itemText(t.items)
    end
    return table.concat(parts, " and ") .. " waiting"
end

function G.mailsLine(t)
    local line = t.mails .. (t.mails == 1 and " mail." or " mails.")
    if t.soon > 0 then
        local days = math.max(0, math.floor(t.soonest / 86400))
        local when = t.soonest < G.EXPIRING and "today" or ("in " .. days .. (days == 1 and " day" or " days"))
        local warn = t.soon == 1 and ("1 expires " .. when .. ".")
            or (t.soon .. " expire soon, the first " .. (when == "today" and "today" or when) .. ".")
        line = line .. " " .. (t.soonest < G.EXPIRING and ("|cffe06060" .. warn .. "|r") or warn)
    end
    return line
end

function G.itemName(a)
    return a and a.itemLink and a.itemLink:match("%[(.-)%]") or nil
end

function G.matches(m, query)
    if query == "" then
        return true
    end
    local q = query:lower()
    local a = m.auction
    if a and a.itemName and a.itemName:lower():find(q, 1, true) then
        return true
    end
    for _, att in pairs(m.attachments or {}) do
        if not att.takenAt then
            local name = G.itemName(att) or ""
            local class = att.itemId and select(6, C_Item.GetItemInfo(att.itemId)) or ""
            if name:lower():find(q, 1, true) or tostring(class):lower():find(q, 1, true) then
                return true
            end
        end
    end
    return false
end
