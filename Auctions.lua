local _, ns = ...
local Skin, Logic = ns.Skin, ns.Logic

-- Auction: Auctions. Your auctions still up, as Going Rate recorded them, with time left and an undercut check.
-- Cancel and Check undercuts need the auction house; away they are drawn greyed.
local Auctions = {}
ns.auctions = Auctions

local AT_AH = "At the auction house."

local function GR()
    return GoingRate and GoingRate.API
end
local function atAH()
    return ns.where() == "auction"
end

-- how many listings sit under yours, neither bait nor your own, and the cheapest of them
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

-- time left counts down from the post, since away nothing newer is known
function Auctions.timeLeft(a, now)
    if not (a.postedAt and a.durationHours) then
        return ""
    end
    local left = a.postedAt + a.durationHours * 3600 - now
    if left <= 0 then
        return "ended or about to"
    end
    local h = math.floor(left / 3600)
    if h >= 1 then
        return "about " .. h .. (h == 1 and " hour" or " hours")
    end
    return "under an hour"
end

local function undercutCell(a)
    local api = GR()
    local look = api and api.GetLatestListings(a.itemId)
    if not (look and look.observedAt) then
        return "|cff8898a8not checked|r"
    end
    local below, units, low = Auctions.undercut(look.tiers, a.unitPrice or 0)
    if below == 0 then
        return { "|cff78d088lowest|r", "checked " .. Logic.ago(time() - look.observedAt) }
    end
    local what = below == 1 and "1 listing" or (below .. " listings")
    if units > 0 then
        what = what .. ", " .. units .. " units"
    end
    return {
        "|cffff5a5a" .. what .. " below|r",
        "lowest " .. Logic.money(low) .. " |cffff5a5a" .. Logic.money((a.unitPrice or 0) - low) .. " under|r",
    }
end

function Auctions.rows()
    local api = GR()
    local mine = api and api.GetMyAuctions() or {}
    local here, now = atAH(), time()
    local out, under = {}, 0
    for _, a in ipairs(mine) do
        local cell = undercutCell(a)
        if type(cell) == "table" and cell[1]:find("below") then
            under = under + 1
        end
        local itemID = a.itemId
        out[#out + 1] = {
            kind = "log",
            itemID = itemID,
            name = a.itemName or ("item " .. tostring(itemID)),
            icon = C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID) or 134400,
            quality = itemID and select(3, C_Item.GetItemInfo(itemID)) or nil,
            auction = a,
            cells = {
                count = tostring(a.quantity or ""),
                vendor = Logic.money(a.unitPrice or 0),
                ah = Auctions.timeLeft(a, now),
                profit = cell,
            },
            button = {
                label = "Cancel",
                enabled = here,
                tip = not here and AT_AH or nil,
                onClick = function(rec)
                    Auctions.cancel(rec.auction)
                end,
            },
        }
    end
    Auctions.undercutCount, Auctions.total = under, #mine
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
    Auctions.bar.text:SetText(
        "Checking " .. #items .. (#items == 1 and " item" or " items") .. ": rows fill in as each check ends."
    )
end

function Auctions.paint()
    local b = Auctions.bar
    if not b then
        return
    end
    local here = atAH()
    b.check.enabled = here
    b.check:SetAlpha(here and 1 or 0.45)
    local n, total = Auctions.undercutCount or 0, Auctions.total or 0
    b.text:SetText(total == 0 and "No auctions up." or (n .. " of " .. total .. " auctions undercut"))
    Auctions.foot:SetShown(not here)
end

function Auctions.build(pane)
    if Auctions.bar then
        return
    end
    local bar = CreateFrame("Frame", nil, pane)
    bar:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
    bar:SetPoint("TOPRIGHT", pane, "TOPRIGHT", 0, 0)
    bar:SetHeight(40)
    bar.check = Skin.button(bar, "Check undercuts", 150, 26, 13)
    bar.check:SetPoint("LEFT", bar, "LEFT", 8, 0)
    bar.check:SetScript("OnClick", function(self)
        if self.enabled then
            Auctions.check()
        end
    end)
    bar.check:SetScript("OnEnter", function(self)
        if self.enabled then
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
        GameTooltip:AddLine("Check undercuts", 1, 1, 1)
        GameTooltip:AddLine(AT_AH, 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    bar.check:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    bar.text = Skin.fs(bar, 13, "text", "LEFT")
    bar.text:SetPoint("LEFT", bar.check, "RIGHT", 12, 0)
    Auctions.bar = bar

    local holder = CreateFrame("Frame", nil, pane)
    holder:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, 0)
    holder:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", 0, 30)
    local list = ns.PlaceList.new(
        holder,
        "gfas:auctions",
        { count = true, vendor = true, ah = true, profit = true, unqueue = true }
    )
    list.labels = { count = "Quantity", vendor = "Price each", ah = "Time left", profit = "Undercut", unqueue = "" }
    list.source = Auctions.rows
    -- room for "3 listings, 45 units below" and "lowest 44c 3c under" without cutting them off
    list.widths = { ah = 130, profit = 230, unqueue = 80 }
    Auctions.list = list

    local foot = Skin.fs(pane, 11, "dim", "LEFT")
    foot:SetPoint("BOTTOMLEFT", pane, "BOTTOMLEFT", 10, 8)
    foot:SetPoint("RIGHT", pane, "RIGHT", -10, 0)
    foot:SetText(
        "Time left counts down from when each auction was posted. Sold, expired or cancelled shows once its mail is read at a mailbox."
    )
    Auctions.foot = foot
    Auctions.paint()
end
