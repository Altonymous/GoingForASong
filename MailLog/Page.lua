local _, ns = ...
local Skin, Icons = ns.Skin, ns.Icons
local B = ns.MailBook

local H = {}
ns.mailPage = H

local TOP_H = 150
local LETTER = "Interface\\Icons\\INV_Letter_15"
local GOLD_ICON = 133784
local ARROW_IN = "|TInterface\\Buttons\\Arrow-Down-Up:12:12|t"
local ARROW_OUT = "|TInterface\\Buttons\\Arrow-Up-Up:12:12|t"
local TRANSFER = "|TInterface\\Icons\\Ability_Rogue_Sprint:12:12|t"
local DIM = "|cff8898a8"

local function folds()
    local d = ns.db()
    d.mailHistFolded = d.mailHistFolded or {}
    return d.mailHistFolded
end

function H.folded(day, now)
    local v = folds()[day.key]
    if v == nil then
        return day.key ~= B.dayKey(now)
    end
    return v
end

function H.toggle(day, now)
    folds()[day.key] = not H.folded(day, now)
    ns.refresh()
end

function H.entries()
    return B.entries(ns.myMail())
end

local function amountText(e)
    local parts = {}
    if e.own and e.gold > 0 then
        parts[#parts + 1] = Icons.coins(e.gold)
    end
    local earned, spent = B.earned(e), B.spent(e)
    if earned > 0 then
        parts[#parts + 1] = Icons.gain(earned)
    end
    if spent > 0 then
        parts[#parts + 1] = Icons.cost(spent)
    end
    return table.concat(parts, "  ")
end

local function arrowOf(e)
    if e.own then
        return TRANSFER .. (e.dir == "in" and ARROW_IN or ARROW_OUT)
    end
    return e.dir == "in" and ARROW_IN or ARROW_OUT
end

function H.entryRow(e)
    local _, icon, quality = ns.itemInfo(e.link or e.itemID or 0)
    local who = e.own and (e.who .. " " .. DIM .. "(yours)|r") or e.who
    return {
        kind = "log",
        indent = 16,
        icon = e.itemID and icon or (e.what == "Gold" and GOLD_ICON or LETTER),
        quality = quality or 1,
        link = e.link or false,
        itemID = e.itemID or false,
        name = date("%H:%M", e.at) .. "  " .. arrowOf(e) .. "  " .. e.what,
        cells = { vendor = who, profit = amountText(e) },
        onClick = function() end,
    }
end

local function dayAmount(day)
    if day.onlyMoved then
        return TRANSFER .. " " .. Icons.coins(day.moved)
    end
    if day.net > 0 then
        return Icons.gain(day.net)
    end
    return day.net < 0 and Icons.cost(-day.net) or ""
end

function H.dayRow(day, now)
    local folded = H.folded(day, now)
    return {
        kind = "log",
        group = true,
        folded = folded,
        key = day.key,
        icon = LETTER,
        quality = 1,
        name = (folded and "+ " or "- ") .. day.name,
        tag = "  " .. DIM .. #day.entries .. "|r",
        cells = { profit = dayAmount(day) },
        onClick = function()
            H.toggle(day, now)
        end,
    }
end

function H.view()
    local now = time()
    local from = B.since(H.period or 7, now)
    local kind = H.kind or "all"
    local query = H.filter and H.filter:GetText() or ""
    local all = H.entries()
    local kept = {}
    for _, e in ipairs(all) do
        if B.keep(e, kind, query, from) then
            kept[#kept + 1] = e
        end
    end
    return all, kept, B.totals(all, from), now
end

function H.rows()
    local out = {}
    local _, kept, _, now = H.view()
    for _, day in ipairs(B.days(kept, now)) do
        out[#out + 1] = H.dayRow(day, now)
        if not out[#out].folded then
            for _, e in ipairs(day.entries) do
                out[#out + 1] = H.entryRow(e)
            end
        end
    end
    return out
end

local function buildTools(top)
    local box = Skin.textBox(top, 220, 60, 22)
    box:SetPoint("TOPLEFT", top, "TOPLEFT", 10, -10)
    box.dumpName = "filter"
    box.hint = Skin.fs(box, 12, "dim", "LEFT")
    box.hint:SetPoint("LEFT", box, "LEFT", 8, 0)
    box.hint:SetText("Filter by item or person")
    box:SetScript("OnTextChanged", function(self)
        self.hint:SetShown((self:GetText() or "") == "")
        ns.refresh()
    end)
    H.filter = box
    H.kindPick = Skin.dropdown(top, 130, B.KINDS, function(v)
        H.kind = v
        ns.refresh()
    end)
    H.kindPick:SetPoint("LEFT", box, "RIGHT", 8, 0)
    H.kindPick:SetValue("all")
    H.kindPick.dumpName = "kind"
    H.periodPick = Skin.dropdown(top, 96, B.PERIODS, function(v)
        H.period = v
        ns.refresh()
    end)
    H.periodPick:SetPoint("LEFT", H.kindPick, "RIGHT", 8, 0)
    H.periodPick:SetValue(7)
    H.periodPick.dumpName = "period"
end

local function buildTop(pane)
    local top = CreateFrame("Frame", nil, pane)
    top:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
    top:SetPoint("RIGHT", pane, "RIGHT")
    top:SetHeight(TOP_H)
    buildTools(top)
    top.sums = {}
    local prev = H.filter
    for i = 1, 4 do
        top.sums[i] = Skin.fs(top, 12, i == 1 and "text" or "dim", "LEFT")
        top.sums[i]:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, i == 1 and -12 or -4)
        prev = top.sums[i]
    end
    H.top = top
end

local function buildEmpty(pane)
    local e = ns.PlaceList.top(pane, TOP_H, 0)
    e.head:SetText("No mail history yet")
    e.line:SetText("Mail you collect or send shows here.")
    e:Hide()
    H.empty = e
end

function H.build(pane)
    if H.top then
        return
    end
    H.period, H.kind = 7, "all"
    buildTop(pane)
    buildEmpty(pane)
    local holder = CreateFrame("Frame", nil, pane)
    holder:SetPoint("TOPLEFT", H.top, "BOTTOMLEFT", 0, -2)
    holder:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", 0, 0)
    local list = ns.PlaceList.new(holder, "gfas:mailhistory", { vendor = true, profit = true })
    list.labels = { vendor = "Who", profit = "Gold" }
    list.widths = { vendor = 170, profit = 130 }
    list.source = H.rows
    H.list, H.holder = list, holder
    H.paint()
end

local function sumLines(t)
    local moved = Icons.coins(t.movedGold) .. ", " .. t.movedItems .. (t.movedItems == 1 and " item" or " items")
    return {
        "Earned  " .. Icons.gain(t.earned),
        "Spent  " .. Icons.cost(t.spent),
        "Moved between yours  " .. moved,
        "Sent to players  " .. t.sentItems .. (t.sentItems == 1 and " item" or " items"),
    }
end

function H.paint()
    if not H.top then
        return
    end
    local all, _, t = H.view()
    local empty = #all == 0
    H.empty:SetShown(empty)
    H.top:SetShown(not empty)
    H.holder:SetShown(not empty)
    if empty then
        return
    end
    for i, line in ipairs(sumLines(t)) do
        H.top.sums[i]:SetText(line)
    end
    if not H.list.data and H.list.list:IsVisible() then
        H.list.data = H.rows()
        ns.bags.drawInto(H.list)
    end
end

ns.Readout.STATES["mail:History"] = function()
    if not H.top then
        return "shown"
    end
    return H.empty:IsShown() and "empty" or "days"
end
