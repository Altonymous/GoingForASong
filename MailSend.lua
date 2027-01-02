local _, ns = ...
local Logic = ns.Logic

local SSD = SignedSealedDelivered.API
local P = ns.SendPlan

local Send = {}
ns.send = Send
ns.mailExtra = {}

local function newRun(jobs)
    return {
        jobs = jobs,
        i = 0,
        total = #jobs,
        count = 0,
        gold = 0,
        stacks = 0,
        mails = 0,
        people = {},
        moved = 0,
        movedGold = 0,
        stayed = {},
        sentNames = {},
        over = false,
    }
end

local function jobText(job)
    if not job.it then
        return "gold"
    end
    return P.itemName(job.it.row) .. " x" .. job.give
end

local function sendJob(job)
    local p, l = job.person, P.letter(job.person)
    local letter = { subject = l.subject, body = l.body }
    if not job.it then
        return SSD.SendMoney(
            p.name,
            job.money,
            { subject = letter.subject, body = letter.body, requestedByAddon = "GoingForASong" }
        )
    end
    local group =
        { name = p.name, forPost = p.forPost or nil, items = { { row = job.it.row, give = job.give, short = 0 } } }
    return ns.sendGroup(group, p.name, job.cod, job.money, letter)
end

function Send.next()
    local r = Send.run
    if not r or r.over then
        return
    end
    r.i = r.i + 1
    local job = r.jobs[r.i]
    if not job or r.stopAsked then
        return Send.finish(r.stopAsked and "stopped" or nil)
    end
    r.current = job
    local id, why = sendJob(job)
    if not id then
        r.stayed[#r.stayed + 1] = { what = jobText(job), why = why or "not sent" }
        return Send.next()
    end
    r.runId = id
    ns.refresh()
end

local function record(r, job)
    local p = job.person
    r.count = r.count + (job.give or 0)
    r.gold = r.gold + (job.money or 0)
    r.mails = r.mails + 1
    r.stacks = r.stacks + (job.it and #ns.mailPlan(job.it.row, job.give) or 1)
    r.people[p.key] = true
    if p.own then
        r.moved, r.movedGold = r.moved + (job.give or 0), r.movedGold + (job.money or 0)
    end
    r.sentNames[p.name] = r.sentNames[p.name] or {}
    table.insert(r.sentNames[p.name], job.it and P.itemName(job.it.row) or "gold")
    r.lastLine = p.name .. ": " .. table.concat(r.sentNames[p.name], ", ") .. " sent."
end

function Send.start(jobs)
    if Send.busy() or #jobs == 0 or not SSD.IsMailboxOpen() then
        return false
    end
    Send.run = newRun(jobs)
    Send.next()
    return true
end

function Send.busy()
    return Send.run ~= nil and not Send.run.over
end

function Send.stop()
    local r = Send.run
    if not r or r.over then
        return
    end
    r.stopAsked = true
    if r.runId then
        SSD.StopRun(r.runId)
    else
        Send.finish("stopped")
    end
end

function Send.finish(reason)
    local r = Send.run
    if r then
        r.over, r.reason, r.runId, r.current = true, reason, nil, nil
    end
    ns.mailReply = nil
    if not reason then
        ns.mailExtra = {}
    end
    ns.refresh()
end

function Send.allJobs(people, onlyEvery)
    local jobs = {}
    for _, p in ipairs(people) do
        for _, j in ipairs(P.jobs(p, onlyEvery)) do
            jobs[#jobs + 1] = j
        end
    end
    return jobs
end

SSD.RegisterCallback("RunFinished", function(sendRunId, how, reason)
    local r = Send.run
    if not (r and r.runId == sendRunId) then
        return
    end
    r.runId = nil
    if how == "done" then
        record(r, r.current)
    elseif not r.stopAsked then
        r.stayed[#r.stayed + 1] = { what = jobText(r.current), why = reason or "stopped" }
    end
    Send.next()
end)

SSD.RegisterCallback("ItemHeldBack", function(sendRunId, item, reason)
    local r = Send.run
    if r and r.runId == sendRunId then
        local name = item.itemLink and item.itemLink:match("%[(.-)%]") or "?"
        r.stayed[#r.stayed + 1] = { what = name .. " x" .. (item.quantity or 1), why = reason or "held back" }
    end
end)

SSD.RegisterCallback("MailboxOpened", function()
    if ns.db().opts.mailAutoSend and Send.people then
        C_Timer.After(1, function()
            Send.start(Send.allJobs(Send.people(), true))
        end)
    end
end)

SSD.RegisterCallback("MailboxClosed", function()
    ns.mailReply, Send.run, Send.editing = nil, nil, nil
    ns.mailExtra = {}
    P.letters = {}
end)

function ns.replyTo(name)
    if not name or name == "" then
        return
    end
    ns.mailReply = name
    if ns.activity then
        ns.activity.show("mail", "Send")
    end
    ns.refresh()
end

function ns.attachToCurrentMail(e)
    local to = ns.mailReply
    if not to then
        return ns.notice("Pick who gets a mail first: Mail on an item asks who.")
    end
    local row = ns.stackedRow(e)
    local free = ns.bags.mailFree(row)
    if free <= 0 or e.bound then
        return ns.notice("Nothing of it can be mailed.")
    end
    ns.mailExtra[to] = ns.mailExtra[to] or {}
    for _, it in ipairs(ns.mailExtra[to]) do
        if it.row.itemID == e.itemID then
            return ns.refresh()
        end
    end
    table.insert(ns.mailExtra[to], { row = row, give = free, short = 0 })
    ns.refresh()
end

function ns.isOwnCharacter(name)
    if name == "" then
        return false
    end
    for _, own in ipairs(SSD.GetOwnRecipients() or {}) do
        if Logic.sameName(own, name) then
            return true
        end
    end
    return false
end

function ns.cannotGetMail(name)
    if name == "" then
        return nil
    end
    local ok, why = SSD.CanSend(name)
    if not ok and why ~= "Another send is still going." then
        return why
    end
    local can, reason = SSD.CanMailTo(name)
    if not can then
        return reason
    end
end

local function addFriends(add)
    if not (C_FriendList and C_FriendList.GetNumFriends) then
        return
    end
    for i = 1, C_FriendList.GetNumFriends() or 0 do
        local f = C_FriendList.GetFriendInfoByIndex(i)
        if f and f.name then
            add(f.name, "friend")
        end
    end
end

local function addGuild(add)
    if IsInGuild and IsInGuild() and GetNumGuildMembers then
        for i = 1, GetNumGuildMembers() or 0 do
            add((GetGuildRosterInfo(i)), "guild")
        end
    end
end

local function candidates()
    local out, seen = {}, {}
    local function add(name, why)
        if not name or name == "" or SSD.IsSelf(name) or not SSD.CanMailTo(name) then
            return
        end
        local key = SSD.NameKey(name)
        if seen[key] then
            return
        end
        seen[key] = true
        out[#out + 1] = { name = name, why = why }
    end
    for _, n in ipairs(SSD.GetOwnRecipients() or {}) do
        add(n, "your character")
    end
    for _, c in ipairs(ns.bnetCharacters()) do
        add(c.name, ns.bnetWhy(c.name))
    end
    for _, m in ipairs(SSD.GetSent({}) or {}) do
        add(m.recipientName, "mailed before")
    end
    addFriends(add)
    addGuild(add)
    return out
end

ns.nameCandidates = candidates
