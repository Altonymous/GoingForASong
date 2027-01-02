local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local Logic, Skin = ns.Logic, ns.Skin
local S = ns.BagShared
local GROUP_H, ITEM_H = S.GROUP_H, S.ITEM_H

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

local function headTip(t, c, fs, text)
    t.headHits = t.headHits or {}
    local hit = t.headHits[c]
    if not hit then
        hit = CreateFrame("Frame", nil, t.head)
        hit:EnableMouse(true)
        hit:SetScript("OnEnter", function(self)
            self.tipSide = "above"
            Skin.tip(self, self.head, self.tip)
        end)
        hit:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        t.headHits[c] = hit
    end
    hit.head, hit.tip = fs:GetText(), text
    hit:SetAllPoints(fs)
end

function Api.columnsNeed(bags, t)
    local outer = bags.drawTarget
    bags.drawTarget = t
    local w = ITEM_H + S.COL_MIN
    for _, col in ipairs(bags.COLS) do
        w = w + Win.colShown(bags, col)
    end
    bags.drawTarget = outer
    return w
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
                local tip = t.tips and t.tips[col[1]]
                if tip then
                    headTip(t, c, fs, tip)
                end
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
            t.empty.Set(t.emptyText())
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
    local note, line = nil, nil
    if bags.emptyNote then
        note, line = bags.emptyNote()
    end
    if note then
        bags.empty.Set(note, line)
    elseif note == nil then
        bags.empty.Set("Nothing to show", "Nothing in this view matches. Pick All Items or clear the search.")
    end
    bags.empty:SetShown(#data == 0 and note ~= false)
    if bags.isGuild then
        bags.head:SetShown(#data > 0)
    end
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
