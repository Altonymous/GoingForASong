local _, ns = ...
local COIN = {
    g = "Interface\\MoneyFrame\\UI-GoldIcon",
    s = "Interface\\MoneyFrame\\UI-SilverIcon",
    c = "Interface\\MoneyFrame\\UI-CopperIcon",
}
local Logic, Skin = ns.Logic, ns.Skin

local SSD = SignedSealedDelivered.API
local PAD, W = 12, 280
local SLOTS, SLOT_W = 12, 38
local POSTAGE = 30

local function buildTo(p)
    local toLabel = Skin.fs(p, 12, "dim", "LEFT")
    toLabel:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -14)
    toLabel:SetText("To")
    p.to = Skin.textBox(p, W - PAD * 2 - 40, 48, 24)
    p.to:SetPoint("LEFT", toLabel, "LEFT", 40, 0)
    p.to:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        p.suggest:Hide()
    end)
    p.to:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        p.suggest:Hide()
    end)
    p.to:SetScript("OnTextChanged", function(self, typed)
        if typed then
            ns.suggestNames(p, self:GetText())
        end
        ns.paintMailPanel()
    end)
    p.suggest = CreateFrame("Frame", nil, p)
    p.suggest:SetFrameStrata("FULLSCREEN_DIALOG")
    p.suggest:SetPoint("TOPLEFT", p.to, "BOTTOMLEFT", 0, -2)
    p.suggest:SetWidth(W - PAD * 2 - 40)
    local sbg = Skin.tex(p.suggest, "BACKGROUND", "field")
    sbg:SetAllPoints()
    Skin.border(p.suggest)
    p.suggest.rows = {}
    p.suggest:Hide()
    return toLabel
end

local function mailSlot(p, i)
    local b = CreateFrame("Button", nil, p)
    b:SetSize(SLOT_W, SLOT_W)
    b:SetPoint(
        "TOPLEFT",
        p.what,
        "BOTTOMLEFT",
        ((i - 1) % 6) * (SLOT_W + 4),
        -10 - math.floor((i - 1) / 6) * (SLOT_W + 4)
    )
    b.bg = Skin.tex(b, "BACKGROUND", "field")
    b.bg:SetAllPoints()
    Skin.border(b)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.count = Skin.fs(b, 11, "text", "RIGHT")
    b.count:SetPoint("BOTTOMRIGHT", -2, 2)
    b:SetScript("OnClick", function(self)
        if self.item then
            ns.takeOutOfMail(self.item)
        end
    end)
    b:SetScript("OnEnter", function(self)
        if not self.item then
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.item.link then
            GameTooltip:SetHyperlink(self.item.link)
        end
        GameTooltip:AddLine("Click to take it out of this mail. It stays queued for the next.", 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    return b
end

local function coinBox(p, coin, x)
    local eb = Skin.editBox(p, coin[2], coin[3], 22)
    eb:SetPoint("TOPLEFT", p.moneyBtn, "BOTTOMLEFT", x, -8)
    eb:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
    end)
    eb:SetScript("OnTextChanged", function()
        ns.paintMailPanel()
    end)
    local up = Skin.steps(eb, function(d)
        local total = math.max(0, math.min(ns.mailCoins(p) + d * coin[4], 999999 * 10000 + 9999))
        local g, sv, c = Logic.splitCopper(total)
        for j, n in ipairs({ g, sv, c }) do
            p.coins[j]:ClearFocus()
            p.coins[j]:SetText(n > 0 and tostring(n) or "")
        end
        ns.paintMailPanel()
    end)
    local u = p:CreateTexture(nil, "OVERLAY")
    u:SetSize(13, 13)
    u:SetTexture(COIN[coin[1]])
    u:SetPoint("LEFT", up, "RIGHT", 4, 0)
    return eb
end

local function buildMoney(p)
    p.moneyBtn = Skin.button(p, "Send money", 110, 20, 11)
    p.moneyBtn:SetPoint("TOPLEFT", p.postage, "BOTTOMLEFT", 0, -12)
    p.codBtn = Skin.button(p, "COD", 60, 20, 11)
    p.codBtn:SetPoint("LEFT", p.moneyBtn, "RIGHT", 6, 0)
    p.moneyBtn:SetScript("OnClick", function()
        p.cod = false
        ns.paintMailPanel()
    end)
    p.codBtn:SetScript("OnClick", function()
        if p.codAllowed then
            p.cod = true
            ns.paintMailPanel()
        end
    end)
    p.coins = {}
    local x = 0
    for i, coin in ipairs({ { "g", 60, 6, 10000 }, { "s", 36, 2, 100 }, { "c", 36, 2, 1 } }) do
        p.coins[i] = coinBox(p, coin, x)
        x = x + coin[2] + 16 + 18
    end
end

local function buildFoot(p)
    p.moneyNote = Skin.fs(p, 11, "dim", "LEFT")
    p.moneyNote:SetPoint("TOPLEFT", p.coins[1], "BOTTOMLEFT", 0, -6)
    p.moneyNote:SetWidth(W - PAD * 2)
    p.status = Skin.fs(p, 11, "dim", "LEFT")
    p.status:SetPoint("TOPLEFT", p.moneyNote, "BOTTOMLEFT", 0, -10)
    p.status:SetWidth(W - PAD * 2)
    p.skip = Skin.button(p, "Skip", W - PAD * 2, 22)
    p.skip:SetPoint("BOTTOMLEFT", PAD, PAD + 16)
    p.next = Skin.fs(p, 11, "dim", "CENTER")
    p.next:SetPoint("TOPLEFT", p.skip, "BOTTOMLEFT", 0, -4)
    p.next:SetPoint("TOPRIGHT", p.skip, "BOTTOMRIGHT", 0, -4)
    p.send = Skin.button(p, "Send", W - PAD * 2, 36, 15)
    p.send:SetPoint("BOTTOMLEFT", p.skip, "TOPLEFT", 0, 6)
    p.send:SetScript("OnClick", function()
        ns.sendMailNow()
    end)
    p.skip:SetScript("OnClick", function()
        ns.mailSkip = (ns.mailSkip or 0) + 1
        ns.paintMailPanel()
    end)
end

local function panel()
    if ns.mailPanel then
        return ns.mailPanel
    end
    local bags = ns.bags
    local p = CreateFrame("Frame", "GoingForASongMailPanel", bags.frame)
    p:SetWidth(W)
    Skin.panel(p)
    Skin.accentLine(p)
    p.title = Skin.fs(p, 15, "text", "LEFT")
    p.title:SetPoint("TOPLEFT", PAD, -PAD)
    p.title:SetText("Send mail")
    local toLabel = buildTo(p)
    p.why = Skin.fs(p, 11, "dim", "LEFT")
    p.why:SetPoint("TOPLEFT", toLabel, "BOTTOMLEFT", 0, -14)
    p.why:SetWidth(W - PAD * 2)
    p.what = Skin.fs(p, 12, "text", "LEFT")
    p.what:SetPoint("TOPLEFT", p.why, "BOTTOMLEFT", 0, -12)
    p.what:SetWidth(W - PAD * 2)
    p.slots = {}
    for i = 1, SLOTS do
        p.slots[i] = mailSlot(p, i)
    end
    p.more = Skin.fs(p, 11, "dim", "LEFT")
    p.more:SetPoint("TOPLEFT", p.slots[7], "BOTTOMLEFT", 0, -4)
    p.postage = Skin.fs(p, 12, "text", "LEFT")
    p.postage:SetPoint("TOPLEFT", p.more, "BOTTOMLEFT", 0, -8)
    buildMoney(p)
    buildFoot(p)
    p:Hide()
    ns.mailPanel = p
    ns.activity.adopt(p, "mail", "Send")
    return p
end

local function sendable()
    local out = {}
    if ns.mailReply then
        out[1] = { name = ns.mailReply, reply = true, items = {}, count = 0 }
    end
    for _, g in ipairs(ns.bags.mailGroups or {}) do
        if g.name and g.count > 0 then
            out[#out + 1] = g
        end
    end
    return out
end

ns.mailOut, ns.mailExtra = {}, {}
local function groupKey(g)
    return (g.forPost and "post:" or g.reply and "reply:" or "") .. SSD.NameKey(g.name)
end

local function asSent(g)
    local key = groupKey(g)
    local out, extra = ns.mailOut[key] or {}, ns.mailExtra[key] or {}
    local items, count, seen = {}, 0, {}
    for _, it in ipairs(g.items) do
        if not out[it.row.itemID] then
            items[#items + 1] = it
            count = count + it.give
            seen[it.row.itemID] = true
        end
    end
    for _, it in ipairs(extra) do
        if not seen[it.row.itemID] and not out[it.row.itemID] then
            items[#items + 1] = it
            count = count + it.give
        end
    end
    return { name = g.name, forPost = g.forPost, reply = g.reply, items = items, count = count, key = key }
end
ns.mailAsSent = asSent

local function current()
    local list = sendable()
    if #list == 0 then
        return nil, list
    end
    local i = ((ns.mailSkip or 0) % #list) + 1
    return asSent(list[i]), list, i
end

function ns.takeOutOfMail(item)
    local g = current()
    if not g then
        return
    end
    ns.mailOut[g.key] = ns.mailOut[g.key] or {}
    ns.mailOut[g.key][item.itemID] = true
    ns.paintMailPanel()
end

function ns.attachToCurrentMail(e)
    local g = current()
    if not g then
        return ns.notice("Pick who gets a mail first: Mail on an item asks who.")
    end
    local row = ns.stackedRow(e)
    local free = ns.bags.mailFree(row)
    if free <= 0 or e.bound then
        return ns.notice("Nothing of it can be mailed.")
    end
    if ns.mailOut[g.key] then
        ns.mailOut[g.key][e.itemID] = nil
    end
    ns.mailExtra[g.key] = ns.mailExtra[g.key] or {}
    for _, it in ipairs(ns.mailExtra[g.key]) do
        if it.row.itemID == e.itemID then
            return ns.paintMailPanel()
        end
    end
    table.insert(ns.mailExtra[g.key], { row = row, give = free, short = 0 })
    ns.paintMailPanel()
end

local function whyFor(name, forPost, reply)
    if reply then
        return "Reply to " .. name .. ". Right-click items in your bags to put them in."
    end
    if forPost then
        return "Your auction character, to post what you queued for Auction."
    end
    if ns.isOwnCharacter(name) then
        return name .. ", your character."
    end
    return "Picked for these items. Change it here for this mail only."
end

local function paintEmpty(p)
    for _, b in ipairs(p.slots) do
        b.item = nil
        b.icon:SetTexture(nil)
        b.count:SetText("")
    end
    p.more:SetText("")
    p.title:SetText("Send mail")
    p.to:SetText("")
    p.why:SetText("Nothing queued for Mail has someone picked. Mail on an item asks who.")
    p.what:SetText("")
    p.postage:SetText("")
    p.next:SetText("")
    p.send:SetEnabled(false)
    p.send:SetAlpha(0.4)
    p.status:SetText(ns.mailSending and "Sending..." or (p.lastWhy or ""))
end

local function plannedSlots(g)
    local stacks, planned = 0, {}
    for _, it in ipairs(g.items) do
        if it.give > 0 then
            for _, s in ipairs(ns.mailPlan(it.row, it.give)) do
                stacks = stacks + 1
                planned[#planned + 1] = s
            end
        end
    end
    return stacks, planned
end

local function paintSlots(p, planned, stacks)
    for n, b in ipairs(p.slots) do
        local s = planned[n]
        b.item = s
        b.icon:SetTexture(s and (s.icon or (C_Item.GetItemIconByID and C_Item.GetItemIconByID(s.itemID))) or nil)
        b.count:SetText(s and s.take > 1 and s.take or "")
    end
    p.more:SetText(
        stacks > SLOTS
                and ("and " .. (stacks - SLOTS) .. " more in the next mail" .. (stacks > 2 * SLOTS and "s" or ""))
            or ""
    )
end

local function paintSummary(p, g, list, i, stacks)
    local mails = math.max(1, math.ceil(stacks / 12))
    p.title:SetText("Send mail" .. (#list > 1 and ("  |cff8898a8" .. i .. " of " .. #list .. "|r") or ""))
    p.why:SetText(whyFor(g.name, g.forPost, g.reply))
    p.what:SetText(
        g.count
            .. (g.count == 1 and " item" or " items")
            .. " in "
            .. stacks
            .. (stacks == 1 and " stack, " or " stacks, ")
            .. mails
            .. (mails == 1 and " mail" or " mails")
            .. "\n|cff8898a8"
            .. ns.mailSubject(g)
            .. "|r"
    )
    p.postage:SetText(
        "Postage  " .. Logic.money(POSTAGE * stacks) .. "  |cff8898a8(" .. Logic.plainMoney(POSTAGE) .. " per stack)|r"
    )
    local after = list[(i % #list) + 1]
    p.next:SetText(
        #list > 1
                and after
                and ("Next: " .. after.name .. ", " .. after.count .. (after.count == 1 and " item" or " items"))
            or ""
    )
end

local function paintMoney(p, to)
    p.codAllowed = not ns.isOwnCharacter(to)
    if not p.codAllowed then
        p.cod = false
    end
    p.moneyBtn:SetAlpha(p.cod and 0.6 or 1)
    p.codBtn:SetAlpha(not p.codAllowed and 0.3 or (p.cod and 1 or 0.6))
    p.moneyNote:SetText(
        p.cod and "COD: they pay this to open it."
            or (
                p.codAllowed and "Sent with the mail. COD: they pay to open it instead."
                or "Sent with the mail. COD is off for your own characters."
            )
    )
end

local function paintSend(p, g, to)
    local cant = ns.cannotGetMail(to)
    local busy = ns.mailSending ~= nil
    local ok = not busy and not cant and g.count > 0
    p.send:SetEnabled(ok)
    p.send:SetAlpha(ok and 1 or 0.4)
    p.status:SetText(cant and ("|cffff6060" .. cant .. "|r") or busy and "Sending..." or (p.lastWhy or ""))
end

function ns.paintMailPanel()
    local bags = ns.bags
    local show = bags.frame and bags.frame:IsShown() and ns.where() == "mail"
    if not show then
        if ns.mailPanel then
            ns.mailPanel:Hide()
        end
        return
    end
    local p = panel()
    p:Show()
    local g, list, i = current()
    if not g then
        paintEmpty(p)
        return
    end
    if p.group ~= g.name then
        p.group = g.name
        p.to:SetText(g.name)
    end
    local stacks, planned = plannedSlots(g)
    paintSlots(p, planned, stacks)
    paintSummary(p, g, list, i, stacks)
    local to = p.to:GetText():gsub("^%s+", ""):gsub("%s+$", "")
    paintMoney(p, to)
    paintSend(p, g, to)
end

function ns.sendMailNow()
    local p = panel()
    local g = current()
    if not g or ns.mailSending then
        return
    end
    local to = p.to:GetText():gsub("^%s+", ""):gsub("%s+$", "")
    local copper = ns.mailCoins(p)
    local id, why = ns.sendGroup(g, to, p.cod and copper or 0, not p.cod and copper or 0)
    if id then
        for _, eb in ipairs(p.coins) do
            eb:SetText("")
        end
    end
    p.lastWhy = why
    if id then
        ns.mailSending, p.sentKey = id, g.key
    end
    if not id and why then
        ns.alert(why)
    end
    ns.paintMailPanel()
end

SSD.RegisterCallback("RunFinished", function(sendRunId, how, reason)
    if ns.mailSending ~= sendRunId then
        return
    end
    ns.mailSending = nil
    local sentKey = ns.mailPanel and ns.mailPanel.sentKey
    if sentKey then
        ns.mailOut[sentKey], ns.mailExtra[sentKey] = nil, nil
    end
    if how == "done" and sentKey and sentKey:find("^reply:") then
        ns.mailReply = nil
    end
    if ns.mailPanel then
        ns.mailPanel.lastWhy = how == "done" and "Sent." or (reason or "Stopped.")
        ns.mailPanel.group = nil
    end
    ns.refresh()
end)

SSD.RegisterCallback("MailboxClosed", function()
    ns.mailSkip, ns.mailSending, ns.mailReply = nil, nil, nil
    ns.mailOut, ns.mailExtra = {}, {}
    if ns.mailPanel then
        ns.mailPanel.lastWhy, ns.mailPanel.group = nil, nil
    end
end)

function ns.replyTo(name)
    if not name or name == "" then
        return
    end
    ns.mailReply, ns.mailSkip = name, 0
    if ns.mailPanel then
        ns.mailPanel.group = nil
    end
    if ns.activity then
        ns.activity.show("mail", "Send")
    end
    ns.refresh()
end

function ns.mailCoins(p)
    local g, sv, c = p.coins[1]:GetNumber(), p.coins[2]:GetNumber(), p.coins[3]:GetNumber()
    return (g or 0) * 10000 + (sv or 0) * 100 + (c or 0)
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

function ns.suggestNames(p, typed)
    local box = p.suggest
    typed = (typed or ""):lower()
    if typed == "" then
        return box:Hide()
    end
    local shown = 0
    for _, c in ipairs(candidates()) do
        if shown >= 5 then
            break
        end
        if c.name:lower():sub(1, #typed) == typed then
            shown = shown + 1
            local b = box.rows[shown]
            if not b then
                b = Skin.button(box, "", W - PAD * 2 - 44, 20, 11)
                b.text:ClearAllPoints()
                b.text:SetPoint("LEFT", 6, 0)
                b.why = Skin.fs(b, 11, "dim", "RIGHT")
                b.why:SetPoint("RIGHT", -6, 0)
                b:SetPoint("TOPLEFT", 2, -2 - (shown - 1) * 22)
                b:SetScript("OnClick", function(self)
                    p.to:SetText(self.name)
                    box:Hide()
                    ns.paintMailPanel()
                end)
                box.rows[shown] = b
            end
            b.name = c.name
            b.text:SetText(c.name)
            b.why:SetText(c.why)
            b:Show()
        end
    end
    for i = shown + 1, #box.rows do
        box.rows[i]:Hide()
    end
    box:SetHeight(4 + shown * 22)
    box:SetShown(shown > 0)
end
