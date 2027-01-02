local _, ns = ...
local Logic, BagLogic, Skin = ns.Logic, ns.BagLogic, ns.Skin

local PAD, TIER_H = ns.PostPanel.PAD, ns.PostPanel.TIER_H

local panel
local offset = 0
local failure, failureFor

local function busyLabel(block)
    return ({ [ns.AH_BUSY] = "Scanning...", [ns.AH_POSTING] = "Posting...", [ns.AH_CHECKING] = "Checking..." })[block or false]
end

local function coins(n)
    if not n then
        return "-"
    end
    if GetMoneyString then
        local ok, s = pcall(GetMoneyString, math.floor(n + 0.5), true)
        if ok and s then
            return s
        end
    end
    return Logic.money(n)
end

local function current()
    return ns.bags and ns.bags.postNextE
end

local function typedPrice()
    local g = tonumber(panel.gold:GetText()) or 0
    local s = tonumber(panel.silver:GetText()) or 0
    local c = tonumber(panel.copper:GetText()) or 0
    local n = g * 10000 + s * 100 + c
    return n > 0 and n or nil
end

local function showPrice(price)
    local g, s, c = Logic.splitCopper(price or 0)
    panel.gold:SetText(price and tostring(g) or "")
    panel.silver:SetText(price and tostring(s) or "")
    panel.copper:SetText(price and tostring(c) or "")
end

local function followed(e, tiers)
    local want = ns.pickedPrice(e)
    for i, t in ipairs(tiers or {}) do
        if want and t.price == want then
            return i
        end
        if not want and not t.mine and not t.bait then
            return i
        end
    end
end

local function howWorkedOut(e, price, tiers, at)
    if ns.sale(e).price then
        return "Typed by you"
    end
    if ns.usingHistory(e) then
        local _, from = ns.marketPrice(e.link, e.itemID)
        return (from == "full" or from == "browse") and "From your last auction house scan"
            or "From the last price seen"
    end
    local t = at and tiers[at]
    if not (t and price) then
        return ""
    end
    local under = t.price - price
    if under > 0 then
        return coins(under) .. " under " .. coins(t.price)
    end
    return "Matching " .. coins(t.price)
end

local function paintTier(row, t, lit)
    if not t then
        return row:Hide()
    end
    local bait = t.bait and true or false
    local yours = t.mine and "  |cff8898a8yours|r" or ""
    row.price:SetText(coins(t.price) .. yours)
    row.qty:SetText(tostring(t.qty))
    row.hook:SetShown(bait)
    row.strikeP:SetShown(bait)
    row.strikeQ:SetShown(bait)
    row:SetAlpha(bait and 0.6 or 1)
    row.lit:SetShown(lit)
    row.bar:SetShown(lit)
    row:Show()
end

local function paintListFoot(tiers, state, max)
    local none = (state == "none" or state == "failed") and #tiers == 0
    panel.empty:SetShown(none or (#tiers == 0 and state ~= nil))
    panel.empty:SetText(none and "Nobody is selling this right now." or "Checking the auction house...")
    panel.more:SetText(
        #tiers > max and ((offset + 1) .. "-" .. math.min(#tiers, offset + max) .. " of " .. #tiers) or ""
    )
end

local function paintTiers(e)
    local tiers = ns.priceTiers(e) or {}
    local state = ns.priceState(e)
    local at = followed(e, tiers)
    local max = math.max(1, #panel.tiers - (panel.noteRows or 0))
    offset = math.max(0, math.min(offset, #tiers - max))
    for i, row in ipairs(panel.tiers) do
        local n = i + offset
        local t = i <= max and tiers[n] or nil
        row.tier = t
        paintTier(row, t, n == at)
    end
    paintListFoot(tiers, state, max)
    return tiers, at
end

local function belowVendor(e)
    local p = e.vendorUnit and e.vendorUnit > 0 and Logic.profitEa(e, ns.db().opts)
    return p and p < 0
end

function ns.postAge()
    if not (panel and panel:IsShown()) then
        return
    end
    local e = current()
    local age = e and ns.priceAge(e)
    local state = e and ns.priceState(e)
    if state == "checking" then
        panel.age:SetText("checking...")
    elseif age then
        panel.age:SetText("checked " .. age .. "s ago")
    else
        panel.age:SetText("not checked yet")
    end
end

local function paintName(e)
    panel.icon:SetTexture(e.icon)
    local hex = e.quality
            and ITEM_QUALITY_COLORS
            and ITEM_QUALITY_COLORS[e.quality]
            and ITEM_QUALITY_COLORS[e.quality].hex
        or "|cffffffff"
    panel.name:SetText(hex .. (e.name or "?") .. "|r")
    local keep = ns.keepOf(e)
    panel.name:ClearAllPoints()
    panel.name:SetPoint(keep > 0 and "BOTTOMLEFT" or "LEFT", panel.icon, "RIGHT", 10, keep > 0 and 2 or 0)
    panel.name:SetPoint("RIGHT", panel, "RIGHT", -PAD, 0)
    panel.keepLine:SetText(keep > 0 and ("Protected " .. keep) or "")
end

local function paintFields(e)
    if not panel.qty:HasFocus() then
        panel.qty:SetText(tostring(ns.saleQty(e)))
    end
    local hours = ns.saleHours(e)
    for _, b in ipairs(panel.durations) do
        b.bg:SetColorTexture(unpack(b.hours == hours and Skin.style.tabOn or Skin.style.tabOff))
        b.text:SetTextColor(unpack(b.hours == hours and Skin.style.accent or Skin.style.dim))
    end
    e.liveUnit = ns.listingFor(e)
    local price = e.liveUnit
    local typing = panel.gold:HasFocus() or panel.silver:HasFocus() or panel.copper:HasFocus()
    if not typing then
        showPrice(price)
    end
    return price
end

local function paintNote(e)
    local block = ns.postBlock(e)
    local busy = busyLabel(block)
    if failureFor ~= e.itemID then
        failure = nil
    end
    local warn = not (failure or block)
            and belowVendor(e)
            and ("|cffffcc00Below vendor price (" .. coins(e.vendorUnit) .. " each): vendoring pays more.|r")
        or nil
    local note = not busy and (block or failure or warn) or nil
    panel.note:SetText(note or "")
    panel.note:SetShown(note ~= nil)
    panel.noteRows = note and math.ceil((panel.note:GetStringHeight() + 10) / TIER_H) or 0
    return block, busy
end

local function paintValues(e, price)
    local qty = ns.saleQty(e)
    local o = ns.db().opts
    local get = price and math.floor(Logic.netAH(price, o) * qty) or nil
    local deposit = ns.deposit(e)
    panel.vals.get:SetText(coins(get))
    panel.vals.deposit:SetText(coins(deposit))
    local ea = e.vendorUnit and Logic.profitEa(e, o)
    local profit = ea and math.floor(ea * qty + 0.5)
    panel.vals.profit:SetText(profit and ((profit >= 0 and "+" or "-") .. coins(math.abs(profit))) or "-")
    if profit and profit < 0 then
        panel.vals.profit:SetTextColor(1, 0.4, 0.4)
    else
        panel.vals.profit:SetTextColor(0.4, 0.85, 0.4)
    end
end

function ns.postRefresh()
    if not panel then
        return
    end
    local B = ns.bags
    local e = current()
    local on = ns.where() == "auction" and e and B and B.frame and B.frame:IsShown() and not B.offline
    panel:SetShown(on and true or false)
    if not on then
        return
    end
    paintName(e)
    local price = paintFields(e)
    local block, busy = paintNote(e)
    local tiers, at = paintTiers(e)
    panel.how:SetText(howWorkedOut(e, price, tiers, at))
    ns.postAge()
    paintValues(e, price)
    panel.post.text:SetText(busy or "Post")
    panel.post:SetEnabled(block == nil)
    panel.post.glyph:SetDesaturated(block ~= nil)
    panel.post.text:SetTextColor(unpack(block and Skin.style.dim or Skin.style.accent))
end

local NOT_POSTED =
    "Not posted: the auction house did not take it (a scan may be running). It is still queued; try again in a moment."

local function postNow()
    local e = current()
    if not (e and ns.where() == "auction") or ns.postWaiting() then
        return
    end
    local function done(ok)
        if not ok then
            failure, failureFor = NOT_POSTED, e.itemID
            return ns.postRefresh()
        end
        ns.dequeue(e)
        local B = ns.bags
        B.posted = (B.posted or 0) + 1
        B.done = B.done or {}
        B.done[BagLogic.stackKey(e)] = true
        B.chosenNext = nil
        failure = nil
        B.update()
    end
    local res = ns.postOne(e)
    if res == "pending" then
        ns.onPosted(done)
        ns.postRefresh()
    elseif res then
        done(true)
    else
        failure, failureFor = ns.postBlock(e) == nil and ns.postFailure or nil, e.itemID
        ns.postRefresh()
    end
end

StaticPopupDialogs.GOINGFORASONG_POST_LOSS = {
    text = "%s\n\nPosting at this price earns less than selling to a vendor. Post anyway?",
    button1 = "Post anyway",
    button2 = CANCEL,
    OnAccept = function()
        postNow()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

function GoingForASong_Post()
    local e = current()
    if not (e and ns.where() == "auction") then
        return
    end
    if belowVendor(e) then
        StaticPopup_Show(
            "GOINGFORASONG_POST_LOSS",
            (e.name or "This item") .. ": " .. coins(ns.listingFor(e)) .. " each, a vendor pays " .. coins(e.vendorUnit)
        )
        return
    end
    postNow()
end

local function sendTo(act)
    local e = current()
    if not e then
        return
    end
    local d = ns.db()
    Logic.doneOnce(d, e.itemID, "auction")
    Logic.setQueue(d, e.itemID, act)
    ns.bags.chosenNext = nil
    ns.bags.update()
end

function GoingForASong_Skip()
    if current() and ns.bags.skipNext then
        ns.bags.skipNext()
    end
end

local function build()
    ns.PostPanel.build()
end

ns.priceChanged = function()
    ns.refresh()
end
ns.onPriceTick = function()
    ns.postAge()
end

ns.Post = {
    current = current,
    typedPrice = typedPrice,
    sendTo = sendTo,
    setPanel = function(p)
        panel = p
    end,
    scroll = function(delta)
        offset = offset - delta
    end,
}

function ns.postPanelInit()
    if not panel and ns.bags and ns.bags.frame then
        build()
    end
end
