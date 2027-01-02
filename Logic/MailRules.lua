local _, ns = ...
local Logic = ns.Logic

local function sameName(a, b)
    return SignedSealedDelivered.API.SameName(a, b)
end

Logic.sameName = sameName

function Logic.mailRecipients(db, itemID)
    return db.mailFor and db.mailFor[itemID] or {}
end

function Logic.addMailRecipient(db, itemID, name, amount, remember, guessed, disenchant)
    db.mailFor = db.mailFor or {}
    local list = db.mailFor[itemID] or {}
    for i = #list, 1, -1 do
        if sameName(list[i].name, name) or list[i].guessed then
            table.remove(list, i)
        end
    end
    list[#list + 1] = {
        name = name,
        amount = amount,
        once = not remember or nil,
        guessed = guessed or nil,
        disenchant = disenchant or nil,
    }
    db.mailFor[itemID] = list
end

function Logic.removeMailRecipient(db, itemID, name)
    local list = db.mailFor and db.mailFor[itemID]
    if not list then
        return
    end
    for i = #list, 1, -1 do
        if name == nil or sameName(list[i].name, name) then
            table.remove(list, i)
        end
    end
    if #list == 0 then
        db.mailFor[itemID] = nil
    end
end

function Logic.mailShares(list, free)
    local out, left = {}, free or 0
    for _, r in ipairs(list) do
        local want = r.amount or left
        local give = math.min(want, left)
        left = left - give
        out[#out + 1] = { name = r.name, give = give, want = r.amount, short = r.amount and (want - give) or 0 }
    end
    return out
end

function Logic.mailLine(list, free, guessed)
    if #list == 0 then
        return nil
    end
    guessed = guessed or (#list == 1 and list[1].guessed)
    local shares = Logic.mailShares(list, free)
    if #shares == 1 and not shares[1].want then
        if list[1].disenchant then
            return "Disenchant: mail to "
                .. shares[1].name
                .. (list[1].disenchant == "set" and " (Disenchanter)" or " (Enchanter)")
        end
        return "Mail to " .. shares[1].name .. (guessed and ", guessed" or "")
    end
    local parts, short = {}, 0
    for _, s in ipairs(shares) do
        parts[#parts + 1] = s.name .. " " .. (s.want or s.give)
        short = short + s.short
    end
    return "Mail to " .. table.concat(parts, ", ") .. (short > 0 and (" |cffff8a1f(" .. short .. " short)|r") or "")
end

function Logic.mailSent(db, itemID, name, n)
    local list = db.mailFor and db.mailFor[itemID]
    for _, r in ipairs(list or {}) do
        if sameName(r.name, name) and r.once then
            if r.amount and n < r.amount then
                r.amount = r.amount - n
            else
                Logic.removeMailRecipient(db, itemID, r.name)
            end
            return
        end
    end
end

local function groupBook()
    local groups, byName = {}, {}
    return groups,
        function(name, forPost)
            local key = name and ((forPost and "post:" or "") .. SignedSealedDelivered.API.NameKey(name)) or false
            if not byName[key] then
                byName[key] = { name = name, items = {}, count = 0, forPost = forPost or nil }
                groups[#groups + 1] = byName[key]
            end
            return byName[key]
        end
end

local function postGive(db, row, freeOf)
    local amt = db.queueAmt and db.queueAmt[row.itemID] and db.queueAmt[row.itemID].auction
    if row.bound or not (Logic.queueOf(db, row.itemID) == "auction" or amt) then
        return 0
    end
    local give = freeOf(row)
    if amt and amt.n then
        give = math.min(give, amt.n)
    end
    return give
end

local function postGroups(db, rows, freeOf, postTo, group)
    for _, row in ipairs(rows) do
        local give = postGive(db, row, freeOf)
        if give > 0 then
            local g = group(postTo, true)
            g.items[#g.items + 1] = { row = row, give = give, short = 0 }
            g.count = g.count + give
        end
    end
end

local function recipientGroups(db, row, freeOf, group)
    local list = Logic.mailRecipients(db, row.itemID)
    if #list == 0 then
        local g = group(nil)
        g.items[#g.items + 1] = { row = row, give = freeOf(row), short = 0 }
        return
    end
    for _, share in ipairs(Logic.mailShares(list, freeOf(row))) do
        local g = group(share.name)
        g.items[#g.items + 1] = { row = row, give = share.give, short = share.short }
        g.count = g.count + share.give
    end
end

function Logic.mailGroups(db, rows, freeOf, postTo)
    local groups, group = groupBook()
    if postTo and postTo ~= "" then
        postGroups(db, rows, freeOf, postTo, group)
    end
    for _, row in ipairs(rows) do
        if Logic.queueOf(db, row.itemID) == "mail" then
            recipientGroups(db, row, freeOf, group)
        end
    end
    return groups
end

function Logic.clearOnce(db, itemID, act)
    local cur, always = Logic.queueOf(db, itemID)
    if cur == act and not always then
        Logic.setQueue(db, itemID, nil)
    end
    if db.override and db.override[itemID] == act then
        db.override[itemID] = nil
    end
end

function Logic.doneOnce(db, itemID, act)
    Logic.clearOnce(db, itemID, act)
    local amt = db.queueAmt and db.queueAmt[itemID]
    if amt then
        amt[act] = nil
        if next(amt) == nil then
            db.queueAmt[itemID] = nil
        end
    end
end
