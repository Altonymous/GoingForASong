local _, ns = ...
local Logic, Skin, Icons = ns.Logic, ns.Skin, ns.Icons
local G = ns.InboxLogic

local SSD = SignedSealedDelivered.API
local STEP, KEEP_FREE, ASK_SECONDS = 0.4, 2, 5
local LETTER = "Interface\\Icons\\INV_Letter_15"
local AT_MAIL = "At the mailbox."

local Inbox = {}
ns.inbox = Inbox
Inbox.KEEP_FREE = KEEP_FREE

ns.inboxOpen, ns.inboxText = {}, {}

function Inbox.mails()
    return SSD.GetInbox() or {}
end

function Inbox.here()
    return SSD.IsMailboxOpen() and true or false
end

local function indexOf(id)
    for i, m in ipairs(Inbox.mails()) do
        if m.receivedMailId == id then
            return i, m
        end
    end
end

local function freeSlots()
    local n = 0
    for bag = 0, NUM_BAG_SLOTS or 4 do
        n = n + (C_Container.GetContainerNumFreeSlots(bag) or 0)
    end
    return n
end

local function folds()
    local d = ns.db()
    d.inboxFolded = d.inboxFolded or {}
    return d.inboxFolded
end

function Inbox.folded(key)
    return folds()[key] ~= false
end

function Inbox.toggle(key)
    folds()[key] = not Inbox.folded(key)
    ns.refresh()
end

local function firstItem(m)
    for _, a in pairs(m.attachments or {}) do
        if not a.takenAt then
            return a
        end
    end
end

function Inbox.payAsk(id)
    Inbox.asking = id
    local token = {}
    Inbox.askToken = token
    C_Timer.After(ASK_SECONDS, function()
        if Inbox.askToken == token then
            Inbox.asking = nil
            ns.refresh()
        end
    end)
    ns.refresh()
end

local function pay(m)
    local i = indexOf(m.receivedMailId)
    local a = firstItem(m)
    Inbox.asking = nil
    if not (i and a) then
        return ns.refresh()
    end
    Inbox.paid = (Inbox.paid or 0) + (m.codCopper or 0)
    TakeInboxItem(i, a.slotIndex)
    ns.refresh()
end

function Inbox.payClick(m)
    if Inbox.asking == m.receivedMailId then
        return pay(m)
    end
    Inbox.payAsk(m.receivedMailId)
end

function Inbox.returnMail(m)
    local i = indexOf(m.receivedMailId)
    if i then
        ReturnInboxItem(i)
    end
end

function Inbox.read(m)
    local id = m.receivedMailId
    if ns.inboxOpen[id] then
        ns.inboxOpen[id] = nil
    else
        ns.inboxOpen[id] = true
        local i = indexOf(id)
        if i and ns.inboxText[id] == nil and GetInboxText then
            ns.inboxText[id] = GetInboxText(i) or ""
        end
    end
    ns.refresh()
end

local function codButtons(m, here)
    local why = not here and AT_MAIL or false
    local asking = Inbox.asking == m.receivedMailId
    return {
        {
            icon = "pay",
            asking = asking and ("Pay " .. Icons.coins(m.codCopper or 0) .. "?") or nil,
            enabled = here,
            tip = why,
            onClick = function()
                Inbox.payClick(m)
            end,
        },
        {
            icon = "returnMail",
            enabled = here,
            tip = why,
            onClick = function()
                Inbox.returnMail(m)
            end,
        },
    }
end

local function what(m)
    local a = m.auction
    if a and a.itemName then
        return a.itemName .. ((a.quantity or 1) > 1 and (" x" .. a.quantity) or "")
    end
    local item = firstItem(m)
    local name = G.itemName(item)
    if name then
        return name .. ((item.quantity or 1) > 1 and (" x" .. item.quantity) or "")
    end
    return m.subject ~= "" and m.subject or "letter"
end

local function amountCell(m, key)
    if key == "unsold" then
        local d = G.deposit(m)
        return d and Icons.cost(d) or "|cff8898a8unknown|r"
    end
    local money = G.moneyLeft(m)
    if money > 0 then
        return key == "sold" and Icons.gain(money) or Icons.coins(money)
    end
    return ""
end

local function whyCell(m, key)
    if key == "unsold" then
        return G.why(m)
    end
    return m.senderName or ""
end

local function rowButtons(m, key, here)
    if key == "cod" then
        return codButtons(m, here)
    end
    if key == "player" and not G.hasLeft(m) then
        return {
            {
                icon = "readLetter",
                enabled = true,
                onClick = function()
                    Inbox.read(m)
                end,
            },
        }
    end
end

function Inbox.mailRow(m, key, now, here)
    local a = firstItem(m)
    local _, _, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(a and a.itemLink or 0)
    local expiring = m.expiresAt and m.expiresAt - now < G.EXPIRING
    local rec = {
        kind = "log",
        mail = m,
        indent = 16,
        icon = icon or LETTER,
        quality = quality or 1,
        link = a and a.itemLink or false,
        itemID = a and a.itemId or false,
        name = what(m),
        tag = expiring and "  |cffe06060expires today|r" or "",
        cells = { count = "", vendor = whyCell(m, key), profit = amountCell(m, key) },
    }
    rec.buttons = rowButtons(m, key, here)
    rec.onClick = function(r, button, row)
        return Inbox.rowClick(r, button, row)
    end
    return rec
end

function Inbox.letterRow(m, text)
    return {
        kind = "log",
        mail = m,
        letter = text,
        icon = LETTER,
        quality = 1,
        indent = 32,
        name = "|cffd8d0b8" .. text:gsub("%s+", " ") .. "|r",
        cells = {},
        onClick = function() end,
    }
end

local GROUP_ICONS = {
    sold = 133784,
    unsold = "Interface\\Icons\\INV_Misc_Bag_07",
    bought = "Interface\\Icons\\INV_Misc_Bag_08",
    own = "Interface\\Icons\\Ability_Rogue_Sprint",
    player = LETTER,
    cod = "Interface\\Icons\\INV_Misc_Coin_01",
    game = "Interface\\Icons\\INV_Misc_Note_01",
}

function Inbox.groupRow(g, here)
    local folded = Inbox.folded(g.key)
    local rec = {
        kind = "log",
        group = true,
        folded = folded,
        key = g.key,
        icon = GROUP_ICONS[g.key] or LETTER,
        quality = 1,
        name = (folded and "+ " or "- ") .. g.name,
        tag = "  |cff8898a8" .. #g.mails .. "|r",
        cells = { vendor = Inbox.collectingKey == g.key and "collecting" or g.summary },
        onClick = function()
            Inbox.toggle(g.key)
        end,
    }
    if g.key == "cod" and #g.mails == 1 then
        rec.buttons = codButtons(g.mails[1], here)
    end
    return rec
end

function Inbox.rows(query)
    local now, here, out = time(), Inbox.here(), {}
    local keep = query ~= "" and function(m)
        return G.matches(m, query)
    end or nil
    for _, g in ipairs(G.groups(Inbox.mails(), keep)) do
        out[#out + 1] = Inbox.groupRow(g, here)
        if not out[#out].folded then
            for _, m in ipairs(g.mails) do
                out[#out + 1] = Inbox.mailRow(m, g.key, now, here)
                local text = ns.inboxOpen[m.receivedMailId] and ns.inboxText[m.receivedMailId]
                if text and text ~= "" then
                    out[#out + 1] = Inbox.letterRow(m, text)
                end
            end
        end
    end
    return out
end

local function deleteMail(m)
    local full = G.hasLeft(m)
    if full and StaticPopup_Show then
        return StaticPopup_Show(
            "GOINGFORASONG_DELETE_MAIL",
            "Delete the mail from " .. (m.senderName or "?") .. "? It still holds something, and it cannot be got back.",
            nil,
            m
        )
    end
    local i = indexOf(m.receivedMailId)
    if i then
        DeleteInboxItem(i)
    end
end

if StaticPopupDialogs then
    StaticPopupDialogs["GOINGFORASONG_DELETE_MAIL"] = {
        text = "%s",
        button1 = DELETE,
        button2 = CANCEL,
        timeout = 0,
        whileDead = 1,
        hideOnEscape = 1,
        OnAccept = function(_, data)
            local i = data and indexOf(data.receivedMailId)
            if i then
                DeleteInboxItem(i)
            end
        end,
    }
end

local function takeByHand(m)
    if (m.codCopper or 0) > 0 then
        return Inbox.payAsk(m.receivedMailId)
    end
    local i = indexOf(m.receivedMailId)
    if not i then
        return
    end
    if G.moneyLeft(m) > 0 then
        TakeInboxMoney(i)
    end
    local a = firstItem(m)
    if a and freeSlots() > KEEP_FREE then
        TakeInboxItem(i, a.slotIndex)
    end
end

local function menu()
    if ns.inboxMenu then
        return ns.inboxMenu
    end
    local f = CreateFrame("Frame", nil, ns.bags.frame)
    f:SetSize(150, 132)
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    local bg = Skin.tex(f, "BACKGROUND", "bg")
    bg:SetAllPoints()
    Skin.border(f)
    local function item(label, y, fn)
        local b = Skin.button(f, label, 130, 20, 11)
        b:SetPoint("TOP", 0, y)
        b:SetScript("OnClick", function()
            f:Hide()
            fn(f.mail)
        end)
        return b
    end
    f.take = item("Take", -8, takeByHand)
    f.reply = item("Reply", -32, function(m)
        ns.replyTo(m.senderName)
    end)
    f.ret = item("Return to sender", -56, Inbox.returnMail)
    f.del = item("Delete", -80, deleteMail)
    f.cancel = item("Cancel", -104, function() end)
    f:Hide()
    ns.inboxMenu = f
    return f
end

function Inbox.rowClick(rec, button, anchor)
    local m = rec.mail
    if button == "RightButton" then
        local f = menu()
        f.mail = m
        local player = m.kind == "player" or m.kind == "own" or m.kind == "cod"
        for _, b in ipairs({ { f.take, G.hasLeft(m) }, { f.reply, player and m.senderName ~= nil }, { f.ret, player } }) do
            b[1]:SetEnabled(b[2])
            b[1]:SetAlpha(b[2] and 1 or 0.4)
        end
        f:ClearAllPoints()
        f:SetPoint("LEFT", anchor, "RIGHT", -160, 0)
        f:Show()
        return
    end
    Inbox.read(m)
end

ns.inboxClick = Inbox.rowClick

local function mailTipLines(m)
    GameTooltip:SetText(m.senderName or "?")
    if m.subject and m.subject ~= "" then
        GameTooltip:AddLine(m.subject, 1, 1, 1)
    end
    for _, a in pairs(m.attachments or {}) do
        if not a.takenAt then
            GameTooltip:AddLine((a.quantity or 1) .. " x " .. (a.itemLink or "?"), 1, 1, 1)
        end
    end
    if G.moneyLeft(m) > 0 then
        GameTooltip:AddLine(Logic.money(G.moneyLeft(m)), 1, 1, 1)
    end
    if (m.codCopper or 0) > 0 then
        GameTooltip:AddLine("Cash on Delivery: pay " .. Logic.money(m.codCopper) .. " to take it", 1, 0.5, 0.1)
    end
end

function ns.inboxTip(owner, rec)
    local m = rec.mail
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if rec.link and not rec.letter then
        GameTooltip:SetHyperlink(rec.link)
        return GameTooltip:Show()
    end
    mailTipLines(m)
    if rec.letter then
        GameTooltip:AddLine(rec.letter, 1, 0.95, 0.8, true)
    end
    GameTooltip:AddLine("Right-click: take, reply, return or delete", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function takeNext()
    local q = Inbox.queue
    if not q then
        return
    end
    if not Inbox.here() then
        return Inbox.finish("the mailbox closed")
    end
    local job = table.remove(q, 1)
    if not job then
        return Inbox.finish(nil)
    end
    local i, m = indexOf(job.mailId)
    if i and job.slot then
        if freeSlots() <= KEEP_FREE then
            return Inbox.finish("bags are full")
        end
        TakeInboxItem(i, job.slot)
        Inbox.run.items = Inbox.run.items + 1
    end
    Inbox.run.done = Inbox.run.done + (m and 1 or 0)
    ns.refresh()
    C_Timer.After(STEP, takeNext)
end

function Inbox.finish(reason)
    Inbox.queue, Inbox.collectingKey = nil, nil
    if Inbox.run then
        Inbox.run.reason, Inbox.run.over = reason, true
    end
    ns.refresh()
end

local function startRun(total)
    Inbox.run = { total = total, done = 0, items = 0, money = 0, over = false }
end

function Inbox.collectAll()
    if not Inbox.here() or Inbox.busy() then
        return
    end
    local t = G.totals(Inbox.mails(), time())
    startRun(t.mails - t.cod)
    Inbox.run.startMoney, Inbox.run.startItems = t.money, t.items
    local ok, why = SSD.Collect({ "auction", "own", "player", "game" }, { keepFree = KEEP_FREE }, function(summary)
        Inbox.run.items, Inbox.run.money = summary.items or 0, summary.moneyCopper or 0
        local full = summary.itemsStoppedForSpace
        Inbox.finish(full and "bags are full" or summary.reason)
    end)
    if not ok then
        Inbox.finish(why)
    end
    ns.refresh()
end

function Inbox.collectMatching(query)
    if not Inbox.here() or Inbox.busy() or query == "" then
        return
    end
    local q = {}
    for _, m in ipairs(Inbox.mails()) do
        if G.groupOf(m) ~= "cod" then
            for _, a in pairs(m.attachments or {}) do
                if not a.takenAt and G.matches({ attachments = { a } }, query) then
                    q[#q + 1] = { mailId = m.receivedMailId, slot = a.slotIndex }
                end
            end
        end
    end
    startRun(#q)
    Inbox.queue = q
    takeNext()
end

function Inbox.stop()
    if SSD.IsCollecting() then
        SSD.StopCollect()
    end
    if Inbox.queue then
        Inbox.finish("stopped")
    end
end

function Inbox.busy()
    return (Inbox.queue ~= nil) or SSD.IsCollecting()
end

function Inbox.progress()
    local r = Inbox.run
    if not r then
        return 0, 0
    end
    if Inbox.queue then
        return r.done, r.total
    end
    local t = G.totals(Inbox.mails(), time())
    return math.max(0, r.total - (t.mails - t.cod)), r.total
end

function Inbox.taken()
    local r = Inbox.run
    if not r then
        return 0, 0
    end
    if r.startMoney and not r.over then
        local t = G.totals(Inbox.mails(), time())
        return math.max(0, r.startMoney - t.money), math.max(0, r.startItems - t.items)
    end
    return r.money, r.items
end

SSD.RegisterCallback("InboxChanged", function()
    ns.refresh()
end)
SSD.RegisterCallback("MailboxClosed", function()
    Inbox.queue, Inbox.asking, Inbox.run, Inbox.paid = nil, nil, nil, nil
    ns.inboxOpen, ns.inboxText = {}, {}
    if ns.inboxMenu then
        ns.inboxMenu:Hide()
    end
end)
