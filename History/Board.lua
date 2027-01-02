local _, ns = ...
local Skin, Icons = ns.Skin, ns.Icons
local D = ns.HistoryDays

local Board = {}
ns.HistoryBoard = Board

local LETTER = "Interface\\Icons\\INV_Letter_15"
local DIM = "|cff8898a8"

Board.ARROW = {
    ["in"] = "|TInterface\\Buttons\\Arrow-Down-Up:12:12|t",
    out = "|TInterface\\Buttons\\Arrow-Up-Up:12:12|t",
    back = "|TInterface\\Buttons\\UI-RotationLeft-Button-Up:12:12|t",
}

function Board.amount(n)
    if n > 0 then
        return Icons.gain(n)
    end
    return n < 0 and Icons.cost(-n) or ""
end

local function folds(h)
    local d = ns.db()
    d.histFolded = d.histFolded or {}
    d.histFolded[h.cfg.key] = d.histFolded[h.cfg.key] or {}
    return d.histFolded[h.cfg.key]
end

local function dayRow(h, day, now)
    local folded = h.folded(day, now)
    return {
        kind = "log",
        group = true,
        folded = folded,
        key = day.key,
        icon = LETTER,
        quality = 1,
        name = (folded and "+ " or "- ") .. day.name,
        tag = "  " .. DIM .. #day.entries .. "|r",
        cells = { profit = h.cfg.dayAmount and h.cfg.dayAmount(day) or Board.amount(day.net) },
        onClick = function()
            h.toggle(day, now)
        end,
    }
end

local function view(h)
    local now = time()
    local from = D.since(h.period, now)
    local query = h.filter and h.filter:GetText() or ""
    local all = h.cfg.entries()
    local kept = {}
    for _, e in ipairs(all) do
        if e.at >= from and (h.kind == "all" or e.kind == h.kind) and h.cfg.matches(e, query:lower()) then
            kept[#kept + 1] = e
        end
    end
    return all, kept, h.cfg.sumLines(all, from), now
end

local function rows(h)
    local out = {}
    local _, kept, _, now = view(h)
    for _, day in ipairs(D.group(kept, now, h.cfg.net)) do
        out[#out + 1] = dayRow(h, day, now)
        if not out[#out].folded then
            for _, e in ipairs(day.entries) do
                out[#out + 1] = h.cfg.entryRow(e)
            end
        end
    end
    return out
end

local function pick(top, choices, value, field, onPick)
    local p = Skin.dropdown(top, field == "kind" and 130 or 96, choices, onPick)
    p:SetValue(value)
    p.dumpName = field
    return p
end

local function buildTools(h, top)
    local box = Skin.textBox(top, 220, 60, 22)
    box:SetPoint("TOPLEFT", top, "TOPLEFT", 10, -10)
    box.dumpName = "filter"
    box.hint = Skin.fs(box, 12, "dim", "LEFT")
    box.hint:SetPoint("LEFT", box, "LEFT", 8, 0)
    box.hint:SetText(h.cfg.filterHint)
    box:SetScript("OnTextChanged", function(self)
        self.hint:SetShown((self:GetText() or "") == "")
        ns.refresh()
    end)
    h.filter = box
    h.kindPick = pick(top, h.cfg.kinds, "all", "kind", function(v)
        h.kind = v
        ns.refresh()
    end)
    h.kindPick:SetPoint("LEFT", box, "RIGHT", 8, 0)
    h.periodPick = pick(top, D.PERIODS, 7, "period", function(v)
        h.period = v
        ns.refresh()
    end)
    h.periodPick:SetPoint("LEFT", h.kindPick, "RIGHT", 8, 0)
end

local function buildTop(h, pane)
    local top = CreateFrame("Frame", nil, pane)
    top:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
    top:SetPoint("RIGHT", pane, "RIGHT")
    top:SetHeight(50 + h.cfg.sums * 16)
    buildTools(h, top)
    top.sums = {}
    local prev = h.filter
    for i = 1, h.cfg.sums do
        top.sums[i] = Skin.fs(top, 12, i == 1 and "text" or "dim", "LEFT")
        top.sums[i]:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, i == 1 and -12 or -4)
        prev = top.sums[i]
    end
    h.top = top
end

local function build(h, pane)
    if h.top then
        return
    end
    buildTop(h, pane)
    local e = ns.PlaceList.top(pane, h.top:GetHeight(), 0)
    e.head:SetText(h.cfg.emptyHead)
    e.line:SetText(h.cfg.emptyLine)
    e:Hide()
    h.empty = e
    local holder = CreateFrame("Frame", nil, pane)
    holder:SetPoint("TOPLEFT", h.top, "BOTTOMLEFT", 0, -2)
    holder:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", 0, 0)
    local list = ns.PlaceList.new(holder, "gfas:history:" .. h.cfg.key, h.cfg.cols)
    list.labels, list.widths = h.cfg.labels, h.cfg.widths
    list.source = h.rows
    h.list, h.holder = list, holder
    h.paint()
end

local function paint(h)
    if not h.top then
        return
    end
    local all, _, lines = view(h)
    local empty = #all == 0
    h.empty:SetShown(empty)
    h.top:SetShown(not empty)
    h.holder:SetShown(not empty)
    if empty then
        return
    end
    for i, line in ipairs(lines) do
        h.top.sums[i]:SetText(line)
    end
    if not h.list.data and h.list.list:IsVisible() then
        h.list.data = h.rows()
        ns.bags.drawInto(h.list)
    end
end

function Board.new(cfg)
    local h = { cfg = cfg, period = 7, kind = "all" }
    function h.folded(day, now)
        local v = folds(h)[day.key]
        if v == nil then
            return day.key ~= D.dayKey(now)
        end
        return v
    end
    function h.toggle(day, now)
        folds(h)[day.key] = not h.folded(day, now)
        ns.refresh()
    end
    function h.rows()
        return rows(h)
    end
    function h.build(pane)
        build(h, pane)
    end
    function h.paint()
        paint(h)
    end
    ns.Readout.STATES[cfg.key .. ":History"] = function()
        if not h.top then
            return "shown"
        end
        return h.empty:IsShown() and "empty" or "days"
    end
    return h
end
