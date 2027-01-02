local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local Logic, BagLogic, Skin = ns.Logic, ns.BagLogic, ns.Skin
local S = ns.BagShared
local GROUP_H, ITEM_H, LOG_VIEWS = S.GROUP_H, S.ITEM_H, S.LOG_VIEWS

local HISTORY_HEAD = { name = "Item", count = "Count", vendor = "How", ah = "When", profit = "Gold", actions = "" }
local HIST_GROUPS = { { "day", "Group: Day" }, { "category", "Group: Category" }, { "none", "Group: None" } }

function Win.inHistory(bags)
    return LOG_VIEWS[Win.state(bags).area] or false
end

function Win.historyGroupOf(mode)
    if mode == "category" then
        return function(rec)
            local key, name = ns.categoryOf(rec.link or rec.itemID)
            return key or "other", name or "Other"
        end
    end
    local today, yesterday = date("%Y-%m-%d", time()), date("%Y-%m-%d", time() - 86400)
    return function(rec)
        local key = date("%Y-%m-%d", rec.t or 0)
        return key, key == today and "Today" or key == yesterday and "Yesterday" or date("%A %d %B", rec.t or 0)
    end
end

function Api.columnMenu(bags, anchor)
    local m = bags.colMenu
    if not m then
        m = CreateFrame("Frame", nil, bags.frame)
        m:SetFrameStrata("DIALOG")
        m:SetSize(150, #bags.HIDEABLE * 22 + 44)
        m:EnableMouse(true)
        local bg = Skin.tex(m, "BACKGROUND", "bg")
        bg:SetAllPoints()
        Skin.border(m)
        m.checks = {}
        for i, h in ipairs(bags.HIDEABLE) do
            local c = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
            c:SetSize(22, 22)
            c:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 22)
            Skin.widget("check", c)
            local l = Skin.fs(m, 12, "text", "LEFT")
            l:SetPoint("LEFT", c, "RIGHT", 4, 0)
            l:SetText(h[2])
            c:SetScript("OnClick", function(self)
                local s = Win.state(bags)
                s.hiddenCols = s.hiddenCols or {}
                s.hiddenCols[h[1]] = not self:GetChecked()
                if s.sortKey == h[1] and s.hiddenCols[h[1]] then
                    s.sortKey, s.descending = nil, nil
                end
                bags.update()
            end)
            m.checks[i] = c
        end
        m.reset = Skin.button(m, "Reset Columns", 138, 20, 11)
        m.reset:SetPoint("BOTTOMLEFT", 6, 8)
        m.reset:SetScript("OnClick", function()
            local s = Win.state(bags)
            s.hiddenCols, s.colWidths = nil, nil
            m:Hide()
            bags.update()
        end)
        m:SetScript("OnShow", function(self)
            local s = Win.state(bags)
            for i, h in ipairs(bags.HIDEABLE) do
                self.checks[i]:SetChecked(not Win.colHidden(bags, h[1]))
            end
        end)
        m:Hide()
        bags.colMenu = m
    end
    if Win.inHistory(bags) then
        return
    end
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    if m:IsShown() then
        m:Hide()
    else
        m:Show()
    end
end

function Api.eventHistory(bags, place, query)
    local s = Win.state(bags)
    local rows = BagLogic.eventRows(ns.historyEvents(), ns.itemInfo, place, query, Logic.matches)
    BagLogic.sortHistory(rows, s.histSort, s.histDesc)
    return BagLogic.historyGroups(rows, s.histGroup or "day", s.collapsed, Win.historyGroupOf(s.histGroup or "day"))
end

function Api.clearHistory()
    local d = Win.db()
    for i = #d.sold, 1, -1 do
        d.sold[i] = nil
    end
    d.bought = {}
end

function Win.historyTools(bags, head)
    local t = CreateFrame("Frame", nil, head)
    t:SetAllPoints()
    t.group = Skin.dropdown(t, 100, HIST_GROUPS, function(v)
        Win.state(bags).histGroup = v
        bags.offset = 0
        bags.update()
    end)
    t.group:SetHeight(18)
    t.group:SetPoint("LEFT", 4, 0)
    t.clear = Skin.button(t, "Clear history", 96, 18, 11)
    t.clear:SetPoint("LEFT", t.group, "RIGHT", 4, 0)
    local armedAt
    t.clear:SetScript("OnClick", function(self)
        if armedAt and GetTime() - armedAt < 3 then
            armedAt = nil
            self.text:SetText("Clear history")
            bags.clearHistory()
            bags.update()
        else
            local mine = GetTime()
            armedAt = mine
            self.text:SetText("Click again")
            C_Timer.After(3, function()
                if armedAt == mine then
                    armedAt = nil
                    self.text:SetText("Clear history")
                end
            end)
        end
    end)
    t.clear:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Clear history")
        GameTooltip:AddLine(
            "Clears what you sold to vendors on this character. Auctioned and Mailed history stay: their libraries keep them.",
            1,
            1,
            1,
            true
        )
        GameTooltip:Show()
    end)
    t.clear:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    function t.paint()
        local on = Win.state(bags).area == "gfas:history"
        t:SetShown(on)
        if on then
            t.group:SetValue(Win.state(bags).histGroup or "day")
        end
    end
    t:Hide()
    return t
end

local function headSort(s, hist, key)
    if hist then
        return (s.histSort or "ah") == key, s.histSort == nil or s.histDesc
    end
    return s.sortKey == key, s.descending
end

function Win.paintHeader(bags)
    local s = Win.state(bags)
    local hist = Win.inHistory(bags)
    for _, h in ipairs(bags.headButtons) do
        local on, desc = headSort(s, hist, h.key)
        local arrow = on and (desc and " v" or " ^") or ""
        h.label:SetText((hist and HISTORY_HEAD[h.key] or h.text) .. arrow)
        Skin.font(h.label, 12, on and "text" or "dim")
        h:SetEnabled(not (hist and h.key == "actions"))
    end
    if bags.histTools then
        bags.histTools.paint()
    end
    if bags.layoutHead then
        bags.layoutHead()
    end
end

function Win.drawRows(bags, list, rows, data, offset)
    local width, height = list:GetWidth(), list:GetHeight()
    if bags.drawTarget then
        bags.squeeze = 1
    else
        bags.fitColumns(width, Win.inHistory(bags))
    end
    offset = math.max(0, math.min(offset or 0, math.max(0, #data - 1)))
    local y, used = 0, 0
    for i = 1 + offset, #data do
        local rec = data[i]
        local h = (rec.kind == "item" or rec.kind == "log") and ITEM_H or GROUP_H
        if y + h > height then
            break
        end
        used = used + 1
        local r = rows[used] or Win.makeRow(bags, used)
        rows[used] = r
        Win.layoutRow(bags, r, y, h, width)
        Win.fillRow(bags, r, rec, width)
        r:Show()
        y = y + h
    end
    for i = used + 1, #rows do
        rows[i]:Hide()
    end
    return offset
end

function Api.drawInto(bags, t)
    local outer = bags.drawTarget
    bags.drawTarget = t
    t.rows = t.rows or {}
    local ok, err = pcall(function()
        t.offset = Win.drawRows(bags, t.list, t.rows, t.data or {}, t.offset)
        if t.head then
            t.heads = t.heads or {}
            local x = t.list:GetWidth()
            for c = #bags.COLS, 1, -1 do
                local col = bags.COLS[c]
                local w = Win.colShown(bags, col)
                x = x - w
                local fs = t.heads[c] or Skin.fs(t.head, 12, "dim", "RIGHT")
                t.heads[c] = fs
                fs:ClearAllPoints()
                fs:SetPoint("LEFT", t.head, "LEFT", x, 0)
                fs:SetWidth(math.max(1, w - 8))
                fs:SetText(w > 0 and (t.labels and t.labels[col[1]] or col[2]) or "")
            end
        end
    end)
    bags.drawTarget = outer
    if not ok then
        error(err, 0)
    end
    if t.empty then
        t.empty:SetShown(#(t.data or {}) == 0)
        if t.emptyText then
            t.empty:SetText(t.emptyText())
        end
    end
end

function Api.unqueue(bags, rec, area)
    local e = rec and rec.e
    if not e then
        return
    end
    local d = Win.db()
    d.queueAmt[e.itemID] = nil
    if area == "gfas:vendor" and d.auto[e.itemID] then
        Logic.setAuto(d, e.itemID, false)
    end
    Logic.setQueue(d, e.itemID, nil)
    bags.update()
end

function Api.addTarget(bags, t)
    bags.targets = bags.targets or {}
    bags.targets[#bags.targets + 1] = t
end

function Api.drawList(bags)
    local data = bags.data or {}
    bags.rows = bags.rows or {}
    bags.offset = Win.drawRows(bags, bags.list, bags.rows, data, bags.offset)
    bags.empty:SetShown(#data == 0)
    for _, t in ipairs(bags.targets or {}) do
        if t.data and t.list:IsVisible() then
            bags.drawInto(t)
        end
    end
end

function Win.hideable(bags)
    local list = {
        { "tags", "Tags" },
        { "ilvl", "iLvl" },
        { "req", "Required level" },
        { "count", "#" },
        { "vendor", "Vendor" },
        { "ah", "Auction" },
        { "profit", "Profit" },
    }
    if bags.hasActs then
        list[#list + 1] = { "actions", "Actions" }
    end
    return list
end
