local _, ns = ...
local Icons = ns.Icons

local R = {}
ns.vendorReturns = R

local TOP_H = 58
local AT_VENDOR = "At a vendor."

function R.here()
    return ns.merchantOpen and ns.where() == "vendor" or false
end

local function qualityOf(link)
    return link and select(3, C_Item.GetItemInfo(link)) or 1
end

function R.saleRow(b, here)
    return {
        kind = "log",
        buyback = b,
        icon = b.icon,
        quality = qualityOf(b.link),
        link = b.link or false,
        itemID = b.itemID or false,
        name = b.name or "?",
        cells = { count = tostring(b.qty or 1), profit = Icons.gain(b.price or 0) },
        buttons = {
            {
                icon = "buyBack",
                enabled = here,
                tip = not here and AT_VENDOR or false,
                onClick = function(rec)
                    ns.buyBack(rec)
                end,
            },
        },
        onClick = function() end,
    }
end

function R.rows()
    local out, here = {}, R.here()
    local list = ns.readBuyback()
    for i = #list, 1, -1 do
        out[#out + 1] = R.saleRow(list[i], here)
    end
    return out
end

function R.build(pane)
    if R.top then
        return
    end
    R.top = ns.PlaceList.top(pane, TOP_H, 0)
    local holder = CreateFrame("Frame", nil, pane)
    holder:SetPoint("TOPLEFT", R.top, "BOTTOMLEFT", 0, -2)
    holder:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", 0, 0)
    local list = ns.PlaceList.new(holder, "gfas:buyback", { count = true, profit = true, unqueue = true })
    list.labels = { count = "Count", profit = "Sold For", unqueue = "" }
    list.widths = { count = 60, profit = 110, unqueue = 40 }
    list.source = R.rows
    R.list, R.holder = list, holder
    pane.need = list.need
    R.paint()
end

function R.paint()
    if not R.top then
        return
    end
    local list = R.here() and ns.readBuyback() or {}
    local earned = 0
    for _, b in ipairs(list) do
        earned = earned + (b.price or 0)
    end
    local n = #list
    if n == 0 then
        R.top.head:SetText("Nothing sold this visit")
        R.top.line:SetText("Items you sell here show up to buy back.")
    else
        R.top.head:SetText("Sold " .. n .. (n == 1 and " item" or " items") .. " for " .. Icons.gain(earned))
        R.top.line:SetText("Buy back anything sold on this visit.")
    end
    R.holder:SetShown(n > 0)
    if n > 0 and not R.list.data and R.list.list:IsVisible() then
        R.list.data = R.rows()
        ns.bags.drawInto(R.list)
    end
end

ns.Readout.STATES["vendor:Buyback"] = function()
    return R.holder and R.holder:IsShown() and "sold" or "empty"
end
