local _, ns = ...
local Logic, Skin = ns.Logic, ns.Skin

local SSD = SignedSealedDelivered.API
local PAD, W = 12, 280
local STEP, KEEP_FREE = 0.4, 2
local LETTER = "Interface\\Icons\\INV_Letter_15"
local KIND_LABEL = {}
for _, k in ipairs(Logic.INBOX_KINDS) do KIND_LABEL[k[1]] = k[2] end
local FILTERS = { { nil, "All" }, { "sold", "Sold" }, { "expired", "Expired" }, { "won", "Won" }, { "players", "Players" },
    { "cod", "COD" }, { "game", "Game" } }

local function inbox() return SSD.GetInbox() or {} end

-- Opened mails by receivedMailId, and their text once read: reading it marks the mail read, so only on opening.
ns.inboxOpen, ns.inboxText = {}, {}

local function indexOf(id)
    for i, m in ipairs(inbox()) do if m.receivedMailId == id then return i, m end end
end

local function canReply(m)
    local i = indexOf(m.receivedMailId)
    if i and GetInboxHeaderInfo then return (select(12, GetInboxHeaderInfo(i))) and true or false end
end

local function kindOf(m) return Logic.inboxKind(m, canReply(m)) end

local function freeSlots()
    local n = 0
    for bag = 0, NUM_BAG_SLOTS or 4 do n = n + (C_Container.GetContainerNumFreeSlots(bag) or 0) end
    return n
end

local function daysLeft(m, now)
    local d = math.floor(((m.expiresAt or now) - now) / 86400)
    local text = math.max(0, d) .. "d left"
    return d < 3 and ("|cffff6060" .. text .. "|r") or text
end

local function firstItem(m)
    for _, a in pairs(m.attachments or {}) do if not a.takenAt then return a end end
end

-- the Inbox view's rows: a header per kind, then its mails, each as a history-style row
function ns.inboxRows(query)
    local now, byKind = time(), {}
    for _, m in ipairs(inbox()) do
        local k = kindOf(m)
        if ns.inboxFilter == nil or ns.inboxFilter == k then
            local label = (m.senderName or "") .. "  " .. (m.subject or "")
            if query == "" or Logic.matches(query, label, "") then
                byKind[k] = byKind[k] or {}
                table.insert(byKind[k], m)
            end
        end
    end
    local out = {}
    for _, k in ipairs(Logic.INBOX_KINDS) do
        local list = byKind[k[1]]
        if list then
            out[#out + 1] = { kind = "parent", node = { key = "gfas:inbox:" .. k[1], name = k[2], children = {} },
                count = #list, depth = 0, section = true }
            for _, m in ipairs(list) do
                local a = firstItem(m)
                local name, _, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(a and a.itemLink or 0)
                local left = Logic.attachmentsLeft(m)
                local cod = (m.codCopper or 0) > 0 and ("pay " .. Logic.plainMoney(m.codCopper) .. "  ") or ""
                local open = ns.inboxOpen[m.receivedMailId]
                out[#out + 1] = { kind = "log", mail = m, t = m.expiresAt or now, icon = icon or LETTER,
                    quality = quality or 1, link = a and a.itemLink,
                    name = (open and "- " or "+ ") .. (m.senderName or "?") .. "  |cff8898a8" .. (m.subject or "") .. "|r",
                    count = left > 0 and left or nil, how = cod .. daysLeft(m, now),
                    gold = m.moneyLeftCopper or m.moneyCopper or 0 }
                if open then
                    local text = ns.inboxText[m.receivedMailId]
                    if text and text ~= "" then
                        out[#out + 1] = { kind = "log", mail = m, letter = text, t = m.expiresAt or now, icon = LETTER,
                            quality = 1, indent = 20, name = "|cffd8d0b8" .. text:gsub("%s+", " ") .. "|r", how = "" }
                    end
                    for _, att in pairs(m.attachments or {}) do
                        if not att.takenAt then
                            local aName, _, aQuality, _, _, _, _, _, _, aIcon = C_Item.GetItemInfo(att.itemLink or 0)
                            out[#out + 1] = { kind = "log", mail = m, attachment = att, t = m.expiresAt or now,
                                icon = aIcon or LETTER, quality = aQuality or 1, link = att.itemLink, indent = 20,
                                name = aName or att.itemLink or "?", count = att.quantity, how = "" }
                        end
                    end
                end
            end
        end
    end
    return out
end

-- Takes one thing from a mail per moment, as the game allows, then calls back with whether the mail is done.
local taking

local function stopTaking(why)
    taking = nil
    if why and ns.inboxPanel then ns.inboxPanel.lastWhy = why end
    ns.refresh()
end

local function step()
    if not taking then return end
    if not SSD.IsMailboxOpen() then return stopTaking() end
    local id = taking.ids[taking.at]
    if not id then return stopTaking("Done.") end
    local i, m = indexOf(id)
    local money = m and (m.moneyLeftCopper or m.moneyCopper or 0) or 0
    local a = m and firstItem(m)
    if not m or (money == 0 and not a) then
        taking.at = taking.at + 1
        return C_Timer.After(STEP, step)
    end
    if money > 0 then
        TakeInboxMoney(i)
    elseif freeSlots() <= KEEP_FREE then
        return stopTaking("Stopped with " .. KEEP_FREE .. " bag slots left.")
    else
        TakeInboxItem(i, a.slotIndex)
    end
    C_Timer.After(STEP, step)
end

local function takeOne(m, a)
    local i = indexOf(m.receivedMailId)
    if not i or a.takenAt then return end
    if freeSlots() <= KEEP_FREE then return stopTaking("Stopped with " .. KEEP_FREE .. " bag slots left.") end
    TakeInboxItem(i, a.slotIndex)
end

local function take(mails)
    local ids = {}
    for _, m in ipairs(mails) do ids[#ids + 1] = m.receivedMailId end
    if #ids == 0 then return end
    taking = { ids = ids, at = 1 }
    step()
end

function ns.openAllMail(kind) take(Logic.openAllPlan(inbox(), kind, canReply)) end

if StaticPopupDialogs then
    StaticPopupDialogs["GOINGFORASONG_COD"] = {
        text = "%s", button1 = ACCEPT, button2 = CANCEL, timeout = 0, whileDead = 1, hideOnEscape = 1,
        OnAccept = function(_, data)
            if data and data.attachment then return takeOne(data.mail, data.attachment) end
            if data then take({ data.mail }) end
        end,
    }
    StaticPopupDialogs["GOINGFORASONG_DELETE_MAIL"] = {
        text = "%s", button1 = DELETE, button2 = CANCEL, timeout = 0, whileDead = 1, hideOnEscape = 1,
        OnAccept = function(_, data)
            local i = data and indexOf(data.receivedMailId)
            if i then DeleteInboxItem(i) end
        end,
    }
end

-- a COD asks first, saying what it costs
local function askOrTake(m, a)
    if (m.codCopper or 0) > 0 then
        local what = (a or firstItem(m) or {}).itemLink or "it"
        if StaticPopup_Show then
            StaticPopup_Show("GOINGFORASONG_COD", "Pay " .. Logic.plainMoney(m.codCopper) .. " to " .. (m.senderName or "?")
                .. " for " .. what .. "?", nil, { mail = m, attachment = a })
        end
        return
    end
    if a then return takeOne(m, a) end
    take({ m })
end

-- mail from the auction house or the game cannot be answered or sent back
local function fromPlayer(m)
    local k = kindOf(m)
    return k == "players" or k == "cod"
end

local function deleteMail(m)
    local full = Logic.attachmentsLeft(m) > 0 or (m.moneyLeftCopper or 0) > 0
    if full and StaticPopup_Show then
        return StaticPopup_Show("GOINGFORASONG_DELETE_MAIL", "Delete the mail from " .. (m.senderName or "?")
            .. "? It still holds something, and it cannot be got back.", nil, m)
    end
    local i = indexOf(m.receivedMailId)
    if i then DeleteInboxItem(i) end
end

local function menu()
    if ns.inboxMenu then return ns.inboxMenu end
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
        b:SetScript("OnClick", function() f:Hide(); fn(f.mail) end)
        return b
    end
    f.take = item("Take", -8, function(m) askOrTake(m) end)
    f.reply = item("Reply", -32, function(m) ns.replyTo(m.senderName) end)
    f.ret = item("Return to sender", -56, function(m)
        local i = indexOf(m.receivedMailId)
        if i then ReturnInboxItem(i) end
    end)
    f.del = item("Delete", -80, deleteMail)
    f.cancel = item("Cancel", -104, function() end)
    f:Hide()
    ns.inboxMenu = f
    return f
end

local function toggleOpen(m)
    local id = m.receivedMailId
    if ns.inboxOpen[id] then
        ns.inboxOpen[id] = nil
    else
        ns.inboxOpen[id] = true
        local i = indexOf(id)
        if i and ns.inboxText[id] == nil and GetInboxText then ns.inboxText[id] = GetInboxText(i) or "" end
    end
    ns.refresh()
end

-- Left-click opens the mail under its row, or takes the one attachment clicked; right-click offers the rest.
function ns.inboxClick(rec, button, anchor)
    local m = rec.mail
    if button == "RightButton" then
        local f = menu()
        f.mail = m
        local player = fromPlayer(m)
        local has = Logic.attachmentsLeft(m) > 0 or (m.moneyLeftCopper or 0) > 0
        for _, b in ipairs({ { f.take, has }, { f.reply, player and m.senderName ~= nil }, { f.ret, player } }) do
            b[1]:SetEnabled(b[2])
            b[1]:SetAlpha(b[2] and 1 or 0.4)
        end
        f:ClearAllPoints()
        f:SetPoint("LEFT", anchor, "RIGHT", -160, 0)
        f:Show()
        return
    end
    if rec.attachment then return askOrTake(m, rec.attachment) end
    if rec.letter then return end
    toggleOpen(m)
end

function ns.inboxTip(owner, rec)
    local m = rec.mail
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if rec.attachment and rec.link then
        GameTooltip:SetHyperlink(rec.link)
        GameTooltip:AddLine((m.codCopper or 0) > 0 and "Click: pay and take this, asks first" or "Click: take just this", 0.6, 0.6, 0.6)
        return GameTooltip:Show()
    end
    GameTooltip:SetText(m.senderName or "?")
    if m.subject and m.subject ~= "" then GameTooltip:AddLine(m.subject, 1, 1, 1) end
    for _, a in pairs(m.attachments or {}) do
        if not a.takenAt then GameTooltip:AddLine((a.quantity or 1) .. " x " .. (a.itemLink or "?"), 1, 1, 1) end
    end
    if (m.moneyLeftCopper or 0) > 0 then GameTooltip:AddLine(Logic.money(m.moneyLeftCopper), 1, 1, 1) end
    if (m.codCopper or 0) > 0 then GameTooltip:AddLine("COD: pay " .. Logic.money(m.codCopper) .. " to open", 1, 0.5, 0.1) end
    if rec.letter then
        GameTooltip:AddLine(rec.letter, 1, 0.95, 0.8, true)
    else
        GameTooltip:AddLine("Click: open it, shows its text and what it holds", 0.6, 0.6, 0.6)
    end
    GameTooltip:AddLine("Right-click: take, reply, return or delete", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function panel()
    if ns.inboxPanel then return ns.inboxPanel end
    local bags = ns.bags
    local p = CreateFrame("Frame", "GoingForASongInboxPanel", bags.frame)
    p:SetWidth(W)
    p:SetPoint("TOPLEFT", bags.frame, "TOPRIGHT", 4, 0)
    p:SetPoint("BOTTOMLEFT", bags.frame, "BOTTOMRIGHT", 4, 0)
    p:EnableMouse(true)
    local bg = Skin.tex(p, "BACKGROUND", "bg")
    bg:SetAllPoints()
    Skin.border(p)
    p.title = Skin.fs(p, 15, "text", "LEFT")
    p.title:SetPoint("TOPLEFT", PAD, -PAD)
    p.title:SetText("Inbox")
    p.summary = Skin.fs(p, 12, "text", "LEFT")
    p.summary:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -8)
    p.summary:SetWidth(W - PAD * 2)
    p.filters = {}
    for i, f in ipairs(FILTERS) do
        local b = Skin.button(p, "", 80, 20, 11)
        b:SetPoint("TOPLEFT", PAD + ((i - 1) % 3) * 86, -70 - math.floor((i - 1) / 3) * 24)
        b.kind = f[1]
        b:SetScript("OnClick", function(self)
            ns.inboxFilter = self.kind
            ns.refresh()
        end)
        p.filters[i] = b
    end
    p.openAll = Skin.button(p, "Open All", W - PAD * 2, 30, 14)
    p.openAll:SetPoint("TOPLEFT", PAD, -154)
    p.openAll:SetScript("OnClick", function() ns.openAllMail(nil) end)
    p.matching = Skin.button(p, "Take Matching", W - PAD * 2, 22)
    p.matching:SetPoint("TOPLEFT", p.openAll, "BOTTOMLEFT", 0, -6)
    p.matching:SetScript("OnClick", function() ns.openAllMail(ns.inboxFilter) end)
    p.note = Skin.fs(p, 11, "dim", "LEFT")
    p.note:SetPoint("TOPLEFT", p.matching, "BOTTOMLEFT", 0, -10)
    p.note:SetWidth(W - PAD * 2)
    p:Hide()
    ns.inboxPanel = p
    return p
end

function ns.paintInboxPanel()
    local bags = ns.bags
    local show = bags.frame and bags.frame:IsShown() and SSD.IsMailboxOpen() and bags.state().area == "gfas:inbox"
    if not show then
        if ns.inboxPanel then ns.inboxPanel:Hide() end
        return
    end
    local p = panel()
    p:Show()
    local mails = inbox()
    local n, soon, money = Logic.inboxSummary(mails, time())
    p.summary:SetText(n .. (n == 1 and " mail" or " mails") .. ", " .. soon .. " expire within 3 days, "
        .. Logic.money(money) .. " to collect")
    local counts = {}
    for _, m in ipairs(mails) do local k = kindOf(m); counts[k] = (counts[k] or 0) + 1 end
    for i, b in ipairs(p.filters) do
        local f = FILTERS[i]
        b.text:SetText(f[2] .. " " .. (f[1] and (counts[f[1]] or 0) or n))
        b:SetAlpha(ns.inboxFilter == f[1] and 1 or 0.6)
    end
    p.matching:SetEnabled(ns.inboxFilter ~= nil)
    p.matching:SetAlpha(ns.inboxFilter ~= nil and 1 or 0.4)
    p.note:SetText(taking and "Taking..." or (p.lastWhy or ("Never pays a COD, and leaves letters with only text unread. "
        .. "Stops with " .. KEEP_FREE .. " bag slots left.")))
end

-- Inbox is picked on opening when anything is waiting; the inbox is read a moment after the mailbox opens, so the
-- first read can still move the window from Mail to Inbox.
SSD.RegisterCallback("MailboxOpened", function() ns.inboxOpenedAt = GetTime() end)
SSD.RegisterCallback("InboxChanged", function()
    local bags = ns.bags
    if ns.inboxOpenedAt and GetTime() - ns.inboxOpenedAt < 3 and #inbox() > 0 and bags.state().area == "gfas:mail" then
        bags.state().area = "gfas:inbox"
    end
    ns.inboxOpenedAt = nil
    if taking == nil then ns.refresh() end
end)
SSD.RegisterCallback("MailboxClosed", function()
    taking, ns.inboxFilter, ns.inboxOpenedAt = nil, nil, nil
    ns.inboxOpen, ns.inboxText = {}, {}
    if ns.inboxPanel then ns.inboxPanel.lastWhy = nil end
    if ns.inboxMenu then ns.inboxMenu:Hide() end
end)

-- The game's mail window is only made invisible: the mail library counts the mailbox as open while it is shown,
-- and hiding or reparenting it would run its OnHide, which closes the mailbox.
local function gameMailHidden()
    local o = ns.db and ns.db() and ns.db().opts or {}
    return o.hideGameMail ~= false and o.mailOffer ~= false
end

function ns.applyGameMail()
    local f = _G.MailFrame
    if not (f and f.SetAlpha) then return end
    local hide = gameMailHidden() and f:IsShown()
    f:SetAlpha(hide and 0 or 1)
    f:SetScale(hide and 0.001 or 1)
end

if _G.MailFrame and MailFrame.HookScript then
    MailFrame:HookScript("OnShow", function() C_Timer.After(0, ns.applyGameMail) end)
    MailFrame:HookScript("OnHide", function() MailFrame:SetAlpha(1); MailFrame:SetScale(1) end)
end
