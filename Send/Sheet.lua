local _, ns = ...
local Logic, Icons = ns.Logic, ns.Icons
local Send, P = ns.send, ns.SendPlan

local SSD = SignedSealedDelivered.API
local LETTER = "Interface\\Icons\\INV_Letter_15"
local AT_MAIL = "At the mailbox."
local TOP_H = 92
local EMPTY_HEAD = "Nothing to send"
local EMPTY_LINE = "Right-click an item in Inventory, or drag it here, to mail it."

function Send.here()
    return SSD.IsMailboxOpen() and true or false
end

function Send.groups()
    if not (ns.bags and ns.bags.mailRows) then
        return {}
    end
    return Logic.mailGroups(ns.db(), ns.bags.mailRows(), ns.bags.mailFree, ns.postCharacter())
end

local function extraGroups()
    local out, seen = {}, {}
    for name, items in pairs(ns.mailExtra) do
        out[#out + 1] = { name = name, items = items }
        seen[SSD.NameKey(name)] = true
    end
    if ns.mailReply and not seen[SSD.NameKey(ns.mailReply)] then
        out[#out + 1] = { name = ns.mailReply, items = {} }
    end
    table.sort(out, function(a, b)
        return a.name < b.name
    end)
    return out
end

function Send.people()
    return P.people(Send.groups(), extraGroups())
end

local function folds()
    local d = ns.db()
    d.sendFolded = d.sendFolded or {}
    return d.sendFolded
end

function Send.folded(key)
    return folds()[key] == true
end

function Send.toggle(key)
    folds()[key] = not Send.folded(key) or nil
    ns.refresh()
end

local function why(here)
    if not here then
        return AT_MAIL
    end
    return Send.busy() and "Mail is still going." or false
end

local function personButtons(p, here)
    local off = why(here)
    return {
        {
            icon = "editLetter",
            enabled = true,
            onClick = function()
                Send.edit(p.key)
            end,
        },
        {
            icon = "send",
            enabled = not off,
            tip = off,
            onClick = function()
                Send.start(P.jobs(p))
            end,
        },
    }
end

function Send.personName(p)
    if p.own then
        return p.name .. " |cff8898a8(yours)|r"
    end
    return p.forPost and (p.name .. " |cff8898a8(to post)|r") or p.name
end

function Send.personRow(p, here)
    local folded = Send.folded(p.key)
    return {
        kind = "log",
        group = true,
        folded = folded,
        key = p.key,
        person = p,
        icon = LETTER,
        quality = 1,
        name = Send.personName(p),
        cells = { vendor = P.line(p) },
        buttons = personButtons(p, here),
        onClick = function()
            Send.toggle(p.key)
        end,
    }
end

function Send.itemRow(it)
    local row = it.row
    local _, _, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(row.link or row.itemID or 0)
    return {
        kind = "log",
        indent = 16,
        icon = icon or row.icon or LETTER,
        quality = quality or row.quality or 1,
        link = row.link or false,
        itemID = row.itemID or false,
        name = P.itemName(row),
        cells = { count = "x" .. it.give },
        onClick = function() end,
    }
end

function Send.needsRow(needs)
    return {
        kind = "log",
        group = true,
        key = "needs",
        icon = LETTER,
        quality = 1,
        name = P.NEEDS,
        cells = { vendor = "|cff8898a8skipped by Send All|r" },
        buttons = {
            {
                icon = "choose",
                enabled = true,
                onClick = function(_, b)
                    Send.choose(b, needs)
                end,
            },
        },
        onClick = function() end,
    }
end

function Send.rows()
    local out, here = {}, Send.here()
    local people, needs = Send.people()
    for _, p in ipairs(people) do
        if p.key ~= Send.editing then
            out[#out + 1] = Send.personRow(p, here)
            if not out[#out].folded then
                for _, it in ipairs(p.items) do
                    out[#out + 1] = Send.itemRow(it)
                end
            end
        end
    end
    if needs then
        out[#out + 1] = Send.needsRow(needs)
        for _, it in ipairs(needs.items) do
            out[#out + 1] = Send.itemRow(it)
        end
    end
    return out
end

local function dropped()
    local kind, itemID = GetCursorInfo()
    if kind ~= "item" or not itemID then
        return
    end
    ClearCursor()
    local d = ns.db()
    if Logic.queueOf(d, itemID) ~= "mail" then
        Logic.setQueue(d, itemID, "mail", false)
    end
    ns.bags.update()
end

local function buildTop(pane)
    local top = ns.PlaceList.top(pane, TOP_H, 2)
    top.sendAll = Icons.button(top, "sendAll", { main = true })
    top.sendAll:SetPoint("TOPRIGHT", top, "TOPRIGHT", -10, -10)
    top.sendAll:SetScript("OnClick", function()
        Send.start(Send.allJobs((Send.people())))
    end)
    top.stop = Icons.button(top, "stop")
    top.stop:SetPoint("TOPRIGHT", top, "TOPRIGHT", -10, -10)
    top.stop:SetScript("OnClick", Send.stop)
    top.newMail = Icons.button(top, "newMail")
    top.newMail:SetPoint("RIGHT", top.sendAll, "LEFT", -6, 0)
    top.newMail:SetScript("OnClick", function(self)
        Send.choose(self)
    end)
    Send.top = top
    return top
end

local function buildList(pane, top)
    local holder = CreateFrame("Frame", nil, pane)
    holder:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -2)
    holder:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", 0, 0)
    local list = ns.PlaceList.new(holder, "gfas:send", { count = true, vendor = true, unqueue = true }, nil, nil, true)
    list.labels = { count = "Count", vendor = "Mail", unqueue = "" }
    list.widths = { count = 64, vendor = 220, unqueue = 68 }
    list.source = Send.rows
    Send.list, Send.holder = list, holder
    pane.need = list.need
end

function Send.build(pane)
    if Send.top then
        return
    end
    pane:EnableMouse(true)
    pane:SetScript("OnReceiveDrag", dropped)
    pane:SetScript("OnMouseUp", dropped)
    local top = buildTop(pane)
    Send.buildLetter(pane, top)
    buildList(pane, top)
    Send.pane = pane
    Send.paint()
end

local function plural(n, one, many)
    return n .. " " .. (n == 1 and one or many)
end

local function runningWords(r)
    local job = r.current or r.jobs[r.i]
    local to = job and job.person.name or ""
    local what = job and (job.it and (P.itemName(job.it.row) .. " x" .. job.give) or Icons.coins(job.money)) or ""
    return "Sending mail " .. math.min(r.i, r.total) .. " of " .. r.total,
        "To " .. to .. ": " .. what .. ".",
        r.lastLine
end

local function stayedLine(r)
    local parts = {}
    for _, s in ipairs(r.stayed) do
        parts[#parts + 1] = s.what .. ": " .. s.why
    end
    return #parts > 0 and ("Stayed  " .. table.concat(parts, ", ")) or ""
end

local function finishedWords(r)
    local head = "Sent " .. plural(r.count, "item", "items")
    if r.gold > 0 then
        head = head .. " and " .. Icons.coins(r.gold)
    end
    local people = 0
    for _ in pairs(r.people) do
        people = people + 1
    end
    local line = plural(r.mails, "mail", "mails")
        .. " to "
        .. plural(people, "person", "people")
        .. ". Postage "
        .. Icons.coins(r.stacks * P.POSTAGE)
        .. "."
    if r.reason then
        line = "Stopped. " .. line
    end
    local moved = ""
    if r.moved > 0 or r.movedGold > 0 then
        moved = "Moved to your characters  "
            .. plural(r.moved, "item", "items")
            .. (r.movedGold > 0 and (", " .. Icons.coins(r.movedGold)) or "")
    end
    return head, line, moved, stayedLine(r)
end

local function planWords(people, needs)
    local t = P.totals(people)
    local line = P.subLine(t)
    local skipped = needs and (plural(needs.count, "item needs", "items need") .. " a person: Send All skips them.")
    return P.headLine(t), line, skipped or ""
end

local function words(people, needs)
    local r = Send.run
    if Send.busy() then
        return runningWords(r)
    elseif r and r.over then
        return finishedWords(r)
    elseif #people == 0 and not needs then
        return EMPTY_HEAD, EMPTY_LINE, ""
    end
    return planWords(people, needs)
end

local function paintIcons(top, people)
    local here, busy = Send.here(), Send.busy()
    local off = not here and AT_MAIL or false
    top.stop:SetShown(busy)
    top.sendAll:SetShown(not busy)
    top.newMail:SetShown(not busy)
    Icons.dim(top.sendAll, off or #people == 0, off)
    Icons.dim(top.newMail, false, false)
end

function Send.paint()
    local top = Send.top
    if not top then
        return
    end
    local people, needs = Send.people()
    local head, line, a, b = words(people, needs)
    top.head:SetText(head)
    top.line:SetText(line or "")
    top.sums[1]:SetText(a or "")
    top.sums[2]:SetText(b or "")
    paintIcons(top, people)
    local listed = #people > 0 or needs ~= nil
    Send.holder:SetShown(listed)
    if listed and not Send.list.data and Send.list.list:IsVisible() then
        Send.list.data = Send.rows()
        ns.bags.drawInto(Send.list)
    end
    Send.paintLetter(people)
end

ns.paintMailPanel = Send.paint

ns.Readout.STATES["mail:Send"] = function()
    if not Send.top then
        return "shown"
    end
    local r = Send.run
    if Send.busy() then
        return "running"
    elseif r and r.over then
        return "finished"
    elseif Send.editing then
        return P.letters[Send.editing] and P.letters[Send.editing].mode == "cod" and "cashOnDelivery" or "editing"
    end
    return Send.top.head:GetText() == EMPTY_HEAD and "empty" or "people"
end
