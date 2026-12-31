local _, ns = ...
local Logic = ns.Logic
local db = ns.db

local MAX_ATTACH = ATTACHMENTS_MAX_SEND or 12
local function mailApi(name) return _G[name] or (C_Mail and C_Mail[name]) end
local function sendMailFn(...) return mailApi("SendMail")(...) end
local function clickAttach(...) return mailApi("ClickSendMailItemButton")(...) end

-- Forever names have a surname; UnitName gives the first name alone, which is what profiles are keyed by.
function ns.fullName()
    local first, surname = (UnitNameUnmodified or UnitName)("player")
    if not first then return nil end
    if surname and surname ~= "" then return first .. " " .. surname end
    return first
end

function ns.rememberCharacter()
    local name = UnitName("player")
    if not name then return end
    local _, class = UnitClass("player")
    db().chars = db().chars or {}
    db().chars[name] = { class = class, level = UnitLevel("player"), t = time(), full = ns.fullName(), rule = ns.ruleKey() }
end

function ns.mailCharacters()
    local out, me = {}, ns.fullName()
    for key, c in pairs(db().chars or {}) do
        local full = c.full or key
        if c.rule == ns.ruleKey() and full ~= me then out[#out + 1] = full end
    end
    table.sort(out)
    return out
end

-- A recipient picked while the mailbox is open stands until it closes; otherwise the default set in Options.
function ns.mailTarget(over)
    if over and over ~= "" then return over end
    if ns.mailOverride and ns.mailOverride ~= "" then return ns.mailOverride end
    local t = db().opts.mailTo
    if t and t ~= "" then return t end
end

-- Names compare without realm, case or any kind of space, since Forever names can hold spaces.
local function plain(name)
    return (tostring(name or ""):lower():gsub("%-.*$", ""):gsub("[%s\194\160]", ""))
end

local function sameName(a, b)
    return plain(a) ~= "" and plain(a) == plain(b)
end

function ns.isSelf(name)
    return sameName(name, UnitName("player")) or sameName(name, ns.me) or sameName(name, ns.fullName())
end

function ns.mailsToSelf(over)
    local to = ns.mailTarget(over)
    return to ~= nil and ns.isSelf(to)
end

-- why this item itself cannot be mailed right now, whoever gets it, or nil
function ns.mailItemBlock(e)
    if ns.where() ~= "mail" then return "Open the mailbox to mail this item." end
    if not (mailApi("SendMail") and mailApi("ClickSendMailItemButton")) then
        return "This game version gives this addon no way to mail items."
    end
    if e.bound then return "This item is soulbound, so it cannot be mailed." end
    return nil
end

-- why an item cannot be mailed to the default or chosen recipient right now, or nil
function ns.mailBlock(e, over)
    local why = ns.mailItemBlock(e)
    if why then return why end
    local to = ns.mailTarget(over)
    if not to then return "Set a default mail target in Options." end
    if ns.mailsToSelf(over) then return "You are playing the character who would get the mail. Choose another." end
    return nil
end

local sending
local mailQty = {}

-- items left in the mail window by an earlier try stay locked in the bags until it is emptied
local function clearSendMail()
    local clear = mailApi("ClearSendMail")
    if clear then clear() end
end

-- the first empty attachment slot: the mail window may close gaps, so counting items is not enough
local function freeSlot()
    local get = mailApi("GetSendMailItem")
    if not get then return nil end
    for i = 1, MAX_ATTACH do
        if not get(i) then return i end
    end
end

local function finish()
    sending = nil
    db().mailLog = Logic.pruneLog(db().mailLog, time(), db().opts, "mail")
    ns.refresh()
end

-- Sends the items in groups of 12, the most a mail holds, one mail at a time until the list is done.
-- The game attaches a whole stack to a mail whatever is on the cursor, so a part of a stack is split into a
-- free bag slot first and that new stack is attached.
local function freeBagSlot(reserved)
    local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    for bag = 0, last do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local key = bag .. ":" .. slot
            if not reserved[key] and not C_Container.GetContainerItemInfo(bag, slot) then
                reserved[key] = true
                return bag, slot
            end
        end
    end
end

local function splitStacks(list, done)
    local out, reserved, i = {}, {}, 0
    local function step()
        i = i + 1
        local e = list[i]
        if not e then return done(out) end
        if not (e.take and e.take < e.count) then
            out[#out + 1] = e
            return step()
        end
        local bag, slot = freeBagSlot(reserved)
        if not bag then
            return step()
        end
        ClearCursor()
        C_Container.SplitContainerItem(e.bag, e.slot, e.take)
        C_Container.PickupContainerItem(bag, slot)
        -- the new stack shows up in its slot a moment after the move, so look for it for a short while
        local tries = 0
        local function look()
            tries = tries + 1
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID == e.itemID and info.stackCount == e.take and not info.isLocked then
                out[#out + 1] = setmetatable({ bag = bag, slot = slot, count = e.take, take = false }, { __index = e })
                return step()
            end
            if tries >= 12 then
                return step()
            end
            C_Timer.After(0.2, look)
        end
        C_Timer.After(0.2, look)
    end
    step()
end

-- Puts qty of the item into the open Send Mail window, splitting a part off first, without sending it.
function ns.attachToMail(row, qty)
    if not (mailApi("ClickSendMailItemButton") and ns.where() == "mail") then return end
    splitStacks(ns.mailPlan(row, qty), function(prepared)
        for _, e in ipairs(prepared) do
            local slot = freeSlot()
            if not slot then return end
            if ns.stillThere(e) then
                ClearCursor()
                C_Container.PickupContainerItem(e.bag, e.slot)
                clickAttach(slot)
                if CursorHasItem and CursorHasItem() then ClearCursor() end
            end
        end
    end)
end

function ns.mailItems(list, over)
    if sending then return end
    local to = ns.mailTarget(over)
    if #list == 0 or not to or ns.mailsToSelf(over) then return end
    local batches = Logic.batches(list, MAX_ATTACH)
    local idx = 0
    local have, sentBy = {}, {}
    for _, o in ipairs(ns.entries) do
        have[o.itemID] = (have[o.itemID] or 0) + o.count
    end
    local run = {}
    sending = run

    local function nextBatch()
        -- the run may have ended (mailbox closed, send failed) while this call was waiting on a timer
        if sending ~= run then return end
        idx = idx + 1
        local batch = batches[idx]
        if not batch then return finish() end
        local used = {}
        for _, e in ipairs(batch) do
            if ns.stillThere(e) then
                ClearCursor()
                C_Container.PickupContainerItem(e.bag, e.slot)
                local slot = freeSlot() or (#used + 1)
                clickAttach(slot)
                local get = mailApi("GetSendMailItem")
                local attached = not (get and not get(slot))
                local want = e.take or e.count
                local got = get and select(4, get(slot))
                if (CursorHasItem and CursorHasItem()) or not attached then
                    ClearCursor()
                elseif got and got ~= want then
                    clickAttach(slot, true)
                    ClearCursor()
                else
                    used[#used + 1] = e
                end
            end
        end
        if #used == 0 then return nextBatch() end
        run.batch = used
        run.token = {}
        local token = run.token
        sendMailFn(to, "Going for a Song", "")
        C_Timer.After(10, function()
            if sending == run and run.token == token then finish() end
        end)
    end

    run.onResult = function(ok)
        -- emptying the mail window raises a mail event of its own, before any mail of this run has gone out
        if sending ~= run or not run.token then return end
        local used = run.batch
        run.token = nil
        if not ok then return finish() end
        local now = time()
        for _, e in ipairs(used) do
            local n = e.take or e.count
            db().mailLog[#db().mailLog + 1] = { t = now, session = ns.session, from = ns.me, itemID = e.itemID, name = e.name, icon = e.icon,
                quality = e.quality, link = e.link, count = n, to = to }
            sentBy[e.itemID] = (sentBy[e.itemID] or 0) + n
        end
        for id in pairs(sentBy) do mailQty[id] = nil end
        for id, n in pairs(sentBy) do
            -- a Once item leaves the queue when everything of it has gone; a part of it keeps it there
            if n >= (have[id] or 0) then Logic.clearOnce(db(), id, "auction") end
        end
        C_Timer.After(0.4, nextBatch)
    end
    clearSendMail()
    splitStacks(list, function(prepared)
        batches = Logic.batches(prepared, MAX_ATTACH)
        C_Timer.After(0.3, nextBatch)
    end)
end

local f = CreateFrame("Frame")
f:RegisterEvent("MAIL_SEND_SUCCESS")
f:RegisterEvent("MAIL_FAILED")
f:RegisterEvent("MAIL_INBOX_UPDATE")
f:SetScript("OnEvent", function(_, event)
    if event == "MAIL_SEND_SUCCESS" then
        if sending and sending.onResult then sending.onResult(true) end
    elseif event == "MAIL_FAILED" then
        if sending and sending.onResult then sending.onResult(false) end
    elseif event == "MAIL_INBOX_UPDATE" then
        if ns.scanInbox then ns.scanInbox() end
    end
end)

function ns.mailClosed()
    ns.mailOverride = nil
    if sending then sending = nil end
end

function ns.mailQtyFor(row)
    local most = math.max(1, row.count - ns.keepOf(row))
    return math.max(1, math.min(mailQty[row.itemID] or most, most))
end

function ns.setMailQty(row, n)
    mailQty[row.itemID] = n and math.max(1, math.min(n, row.count)) or nil
end

-- the stacks to send for a quantity, largest first; the last one may be a part of a stack
function ns.mailPlan(row, qty)
    local stacks = {}
    for _, s in ipairs(row.stacks or { row }) do stacks[#stacks + 1] = s end
    table.sort(stacks, function(a, b) return a.count > b.count end)
    local plan, left = {}, qty
    for _, s in ipairs(stacks) do
        if left <= 0 then break end
        local take = math.min(s.count, left)
        plan[#plan + 1] = setmetatable({ take = take }, { __index = s })
        left = left - take
    end
    return plan
end

function ns.mailCandidates()
    local out = {}
    for _, e in ipairs(Logic.auctionItems(ns.entries, db())) do
        if not ns.mailBlock(e) then out[#out + 1] = e end
    end
    return out
end
