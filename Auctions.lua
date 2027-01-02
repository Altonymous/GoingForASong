local _, ns = ...
local Skin, Logic, Icons = ns.Skin, ns.Logic, ns.Icons

local Auctions = {}
ns.auctions = Auctions

local AT_AH = "At the auction house."

local function GR()
    return GoingRate and GoingRate.API
end
local function atAH()
    return ns.where() == "auction"
end

function Auctions.undercut(tiers, unitPrice)
    local below, units, low = 0, 0, nil
    for _, t in ipairs(tiers or {}) do
        if t.unitPrice < unitPrice and not t.isMine and not t.isBait then
            below = below + (t.listingCount or 1)
            units = units + (t.quantity or 0)
            low = low and math.min(low, t.unitPrice) or t.unitPrice
        end
    end
    return below, units, low
end

local LEFT_BANDS = { "under 30 minutes", "under 2 hours", "under 12 hours", "over 12 hours" }
local seenEnds, seenBands = {}, {}

function Auctions.readGameTimes(now)
    local ah = C_AuctionHouse
    if not (ah and ah.GetNumOwnedAuctions and ah.GetOwnedAuctionInfo) then
        return
    end
    for i = 1, ah.GetNumOwnedAuctions() or 0 do
        local info = ah.GetOwnedAuctionInfo(i)
        if info and info.auctionID then
            if info.timeLeftSeconds then
                seenEnds[info.auctionID] = now + info.timeLeftSeconds
            elseif info.timeLeft then
                seenBands[info.auctionID] = LEFT_BANDS[info.timeLeft + 1]
            end
        end
    end
end

local function endsAt(a)
    if a.auctionId and seenEnds[a.auctionId] then
        return seenEnds[a.auctionId]
    end
    return a.postedAt and a.durationHours and a.postedAt + a.durationHours * 3600
end

function Auctions.timeLeft(a, now)
    local ends = endsAt(a)
    if not ends then
        return a.auctionId and seenBands[a.auctionId] or "not known yet"
    end
    local left = ends - now
    if left <= 0 then
        return "ended or about to"
    end
    local h = math.floor(left / 3600)
    if h >= 1 then
        return "about " .. h .. (h == 1 and " hour" or " hours")
    end
    return "under an hour"
end

local function lookOf(a)
    local api = GR()
    local look = api and api.GetLatestListings(a.itemId)
    return look and look.observedAt and look or nil
end

local function undercutCell(a, look)
    if not look then
        return "|cff8898a8not checked|r"
    end
    local below, _, low = Auctions.undercut(look.tiers, a.unitPrice or 0)
    if below == 0 then
        return Icons.CHECK
    end
    return Icons.cost((a.unitPrice or 0) - low)
end

local function lowestLine(a, look)
    if not look then
        return "Not checked yet."
    end
    local _, _, low = Auctions.undercut(look.tiers, a.unitPrice or 0)
    return "Lowest: " .. Icons.coins(low or a.unitPrice or 0)
end

local function matches(a)
    local q = Auctions.filter and Auctions.filter:GetText() or ""
    if q == "" then
        return true
    end
    return (a.itemName or ""):lower():find(q:lower(), 1, true) ~= nil
end

local function row(a, here, now)
    local look = lookOf(a)
    local below = look and Auctions.undercut(look.tiers, a.unitPrice or 0) or 0
    local itemID = a.itemId
    return {
        kind = "log",
        itemID = itemID,
        name = a.itemName or ("item " .. tostring(itemID)),
        icon = C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID) or 134400,
        quality = itemID and select(3, C_Item.GetItemInfo(itemID)) or nil,
        auction = a,
        undercut = below > 0,
        checkedAt = look and look.observedAt,
        tipLine = lowestLine(a, look),
        cells = {
            count = tostring(a.quantity or ""),
            vendor = Icons.coins(a.unitPrice or 0),
            ah = "|cff998c73" .. Auctions.timeLeft(a, now) .. "|r",
            profit = undercutCell(a, look),
        },
        button = {
            icon = "cancel",
            enabled = here,
            tip = not here and AT_AH or nil,
            onClick = function(rec)
                Auctions.cancel(rec.auction)
            end,
        },
    }
end

function Auctions.rows()
    local api = GR()
    local mine = api and api.GetMyAuctions() or {}
    local here, now = atAH(), time()
    if here then
        Auctions.readGameTimes(now)
    end
    local out, under, worth, checked = {}, 0, 0, nil
    Auctions.nextUndercut = nil
    for _, a in ipairs(mine) do
        local r = row(a, here, now)
        worth = worth + (a.unitPrice or 0) * (a.quantity or 0)
        if r.checkedAt then
            checked = math.max(checked or 0, r.checkedAt)
        end
        if r.undercut then
            under = under + 1
            Auctions.nextUndercut = Auctions.nextUndercut or a
        end
        if matches(a) then
            out[#out + 1] = r
        end
    end
    Auctions.undercutCount, Auctions.total = under, #mine
    Auctions.worth, Auctions.checkedAt = worth, checked
    Auctions.paint()
    return out
end

function Auctions.cancel(a)
    if not (a and atAH()) then
        return
    end
    GR().Cancel(a.auctionId, function(ok, message)
        ns.notice(ok and "Cancelled." or (message or "The auction house said no."))
        ns.bags.update()
    end)
end

function Auctions.cancelNext()
    Auctions.cancel(Auctions.nextUndercut)
end

function Auctions.check()
    if not atAH() or GR().GetScanState() then
        return
    end
    local items, seen = {}, {}
    for _, a in ipairs(GR().GetMyAuctions() or {}) do
        if a.itemId and not seen[a.itemId] then
            seen[a.itemId] = true
            items[#items + 1] = a.itemId
        end
    end
    if #items > 0 then
        GR().CheckItems(items, { force = true })
    end
    Auctions.top.checked:SetText("Checking " .. #items .. (#items == 1 and " item." or " items."))
end

local function cutOf(worth)
    return math.floor(worth * 0.95)
end

local function paintTop(top, total, n)
    top.head:SetText(
        total
            .. (total == 1 and " auction up" or " auctions up")
            .. ", worth "
            .. Icons.coins(cutOf(Auctions.worth or 0))
            .. " after the cut"
    )
    local when = Auctions.checkedAt and ("Checked " .. Logic.ago(time() - Auctions.checkedAt) .. ". ")
        or "Not checked yet. "
    top.checked:SetText(
        when .. (n > 0 and ("|cffff9933" .. n .. " of " .. total .. " undercut.|r") or "None undercut.")
    )
end

function Auctions.paint()
    local top = Auctions.top
    if not top then
        return
    end
    local here = atAH()
    local n, total = Auctions.undercutCount or 0, Auctions.total or 0
    local empty = total == 0
    top:SetShown(not empty)
    Auctions.list.head:SetShown(not empty)
    Auctions.filter:SetShown(not empty)
    Auctions.foot:SetShown(not empty)
    Auctions.emptyHead:SetShown(empty)
    Auctions.emptyLine:SetShown(empty)
    if empty then
        return
    end
    paintTop(top, total, n)
    Icons.dim(top.check, not here, AT_AH)
    Icons.dim(top.cancelNext, not here or n == 0, not here and AT_AH or nil)
    top.cancelNext.count:SetText(n > 0 and tostring(n) or "")
    top.cancelNext.tipTitle = "Cancel Next Undercut (" .. n .. " Left)"
end

local function buildTop(pane)
    local top = CreateFrame("Frame", nil, pane)
    top:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", pane, "TOPRIGHT", 0, 0)
    top:SetHeight(52)
    top.head = Skin.fs(top, 15, "text", "LEFT")
    top.head:SetPoint("TOPLEFT", top, "TOPLEFT", 10, -10)
    top.checked = Skin.fs(top, 12, "dim", "LEFT")
    top.checked:SetPoint("TOPLEFT", top.head, "BOTTOMLEFT", 0, -4)
    top.cancelNext = Icons.button(top, "cancelNextUndercut", { main = true, count = true })
    top.cancelNext:SetPoint("RIGHT", top, "RIGHT", -10, 0)
    top.cancelNext:SetScript("OnClick", Auctions.cancelNext)
    top.check = Icons.button(top, "checkUndercuts")
    top.check:SetPoint("RIGHT", top.cancelNext, "LEFT", -4, 0)
    top.check:SetScript("OnClick", Auctions.check)
    Auctions.top = top
    return top
end

local function buildFilter(pane, top)
    local box = Skin.editBox(pane, 200, 40, 24)
    box:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 10, -2)
    box:SetPoint("RIGHT", pane, "RIGHT", -10, 0)
    box.hint = Skin.fs(box, 12, "dim", "LEFT")
    box.hint:SetPoint("LEFT", box, "LEFT", 8, 0)
    box.hint:SetText("Filter")
    box:SetScript("OnTextChanged", function(self)
        self.hint:SetShown(self:GetText() == "")
        ns.bags.update()
    end)
    Auctions.filter = box
    box.dumpName = "filter"
    return box
end

local function buildEmpty(pane)
    Auctions.emptyHead = Skin.fs(pane, 16, "accent", "LEFT")
    Auctions.emptyHead:SetPoint("TOPLEFT", pane, "TOPLEFT", 12, -12)
    Auctions.emptyHead:SetText("No auctions up")
    Auctions.emptyHead.headline = true
    Auctions.emptyLine = Skin.fs(pane, 13, "dim", "LEFT")
    Auctions.emptyLine:SetPoint("TOPLEFT", Auctions.emptyHead, "BOTTOMLEFT", 0, -6)
    Auctions.emptyLine:SetText("Post from the Sell tab.")
end

function Auctions.build(pane)
    if Auctions.top then
        return
    end
    local box = buildFilter(pane, buildTop(pane))
    local holder = CreateFrame("Frame", nil, pane)
    holder:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -10, -6)
    holder:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", 0, 30)
    Auctions.holder = holder
    local list = ns.PlaceList.new(
        holder,
        "gfas:auctions",
        { count = true, vendor = true, ah = true, profit = true, unqueue = true }
    )
    list.labels = { count = "Qty", vendor = "Price each", ah = "Time left", profit = "Undercut", unqueue = "" }
    list.tips = {
        profit = "How far below you the cheapest other seller is. A tick means nobody is below you; not checked means no look yet.",
    }
    list.source = Auctions.rows
    list.widths = { count = 40, vendor = 100, ah = 110, profit = 90, unqueue = 40 }
    Auctions.list = list
    local foot = Skin.fs(pane, 12, "dim", "LEFT")
    foot:SetPoint("BOTTOMLEFT", pane, "BOTTOMLEFT", 10, 8)
    foot:SetText("Cancelled items come back by mail.")
    Auctions.foot = foot
    buildEmpty(pane)
    Auctions.paint()
end

ns.Readout.STATES["auction:Auctions"] = function()
    return (Auctions.total or 0) == 0 and "empty" or "results"
end
