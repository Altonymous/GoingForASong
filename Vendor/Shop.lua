local _, ns = ...
local Skin, Icons = ns.Skin, ns.Icons
local V = ns.VendorStock

local Shop = {}
ns.vendorShop = Shop

local PIN_ROWS, ROW_H, HEAD_H = 8, 30, 58
local AT_VENDOR = "At a vendor."
local AWAY = "Your pinned items and what the vendor sells show here at a vendor."
local COLS = { have = 250, keep = 330, buy = 410, cost = 470 }

local function qualityOf(link)
    return link and select(3, C_Item.GetItemInfo(link)) or 1
end

local function colText(parent, x, text)
    local t = Skin.fs(parent, 12, "dim", "RIGHT")
    t:SetPoint("RIGHT", parent, "LEFT", x, 0)
    if text then
        t:SetText(text)
    end
    return t
end

local function numberBox(row, x, field, onSet)
    local box = Skin.editBox(row, 52, 5, 22)
    box:SetPoint("RIGHT", row, "LEFT", x, 0)
    box.dumpName = field
    box:SetScript("OnTextChanged", function(self, user)
        if user and row.line then
            onSet(row.line, self:GetNumber() or 0)
            Shop.paintPins()
        end
    end)
    return box
end

local function pinRow(block, i)
    local r = CreateFrame("Button", nil, block)
    r:SetHeight(ROW_H)
    r:SetPoint("TOPLEFT", block, "TOPLEFT", 0, -HEAD_H - (i - 1) * ROW_H)
    r:SetPoint("RIGHT", block, "RIGHT")
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(24, 24)
    r.icon:SetPoint("LEFT", r, "LEFT", 10, 0)
    r.name = Skin.fs(r, 12, "text", "LEFT")
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
    r.name:SetWidth(160)
    r.have = colText(r, COLS.have)
    r.keep = numberBox(r, COLS.keep, "keepOnHand", function(line, n)
        V.setKeep(line.it.itemID, n)
    end)
    r.buyBox = numberBox(r, COLS.buy, "buyAmount", function(line, n)
        V.want[line.it.itemID] = n
    end)
    r.cost = colText(r, COLS.cost)
    r.cart = Icons.button(r, "buyFromVendor")
    r.cart:SetPoint("LEFT", r, "LEFT", COLS.cost + 8, 0)
    r.cart:SetScript("OnClick", function()
        local l = r.line and V.line(r.line.it)
        if l then
            V.buy(l.it, l.buy)
            ns.refresh()
        end
    end)
    r.unpin = Icons.button(r, "unpin")
    r.unpin:SetPoint("LEFT", r.cart, "RIGHT", 4, 0)
    r.unpin:SetScript("OnClick", function()
        if r.line then
            V.pin(r.line.it.itemID, false)
        end
    end)
    r:Hide()
    return r
end

local function buildRepair(pane)
    local s = CreateFrame("Button", nil, pane)
    s:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
    s:SetPoint("RIGHT", pane, "RIGHT")
    s:SetHeight(40)
    s.bg = Skin.tex(s, "BACKGROUND", "header")
    s.bg:SetAllPoints()
    s.arrow = Skin.arrow(s, 10)
    s.arrow.region:SetPoint("TOPLEFT", s, "TOPLEFT", 8, -12)
    s.text = Skin.fs(s, 12, "text", "LEFT")
    s.text:SetPoint("TOPLEFT", s, "TOPLEFT", 28, -13)
    s.items = Skin.fs(s, 12, "dim", "LEFT")
    s.items:SetPoint("TOPLEFT", s.text, "BOTTOMLEFT", 0, -6)
    s.items:SetPoint("RIGHT", s, "RIGHT", -50, 0)
    s.repair = Icons.button(s, "repairForAuction")
    s.repair:SetPoint("TOPRIGHT", s, "TOPRIGHT", -10, -6)
    s.repair:SetScript("OnClick", function()
        ns.offerRepairs()
    end)
    s:SetScript("OnClick", function()
        Shop.repairOpen = not Shop.repairOpen
        Shop.paintPins()
    end)
    s:Hide()
    Shop.strip = s
end

local function buildPins(pane)
    local b = CreateFrame("Frame", nil, pane)
    b:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
    b:SetPoint("RIGHT", pane, "RIGHT")
    b.title = Skin.fs(b, 14, "accent", "LEFT")
    b.title:SetPoint("TOPLEFT", b, "TOPLEFT", 10, -10)
    b.title:SetText("Pinned")
    b.sum = Skin.fs(b, 12, "text", "LEFT")
    b.sum:SetPoint("LEFT", b.title, "RIGHT", 12, 0)
    b.refill = Icons.button(b, "refill", { main = true })
    b.refill:SetPoint("TOPRIGHT", b, "TOPRIGHT", -10, -6)
    b.refill:SetScript("OnClick", function()
        V.refill(V.refillPlan(V.pinnedHere(V.items())))
    end)
    b.auto = Icons.button(b, "refillOnOpening")
    b.auto:SetPoint("RIGHT", b.refill, "LEFT", -6, 0)
    b.auto.lit = Skin.tex(b.auto, "OVERLAY", "accent")
    b.auto.lit:SetAllPoints()
    b.auto.lit:SetAlpha(0.35)
    b.auto:SetScript("OnClick", function()
        local o = ns.db().opts
        o.vendorRefillOnOpen = not o.vendorRefillOnOpen
        Shop.paintPins()
    end)
    b.heads = CreateFrame("Frame", nil, b)
    b.heads:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -38)
    b.heads:SetPoint("RIGHT", b, "RIGHT")
    b.heads:SetHeight(18)
    for key, text in pairs({ have = "Have", keep = "Keep On Hand", buy = "Buy", cost = "Cost" }) do
        colText(b.heads, COLS[key], text)
    end
    b.rows = {}
    for i = 1, PIN_ROWS do
        b.rows[i] = pinRow(b, i)
    end
    Shop.pins = b
end

local function buildSale(pane)
    local h = CreateFrame("Frame", nil, pane)
    h:SetPoint("RIGHT", pane, "RIGHT")
    h:SetHeight(34)
    h.title = Skin.fs(h, 14, "accent", "LEFT")
    h.title:SetPoint("LEFT", h, "LEFT", 10, 0)
    h.title:SetText("For sale")
    h.count = Skin.fs(h, 12, "dim", "LEFT")
    h.count:SetPoint("LEFT", h.title, "RIGHT", 8, 0)
    local box = Skin.textBox(h, 200, 60, 22)
    box:SetPoint("RIGHT", h, "RIGHT", -10, 0)
    box.dumpName = "filter"
    box.hint = Skin.fs(box, 12, "dim", "LEFT")
    box.hint:SetPoint("LEFT", box, "LEFT", 8, 0)
    box.hint:SetText("Filter")
    box:SetScript("OnTextChanged", function(self)
        self.hint:SetShown((self:GetText() or "") == "")
        ns.refresh()
    end)
    h.filter = box
    Shop.sale = h
    local holder = CreateFrame("Frame", nil, pane)
    holder:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, 0)
    holder:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", 0, 0)
    local list = ns.PlaceList.new(holder, "gfas:vendorbuy", { profit = true, unqueue = true })
    list.labels = { profit = "Price", unqueue = "" }
    list.widths = { profit = 110, unqueue = 40 }
    list.source = Shop.rows
    Shop.list, Shop.holder = list, holder
end

function Shop.build(pane)
    if Shop.pins then
        return
    end
    Shop.pane = pane
    buildRepair(pane)
    buildPins(pane)
    buildSale(pane)
    Shop.away = Skin.fs(pane, 13, "dim", "LEFT")
    Shop.away:SetPoint("TOPLEFT", pane, "TOPLEFT", 12, -12)
    Shop.away:SetPoint("RIGHT", pane, "RIGHT", -12, 0)
    Shop.away:SetText(AWAY)
    Shop.paint()
end

local function priceText(it)
    if not it.money then
        return "|cff8898a8other cost|r"
    end
    return Icons.coins(it.price) .. (it.stack > 1 and (" |cff8898a8per " .. it.stack .. "|r") or "")
end

function Shop.saleRow(it)
    local pinned = V.pinned(it.itemID)
    return {
        kind = "log",
        icon = it.icon,
        quality = qualityOf(it.link),
        link = it.link or false,
        itemID = it.itemID,
        name = it.name,
        tag = it.left >= 0 and ("  |cff8898a8" .. it.left .. " left|r") or "",
        cells = { profit = priceText(it) },
        buttons = {
            {
                icon = pinned and "unpin" or "pin",
                enabled = true,
                onClick = function()
                    V.pin(it.itemID, not pinned)
                end,
            },
        },
        onClick = function() end,
    }
end

function Shop.rows()
    local out, q = {}, (Shop.sale.filter:GetText() or ""):lower()
    for _, it in ipairs(V.items()) do
        if q == "" or it.name:lower():find(q, 1, true) then
            out[#out + 1] = Shop.saleRow(it)
        end
    end
    return out
end

function Shop.here()
    return ns.merchantOpen and ns.where() == "vendor" or false
end

local function sumText(plan)
    if V.refilled and V.spent then
        return "refilled " .. Icons.cost(V.spent)
    elseif V.skipped then
        return "|cffe06060Refill skipped: it costs " .. ns.Logic.plainMoney(V.skipped) .. ", over your limit.|r"
    elseif plan.count == 0 then
        return "nothing to refill"
    end
    return plan.count .. " to refill, " .. Icons.coins(plan.cost)
end

local function setUnlessTyping(box, n)
    if not (box.HasFocus and box:HasFocus()) then
        box:SetText(tostring(n))
    end
end

local function paintRow(r, l, here)
    local it = l.it
    local q = qualityOf(it.link)
    r.line = l
    r.rec = { name = it.name, icon = it.icon, quality = q, itemID = it.itemID, link = it.link, cells = {} }
    r.icon:SetTexture(it.icon)
    r.name:SetText((ns.BagWin.qualityHex(q) or "") .. it.name .. "|r")
    r.have:SetText(tostring(l.have))
    setUnlessTyping(r.keep, l.keep)
    setUnlessTyping(r.buyBox, l.buy)
    r.cost:SetText(it.money and Icons.coins(l.cost) or "")
    local off = not here and AT_VENDOR or (not it.money and "Costs something other than gold.") or false
    Icons.dim(r.cart, off or l.buy <= 0, off)
    r:Show()
end

local function toRepair(here)
    if not (here and CanMerchantRepair and CanMerchantRepair()) then
        return {}
    end
    return (ns.Logic.toRepair(ns.entries or {}, ns.db(), ns.db().opts, ns.ahAge))
end

local function repairSum(list)
    local total, names = 0, {}
    for _, e in ipairs(list) do
        total = total + (e.repair or 0)
        names[#names + 1] = (e.name or "?") .. " " .. Icons.cost(e.repair or 0)
    end
    return total, names
end

function Shop.paintRepair(here)
    local s, list = Shop.strip, toRepair(here)
    s:SetShown(#list > 0)
    if #list == 0 then
        return nil
    end
    local total, names = repairSum(list)
    s.text:SetText(
        #list .. (#list == 1 and " auction item needs" or " auction items need") .. " repair  " .. Icons.cost(total)
    )
    s.items:SetText(Shop.repairOpen and table.concat(names, ", ") or "")
    s.items:SetShown(Shop.repairOpen and true or false)
    s.arrow.Point(Shop.repairOpen and "down" or "right")
    s:SetHeight(Shop.repairOpen and 64 or 40)
    return s
end

function Shop.paintPins()
    local b = Shop.pins
    local here = Shop.here()
    local strip = Shop.paintRepair(here)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", strip or Shop.pane, strip and "BOTTOMLEFT" or "TOPLEFT", 0, 0)
    b:SetPoint("RIGHT", Shop.pane, "RIGHT")
    local lines = here and V.pinnedHere(V.items()) or {}
    b:SetShown(#lines > 0)
    for i, r in ipairs(b.rows) do
        if lines[i] then
            paintRow(r, lines[i], here)
        else
            r.line, r.rec = nil, nil
            r:Hide()
        end
    end
    local n = math.min(#lines, PIN_ROWS)
    b:SetHeight(HEAD_H + n * ROW_H + 8)
    local plan = V.refillPlan(lines)
    b.sum:SetText(sumText(plan))
    Icons.dim(b.refill, plan.count == 0, false)
    b.auto.lit:SetShown(ns.db().opts.vendorRefillOnOpen and true or false)
    Shop.sale:ClearAllPoints()
    local above = #lines > 0 and b or strip
    Shop.sale:SetPoint("TOPLEFT", above or Shop.pane, above and "BOTTOMLEFT" or "TOPLEFT", 0, 0)
    Shop.sale:SetPoint("RIGHT", Shop.pane, "RIGHT")
end

function Shop.paint()
    if not Shop.pins then
        return
    end
    local here = Shop.here()
    Shop.away:SetShown(not here)
    Shop.sale:SetShown(here)
    Shop.holder:SetShown(here)
    Shop.paintPins()
    if not here then
        return
    end
    local n = GetMerchantNumItems and GetMerchantNumItems() or 0
    Shop.sale.count:SetText(tostring(n))
    if not Shop.list.data and Shop.list.list:IsVisible() then
        Shop.list.data = Shop.rows()
        ns.bags.drawInto(Shop.list)
    end
end

ns.Readout.STATES["vendor:Buy"] = function()
    if not Shop.pins or not Shop.pins:IsShown() then
        return Shop.away and Shop.away:IsShown() and "away" or "forSale"
    end
    return V.refilled and "refilled" or "pinned"
end
