local _, ns = ...
local Skin, Icons = ns.Skin, ns.Icons
local Send, P = ns.send, ns.SendPlan

local GOLD = 10000
local ROW_H, LINE_H, PRICE_ROWS = 24, 28, 8
local LABEL_W, BOX_W = 80, 300
local MODES = { { "none", "None" }, { "gold", "Send Gold" }, { "cod", "Cash on Delivery" } }
local OWN_MODES = { { "none", "None" }, { "gold", "Send Gold" } }

local function find(people, key)
    for _, p in ipairs(people or {}) do
        if p.key == key then
            return p
        end
    end
end

function Send.editingPerson()
    return Send.editing and find((Send.people()), Send.editing)
end

local function label(ed, text, y)
    local t = Skin.fs(ed, 12, "dim", "LEFT")
    t:SetPoint("TOPLEFT", ed, "TOPLEFT", 26, y - 5)
    t:SetText(text)
    return t
end

local function textRow(ed, text, y, field)
    label(ed, text, y)
    local box = Skin.textBox(ed, BOX_W, field == "subject" and 64 or 500, 22)
    box:SetPoint("TOPLEFT", ed, "TOPLEFT", 26 + LABEL_W, y)
    box.dumpName = field
    box:SetScript("OnTextChanged", function(self, user)
        local p = user and Send.editingPerson()
        if p then
            P.letter(p)[field] = self:GetText() or ""
        end
    end)
    return box
end

local function goldOf(box)
    return math.max(0, (box:GetNumber() or 0)) * GOLD
end

local function changed()
    ns.refresh()
end

local function onMode(v)
    local p = Send.editingPerson()
    if not p then
        return
    end
    local l = P.letter(p)
    l.mode = v
    if v ~= "gold" then
        l.gold = 0
    end
    Send.fillPrices(p)
    changed()
end

local function goldRow(ed, y)
    label(ed, "Gold", y)
    ed.pick = Skin.dropdown(ed, 150, MODES, onMode)
    ed.ownPick = Skin.dropdown(ed, 150, OWN_MODES, onMode)
    for _, pick in ipairs({ ed.pick, ed.ownPick }) do
        pick.dumpName = "goldOrCashOnDelivery"
        pick:SetPoint("TOPLEFT", ed, "TOPLEFT", 26 + LABEL_W, y)
    end
    ed.gold = Skin.editBox(ed, 80, 6, 22)
    ed.gold:SetPoint("LEFT", ed.pick, "RIGHT", 10, 0)
    ed.gold.dumpName = "gold"
    ed.gold:SetScript("OnTextChanged", function(self, user)
        local p = user and Send.editingPerson()
        if p then
            P.letter(p).gold = goldOf(self)
            changed()
        end
    end)
    ed.goldUnit = Skin.fs(ed, 12, "dim", "LEFT")
    ed.goldUnit:SetPoint("LEFT", ed.gold, "RIGHT", 4, 0)
    ed.goldUnit:SetText("gold")
end

local function priceRow(ed, i, y)
    local r = {}
    r.name = Skin.fs(ed, 12, "text", "LEFT")
    r.name:SetPoint("TOPLEFT", ed, "TOPLEFT", 26, y - 5)
    r.name:SetWidth(200)
    r.sending = Skin.fs(ed, 12, "dim", "RIGHT")
    r.sending:SetPoint("TOPLEFT", ed, "TOPLEFT", 230, y - 5)
    r.sending:SetWidth(80)
    r.price = Skin.editBox(ed, 80, 6, 22)
    r.price:SetPoint("TOPLEFT", ed, "TOPLEFT", 330, y)
    r.price.dumpName = "asks"
    r.price:SetScript("OnTextChanged", function(self, user)
        local p = user and Send.editingPerson()
        local it = p and r.it
        if it then
            P.letter(p).prices[it.row.itemID] = goldOf(self)
            changed()
        end
    end)
    ed.prices[i] = r
end

local function priceTable(ed, y)
    ed.priceHead = CreateFrame("Frame", nil, ed)
    ed.priceHead:SetPoint("TOPLEFT", ed, "TOPLEFT", 0, y)
    ed.priceHead:SetSize(420, 20)
    local sending = Skin.fs(ed.priceHead, 12, "dim", "RIGHT")
    sending:SetPoint("TOPLEFT", ed.priceHead, "TOPLEFT", 230, -2)
    sending:SetWidth(80)
    sending:SetText("Sending")
    local asks = Skin.fs(ed.priceHead, 12, "dim", "LEFT")
    asks:SetPoint("TOPLEFT", ed.priceHead, "TOPLEFT", 336, -2)
    asks:SetText("Asks")
    ed.prices = {}
    for i = 1, PRICE_ROWS do
        priceRow(ed, i, y - 20 - (i - 1) * ROW_H)
    end
end

local function head(ed)
    ed.name = Skin.fs(ed, 13, "text", "LEFT")
    ed.name:SetPoint("TOPLEFT", ed, "TOPLEFT", 10, -8)
    ed.line = Skin.fs(ed, 12, "dim", "LEFT")
    ed.line:SetPoint("LEFT", ed.name, "RIGHT", 12, 0)
    ed.send = Icons.button(ed, "send")
    ed.send:SetPoint("TOPRIGHT", ed, "TOPRIGHT", -10, -2)
    ed.send:SetScript("OnClick", function()
        local p = Send.editingPerson()
        if p then
            Send.start(P.jobs(p))
        end
    end)
    ed.close = Icons.button(ed, "editLetter")
    ed.close:SetPoint("RIGHT", ed.send, "LEFT", -4, 0)
    ed.close:SetScript("OnClick", function()
        Send.edit(Send.editing)
    end)
end

function Send.buildLetter(pane, top)
    local ed = CreateFrame("Frame", nil, pane)
    ed:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -2)
    ed:SetPoint("RIGHT", pane, "RIGHT")
    ed.bg = Skin.tex(ed, "BACKGROUND", "header")
    ed.bg:SetAllPoints()
    head(ed)
    local y = -34
    ed.subject = textRow(ed, "Subject", y, "subject")
    ed.body = textRow(ed, "Message", y - LINE_H, "body")
    goldRow(ed, y - 2 * LINE_H)
    priceTable(ed, y - 3 * LINE_H - 4)
    ed:Hide()
    Send.letterFrame = ed
end

function Send.fillPrices(p)
    local ed, l = Send.letterFrame, P.letter(p)
    for i, r in ipairs(ed.prices) do
        local it = l.mode == "cod" and p.items[i] or nil
        r.it = it
        if it then
            local stacks = P.stacksOf(it)
            r.name:SetText(P.itemName(it.row))
            r.sending:SetText(stacks > 1 and (stacks .. " stacks") or ("x" .. it.give))
            r.price:SetText(tostring(math.floor(P.price(it, l) / GOLD)))
        end
    end
end

local function fill(p)
    local ed, l = Send.letterFrame, P.letter(p)
    ed.subject:SetText(l.subject or "")
    ed.body:SetText(l.body or "")
    ed.pick:SetValue(l.mode)
    ed.ownPick:SetValue(l.mode)
    ed.gold:SetText(l.gold > 0 and tostring(math.floor(l.gold / GOLD)) or "")
    Send.fillPrices(p)
end

function Send.edit(key)
    if Send.run and Send.run.over then
        Send.run = nil
    end
    if Send.editing == key then
        Send.editing = nil
    else
        Send.editing = key
        local p = Send.editingPerson()
        if p then
            fill(p)
        end
    end
    ns.refresh()
end

local function anchorList(ed, shown)
    local holder = Send.holder
    holder:ClearAllPoints()
    holder:SetPoint("TOPLEFT", shown and ed or Send.top, "BOTTOMLEFT", 0, -2)
    holder:SetPoint("BOTTOMRIGHT", Send.pane, "BOTTOMRIGHT", 0, 0)
end

local function layout(ed, p, l)
    local cod = l.mode == "cod"
    ed.pick:SetShown(not p.own)
    ed.ownPick:SetShown(p.own)
    ed.gold:SetShown(l.mode == "gold")
    ed.goldUnit:SetShown(l.mode == "gold")
    ed.priceHead:SetShown(cod)
    local rows = 0
    for _, r in ipairs(ed.prices) do
        local on = cod and r.it ~= nil
        rows = rows + (on and 1 or 0)
        r.name:SetShown(on)
        r.sending:SetShown(on)
        r.price:SetShown(on)
    end
    ed:SetHeight(34 + 3 * LINE_H + (cod and (24 + rows * ROW_H) or 0) + 6)
end

function Send.paintLetter(people)
    local ed = Send.letterFrame
    local p = Send.editing and find(people, Send.editing)
    if Send.editing and not p then
        Send.editing = nil
    end
    local shown = p ~= nil and not Send.busy() and not (Send.run and Send.run.over)
    ed:SetShown(shown)
    anchorList(ed, shown)
    if not shown then
        return
    end
    local l = P.letter(p)
    if p.own and l.mode == "cod" then
        l.mode = "none"
    end
    ed.name:SetText(Send.personName(p))
    ed.line:SetText(P.line(p))
    local off = not Send.here() and "At the mailbox." or false
    Icons.dim(ed.send, off, off)
    layout(ed, p, l)
end
