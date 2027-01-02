local _, ns = ...
local Skin, Icons = ns.Skin, ns.Icons
local Inbox, G = ns.inbox, ns.InboxLogic

Inbox.ADDON_PAGE = "https://www.curseforge.com/projects/1854239"
local AT_MAIL = "At the mailbox."
local TOP_H = 104
local FIRST_LINE = "New mail shows here when it arrives. To mail something, use the Send tab."
local AUTHOR = "Made by Saiba_Samurai. Updates and feedback on the addon's page."

local function fs(parent, size, role, anchor, y)
    local t = Skin.fs(parent, size, role, "LEFT")
    t:SetPoint("TOPLEFT", anchor, anchor == parent and "TOPLEFT" or "BOTTOMLEFT", anchor == parent and 10 or 0, y)
    return t
end

local function buildTop(pane)
    local top = CreateFrame("Frame", nil, pane)
    top:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
    top:SetPoint("RIGHT", pane, "RIGHT")
    top:SetHeight(TOP_H)
    top.head = fs(top, 16, "accent", top, -10)
    top.head.headline = true
    top.line = fs(top, 12, "text", top.head, -6)
    top.sums = {}
    local prev = top.line
    for i = 1, 3 do
        top.sums[i] = fs(top, 12, "dim", prev, i == 1 and -8 or -3)
        prev = top.sums[i]
    end
    top.collectAll = Icons.button(top, "collectAll", { main = true })
    top.collectAll:SetPoint("TOPRIGHT", top, "TOPRIGHT", -10, -10)
    top.collectAll:SetScript("OnClick", Inbox.collectAll)
    top.collectMatching = Icons.button(top, "collectMatching", { main = true })
    top.collectMatching:SetPoint("TOPRIGHT", top, "TOPRIGHT", -10, -10)
    top.collectMatching:SetScript("OnClick", function()
        Inbox.collectMatching(Inbox.filter:GetText() or "")
    end)
    top.stop = Icons.button(top, "stop")
    top.stop:SetPoint("TOPRIGHT", top, "TOPRIGHT", -10, -10)
    top.stop:SetScript("OnClick", Inbox.stop)
    Inbox.top = top
    return top
end

local function buildFilter(pane, top)
    local box = Skin.textBox(pane, 260, 60, 22)
    box:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 10, -2)
    box.dumpName = "filter"
    box.hint = Skin.fs(box, 12, "dim", "LEFT")
    box.hint:SetPoint("LEFT", box, "LEFT", 8, 0)
    box.hint:SetText("Filter by item or category")
    box:SetScript("OnTextChanged", function(self)
        self.hint:SetShown((self:GetText() or "") == "")
        ns.refresh()
    end)
    Inbox.filter = box
    return box
end

local function buildList(pane, box)
    local holder = CreateFrame("Frame", nil, pane)
    holder:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -10, -6)
    holder:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", 0, 0)
    local list = ns.PlaceList.new(holder, "gfas:inbox", { vendor = true, profit = true, unqueue = true })
    list.labels = { vendor = "Why", profit = "Amount", unqueue = "" }
    list.widths = { vendor = 160, profit = 90, unqueue = 96 }
    list.source = function()
        return Inbox.rows(Inbox.filter:GetText() or "")
    end
    Inbox.list, Inbox.holder = list, holder
end

local function showLink()
    local box = Inbox.empty.linkBox
    box:SetText(Inbox.ADDON_PAGE)
    box:Show()
    box:SetFocus()
    box:HighlightText()
end

local function buildEmpty(pane)
    local e = CreateFrame("Frame", nil, pane)
    e:SetAllPoints(pane)
    e.head = fs(e, 16, "accent", e, -10)
    e.head.headline = true
    e.head:SetText("Inbox is empty")
    e.took = fs(e, 12, "text", e.head, -6)
    e.line = fs(e, 12, "dim", e.took, -6)
    e.author = fs(e, 12, "dim", e.line, -16)
    e.author:SetText(AUTHOR)
    e.copyLink = Icons.button(e, "copyLink")
    e.copyLink:SetPoint("LEFT", e.author, "RIGHT", 8, 0)
    e.copyLink:SetScript("OnClick", showLink)
    e.linkBox = Skin.textBox(e, 320, 200, 22)
    e.linkBox:SetPoint("TOPLEFT", e.author, "BOTTOMLEFT", 0, -10)
    e.linkBox.dumpName = "link"
    e.linkBox:Hide()
    e:Hide()
    Inbox.empty = e
end

function Inbox.build(pane)
    if Inbox.top then
        return
    end
    local top = buildTop(pane)
    buildList(pane, buildFilter(pane, top))
    buildEmpty(pane)
    Inbox.pane = pane
    Inbox.paint()
end

local function tookLine(money, items)
    local line = "Took " .. Icons.gain(money) .. " and " .. items .. (items == 1 and " item." or " items.")
    if (Inbox.paid or 0) > 0 then
        line = line .. " Paid " .. Icons.cost(Inbox.paid) .. "."
    end
    return line
end

local function sums(top, t)
    local lines = {}
    if t.earned > 0 then
        lines[#lines + 1] = "Earned  " .. Icons.gain(t.earned)
    end
    if t.returned > 0 or t.returnedItems > 0 then
        lines[#lines + 1] = "Returned to you  " .. Icons.coins(t.returned) .. ", " .. t.returnedItems .. " items"
    end
    if t.moved > 0 or t.movedItems > 0 then
        lines[#lines + 1] = "Moved from your characters  " .. Icons.coins(t.moved) .. ", " .. t.movedItems .. " items"
    end
    for i, l in ipairs(top.sums) do
        l:SetText(lines[i] or "")
    end
end

local function matchLine(query)
    local stacks, mails = 0, 0
    for _, m in ipairs(Inbox.mails()) do
        local hit = 0
        for _, a in pairs(m.attachments or {}) do
            if not a.takenAt and G.matches({ attachments = { a } }, query) then
                hit = hit + 1
            end
        end
        stacks, mails = stacks + hit, mails + (hit > 0 and 1 or 0)
    end
    return stacks
        .. (stacks == 1 and " stack of " or " stacks of ")
        .. query
        .. " in "
        .. mails
        .. (mails == 1 and " mail" or " mails")
end

local function words(t, query)
    local r = Inbox.run
    if Inbox.busy() then
        local done, total = Inbox.progress()
        local money, items = Inbox.taken()
        return "Collecting mail " .. done .. " of " .. total,
            "Taken so far: " .. Icons.gain(money) .. " and " .. items .. (items == 1 and " item." or " items.")
    elseif query ~= "" then
        return matchLine(query), "Gold and Cash on Delivery are left alone."
    elseif t.mails == t.cod then
        return t.cod .. (t.cod == 1 and " mail asks" or " mails ask") .. " for Cash on Delivery",
            "Everything else is collected."
    elseif r and r.reason then
        local money, items = Inbox.taken()
        return G.waitingLine(t), "Stopped: " .. r.reason .. ". " .. tookLine(money, items)
    end
    return G.waitingLine(t), G.mailsLine(t)
end

local function paintIcons(top, query, t)
    local here, busy = Inbox.here(), Inbox.busy()
    local why = not here and AT_MAIL or false
    top.stop:SetShown(busy)
    top.collectAll:SetShown(not busy and query == "")
    top.collectMatching:SetShown(not busy and query ~= "")
    Icons.dim(top.collectAll, not here or t.mails == t.cod, why)
    Icons.dim(top.collectMatching, not here, why)
end

local function paintEmpty(e)
    local r = Inbox.run
    local money, items = Inbox.taken()
    e.took:SetText(r and tookLine(money, items) or "")
    e.line:SetText(r and "Last read just now. New mail shows here when it arrives." or FIRST_LINE)
    e.author:SetShown(r ~= nil)
    e.copyLink:SetShown(r ~= nil)
    if not r then
        e.linkBox:Hide()
    end
end

function Inbox.paint()
    local top = Inbox.top
    if not top then
        return
    end
    local mails = Inbox.mails()
    local empty = #mails == 0 or #G.groups(mails) == 0
    Inbox.empty:SetShown(empty)
    top:SetShown(not empty)
    Inbox.filter:SetShown(not empty)
    Inbox.holder:SetShown(not empty)
    if empty then
        return paintEmpty(Inbox.empty)
    end
    local query = Inbox.filter:GetText() or ""
    local t = G.totals(mails, time())
    local head, line = words(t, query)
    top.head:SetText(head)
    top.line:SetText(line)
    sums(
        top,
        (query == "" and not Inbox.busy()) and t
            or { earned = 0, returned = 0, returnedItems = 0, moved = 0, movedItems = 0 }
    )
    paintIcons(top, query, t)
end

ns.paintInboxPanel = Inbox.paint

ns.Readout.STATES["mail:Inbox"] = function()
    if not Inbox.top then
        return "shown"
    end
    if Inbox.empty:IsShown() then
        return Inbox.run and "summary" or "empty"
    end
    if Inbox.busy() then
        return "running"
    end
    if Inbox.asking then
        return "asking"
    end
    return (Inbox.filter:GetText() or "") ~= "" and "filtered" or "groups"
end
