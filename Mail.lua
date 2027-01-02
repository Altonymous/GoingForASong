local _, ns = ...
local Logic = ns.Logic
local db = ns.db

local SSD = SignedSealedDelivered.API
local ADDON = "GoingForASong"

local function rulesetFilter(key)
    if not key or key == ns.ruleKey() then
        return { ruleset = SSD.GetRuleset(), faction = UnitFactionGroup and UnitFactionGroup("player") or nil }
    end
    local ruleset, faction = key:match("^(%S+) (%a*)$")
    return { ruleset = ruleset, faction = faction ~= "" and faction or nil }
end

ns.mailFilter = rulesetFilter

function ns.mailItemBlock(e)
    if ns.where() ~= "mail" then
        return "Open the mailbox to mail this item."
    end
    local ok, why = SSD.CanSend()
    if not ok then
        return why
    end
    if e.bound then
        return "This item is soulbound, so it cannot be mailed."
    end
    return nil
end

local mailQty = {}

local function held(itemID)
    local n = 0
    for _, o in ipairs(ns.entries or {}) do
        if o.itemID == itemID then
            n = n + o.count
        end
    end
    return n
end

local function asItems(list)
    local items = {}
    for _, e in ipairs(list) do
        items[#items + 1] = { bag = e.bag, slot = e.slot, quantity = e.take or e.count }
    end
    return items
end

local allowOnce = {}
local sendLeft = {}

local function protectCheck(item)
    local d, id = db(), item.itemID
    if item.requestedByAddon == ADDON and allowOnce[id] then
        return true
    end
    if d.ignore[id] ~= nil then
        return false, "Protected in Going for a Song."
    end
    local keep = Logic.partProtect(d, id)
    if not keep then
        return true
    end
    local key = item.sendRunId or ("attach" .. tostring(item.attachId))
    if not item.sendRunId then
        for k in pairs(sendLeft) do
            if type(k) == "string" and k ~= key then
                sendLeft[k] = nil
            end
        end
    end
    sendLeft[key] = sendLeft[key] or {}
    local left = sendLeft[key][id]
    if left == nil then
        left = math.max(0, held(id) - keep)
    end
    local n = math.min(left, item.quantity)
    sendLeft[key][id] = left - n
    if n >= item.quantity then
        return true
    end
    local why = keep .. " are protected in Going for a Song."
    if n == 0 then
        return false, why
    end
    return n, why
end
SSD.RegisterSendCheck(ADDON, protectCheck)

local attaching = false

function ns.attachToMail(row, qty, confirmed)
    if ns.where() ~= "mail" then
        return
    end
    if confirmed then
        allowOnce[row.itemID] = true
    end
    attaching = true
    local ok, why = SSD.AttachItems(asItems(ns.mailPlan(row, qty)), nil, { requestedByAddon = ADDON })
    attaching = false
    allowOnce[row.itemID] = nil
    if not ok and why then
        ns.alert(why)
    end
end

SSD.RegisterCallback("ItemHeldBack", function(sendRunId, _, reason)
    if attaching and not sendRunId and reason then
        ns.alert(reason)
    end
end)

local runs = {}

function ns.postCharacter()
    local t = db().opts.mailTo
    if not t or t == "" or SSD.IsSelf(t) then
        return nil
    end
    return t
end

function ns.sendGroup(group, to, codCopper, moneyCopper)
    to = to or group.name
    if not to or to == "" then
        return nil, "Choose who gets this mail."
    end
    if SSD.IsSelf(to) then
        return nil, "You are playing the character who would get the mail. Choose another."
    end
    local list = {}
    for _, it in ipairs(group.items) do
        if it.give > 0 then
            for _, s in ipairs(ns.mailPlan(it.row, it.give)) do
                list[#list + 1] = s
            end
        end
    end
    if #list == 0 then
        return nil, "Nothing for " .. to .. " is in your bags."
    end
    local have = {}
    for _, o in ipairs(ns.entries) do
        have[o.itemID] = (have[o.itemID] or 0) + o.count
    end
    local sendRunId, why = SSD.SendItems(to, asItems(list), {
        subject = ns.mailSubject(group),
        requestedByAddon = ADDON,
        codCopper = (codCopper or 0) > 0 and codCopper or nil,
        moneyCopper = (moneyCopper or 0) > 0 and moneyCopper or nil,
    })
    if sendRunId then
        runs[sendRunId] = { have = have, sent = {}, to = group.name or to, forPost = group.forPost }
    end
    return sendRunId, why
end

function ns.mailSubject(group)
    local first = group.items[1]
    local name = first and (first.row.name or (first.row.link and first.row.link:match("%[(.-)%]")))
    if not name then
        return "Going for a Song"
    end
    if #group.items == 1 then
        return name .. (first.give > 1 and (" x" .. first.give) or "")
    end
    return name .. " and " .. (#group.items - 1) .. " more"
end

SSD.RegisterCallback("MailSent", function(sendRunId, sentMailId)
    local run = runs[sendRunId]
    if not run then
        return
    end
    local info = SSD.GetRun(sendRunId)
    local mail = info and info.mails and info.mails[sentMailId]
    for _, a in ipairs(mail and mail.attachments or {}) do
        local id = a.itemId or (a.itemLink and C_Item.GetItemInfoInstant(a.itemLink))
        if id then
            run.sent[id] = (run.sent[id] or 0) + (a.quantity or 1)
            mailQty[id] = nil
            if run.to and not run.forPost then
                Logic.mailSent(db(), id, run.to, a.quantity or 1)
            end
        end
    end
    for id, n in pairs(run.sent) do
        if run.forPost then
            if n >= (run.have[id] or 0) then
                Logic.doneOnce(db(), id, "auction")
            end
        elseif n >= (run.have[id] or 0) then
            local owed = false
            for _, r in ipairs(Logic.mailRecipients(db(), id)) do
                if r.once then
                    owed = true
                end
            end
            if not owed then
                Logic.clearOnce(db(), id, "mail")
            end
        end
    end
end)

SSD.RegisterCallback("RunFinished", function(sendRunId)
    sendLeft[sendRunId] = nil
    if not runs[sendRunId] then
        return
    end
    runs[sendRunId] = nil
    ns.refresh()
end)

function ns.mailHistory()
    local out, me, full = {}, ns.me, SSD.FullName("player")
    local filter = rulesetFilter()
    filter.requestedByAddon = ADDON
    for _, m in ipairs(SSD.GetSent(filter)) do
        local sender = (m.senderCharacterFullName or ""):gsub("%-[^%-]*$", "")
        if (m.state == nil or m.state == "sent") and (SSD.SameName(sender, full) or SSD.SameName(sender, me)) then
            for _, a in ipairs(m.attachments or {}) do
                local id = a.itemId or (a.itemLink and C_Item.GetItemInfoInstant(a.itemLink))
                local name, _, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(a.itemLink or id or 0)
                out[#out + 1] = {
                    t = m.sentAt,
                    from = me,
                    to = m.recipientName,
                    itemID = id,
                    link = a.itemLink,
                    name = name,
                    icon = icon,
                    quality = quality,
                    count = a.quantity or 1,
                }
            end
        end
    end
    if not SaibaSelloutDB.mailImported then
        for _, r in ipairs(db().mailLog or {}) do
            out[#out + 1] = r
        end
    end
    return out
end

function ns.offerMailImport()
    if SSD.HasImported(ADDON) then
        return
    end
    local rows = {}
    for key, r in pairs(SaibaSelloutDB.rulesets or {}) do
        local where = rulesetFilter(key)
        for _, m in ipairs(r.mailLog or {}) do
            if m.t and m.to and (m.link or m.itemID) then
                rows[#rows + 1] = {
                    sentAt = m.t,
                    senderCharacterFullName = (m.from or "?") .. "-" .. where.ruleset,
                    recipientName = m.to,
                    itemLink = m.link or ("item:" .. m.itemID),
                    quantity = m.count or 1,
                    subject = "Going for a Song",
                    ruleset = where.ruleset,
                    faction = where.faction,
                }
            end
        end
    end
    if #rows == 0 then
        return
    end
    SSD.OfferImport(ADDON, rows, function(copied)
        if copied then
            SaibaSelloutDB.mailImported = true
        end
    end)
end

function ns.mailQtyFor(row)
    local most = math.max(1, row.count - ns.keepOf(row))
    return math.max(1, math.min(mailQty[row.itemID] or most, most))
end

function ns.setMailQty(row, n)
    mailQty[row.itemID] = n and math.max(1, math.min(n, row.count)) or nil
end

function ns.mailPlan(row, qty)
    local stacks = {}
    for _, s in ipairs(row.stacks or { row }) do
        stacks[#stacks + 1] = s
    end
    table.sort(stacks, function(a, b)
        return a.count > b.count
    end)
    local plan, left = {}, qty
    for _, s in ipairs(stacks) do
        if left <= 0 then
            break
        end
        local take = math.min(s.count, left)
        plan[#plan + 1] = setmetatable({ take = take }, { __index = s })
        left = left - take
    end
    return plan
end
