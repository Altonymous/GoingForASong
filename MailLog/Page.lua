local _, ns = ...
local Icons = ns.Icons
local B, Board = ns.MailBook, ns.HistoryBoard

local LETTER = "Interface\\Icons\\INV_Letter_15"
local GOLD_ICON = 133784
local TRANSFER = "|TInterface\\Icons\\Ability_Rogue_Sprint:12:12|t"
local DIM = "|cff8898a8"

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
    local arrow = Board.ARROW[e.dir]
    return e.own and (TRANSFER .. arrow) or arrow
end

local function entryRow(e)
    local _, icon, quality = ns.itemInfo(e.link or e.itemID or 0)
    if not e.itemID and e.itemName then
        _, _, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(e.itemName)
    end
    local who = e.own and (e.who .. " " .. DIM .. "(yours)|r") or e.who
    return {
        kind = "log",
        indent = 16,
        icon = icon or (e.what == "Gold" and GOLD_ICON or LETTER),
        quality = quality or 1,
        link = e.link or false,
        itemID = e.itemID or false,
        name = date("%H:%M", e.at) .. "  " .. arrowOf(e) .. "  " .. e.what,
        cells = { vendor = who, profit = amountText(e) },
        onClick = function() end,
    }
end

local function dayAmount(day)
    local moved, onlyMoved = 0, true
    for _, e in ipairs(day.entries) do
        moved = moved + (e.own and e.gold or 0)
        onlyMoved = onlyMoved and e.own
    end
    if onlyMoved then
        return TRANSFER .. " " .. Icons.coins(moved)
    end
    return Board.amount(day.net)
end

local function sumLines(all, from)
    local t = B.totals(all, from)
    local moved = Icons.coins(t.movedGold) .. ", " .. t.movedItems .. (t.movedItems == 1 and " item" or " items")
    return {
        "Earned  " .. Icons.gain(t.earned),
        "Spent  " .. Icons.cost(t.spent),
        "Moved between your characters  " .. moved,
        "Sent to players  " .. t.sentItems .. (t.sentItems == 1 and " item" or " items"),
    }
end

ns.mailPage = Board.new({
    key = "mail",
    kinds = B.KINDS,
    sums = 4,
    filterHint = "Filter by item or person",
    emptyHead = "No mail history yet",
    emptyLine = "Mail you collect or send shows here.",
    cols = { vendor = true, profit = true },
    labels = { vendor = "From Or To", profit = "Amount" },
    widths = { vendor = 170, profit = 160 },
    entries = function()
        return B.entries(ns.myMail())
    end,
    matches = B.matches,
    net = B.net,
    entryRow = entryRow,
    dayAmount = dayAmount,
    sumLines = sumLines,
})
