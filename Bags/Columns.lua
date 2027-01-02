local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local BagLogic = ns.BagLogic
local S = ns.BagShared
local ACT_GAP, ACT_SIZE, COL_FLOOR, COL_MIN = S.ACT_GAP, S.ACT_SIZE, S.COL_FLOOR, S.COL_MIN

local ACT_W = #BagLogic.ACTIONS * (ACT_SIZE + ACT_GAP) + 10
local HIDDEN_AT_FIRST = { req = true }
local NAME_ROOM = 230
local HOSTED_NAME_ROOM = 170
local HOSTED_DROP = { "tags", "req", "profit", "vendor", "ilvl", "ah" }

function Win.resizable(col)
    return col[1] ~= "actions"
end

function Win.colHidden(bags, key)
    local s = Win.state(bags)
    local h = s.hiddenCols and s.hiddenCols[key]
    if h == nil then
        return HIDDEN_AT_FIRST[key] or false
    end
    return h
end

function Win.baseW(bags, col, all)
    if col[1] == "unqueue" then
        return 0
    end
    local s = Win.state(bags)
    if all and col[4] then
        return 0
    end
    if bags.fitDropped and bags.fitDropped[col[1]] then
        return 0
    end
    if not all and Win.colHidden(bags, col[1]) then
        return 0
    end
    if not Win.resizable(col) then
        return col[3]
    end
    local saved = s.colWidths and s.colWidths[col[1]]
    return math.max(COL_FLOOR[col[1]] or COL_MIN, saved or col[3])
end

function Win.colW(bags, col, all)
    local w = Win.baseW(bags, col, all)
    if w == 0 or bags.squeeze >= 1 or not Win.resizable(col) then
        return w
    end
    return math.max(COL_FLOOR[col[1]] or COL_MIN, math.floor(w * bags.squeeze))
end

local function hostedFit(bags, width, all)
    local used = 0
    for _, col in ipairs(bags.COLS) do
        used = used + Win.baseW(bags, col, all)
    end
    for _, key in ipairs(HOSTED_DROP) do
        if width - used >= HOSTED_NAME_ROOM then
            return
        end
        for _, col in ipairs(bags.COLS) do
            local w = col[1] == key and Win.baseW(bags, col, all) or 0
            if w > 0 then
                bags.fitDropped[key] = true
                used = used - w
            end
        end
    end
end

function Api.fitColumns(bags, width, all)
    bags.squeeze = 1
    bags.fitDropped = nil
    if not width or width <= 0 then
        return
    end
    if bags.hosted then
        bags.fitDropped = {}
        return hostedFit(bags, width, all)
    end
    local values, fixed = 0, 0
    for _, col in ipairs(bags.COLS) do
        local w = Win.baseW(bags, col, all)
        if Win.resizable(col) then
            values = values + w
        else
            fixed = fixed + w
        end
    end
    local room = width - fixed - NAME_ROOM
    if values > room and values > 0 then
        bags.squeeze = math.max(0, room / values)
    end
end

function Win.areaNow(bags)
    return bags.drawTarget and bags.drawTarget.area or Win.state(bags).area
end

function Win.colShown(bags, col)
    if not bags.drawTarget then
        return Win.colW(bags, col)
    end
    if not bags.drawTarget.cols[col[1]] then
        return 0
    end
    local own = bags.drawTarget.widths and bags.drawTarget.widths[col[1]]
    if own then
        return own
    end
    local saved = Win.resizable(col) and Win.state(bags).colWidths and Win.state(bags).colWidths[col[1]]
    return saved or col[3]
end

function Win.columns(bags)
    local cols = {
        { "tags", "Tags", 110, true },
        { "ilvl", "iLvl", 44, true },
        { "req", "Req", 44, true },
        { "count", "#", 50 },
        { "vendor", "Vendor", 96 },
        { "ah", "Auction", 96 },
        { "profit", "Profit", 90 },
    }
    if bags.hasActs then
        cols[#cols + 1] = { "actions", "Actions", ACT_W }
        cols[#cols + 1] = { "unqueue", "", 150, true }
    end
    return cols
end
