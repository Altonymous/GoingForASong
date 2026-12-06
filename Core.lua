local _, ns = ...
local Logic = ns.Logic

ns.entries = {}
ns.merchantOpen = false
ns.session = tostring(time()) .. "-" .. tostring(math.random(1000, 9999))
ns.stat = { scans = 0, sold = 0 }

local function db() return SaibaSelloutDB end
ns.db = db

local CALLER = "GoingForASong"

local function auctionator()
    local a = Auctionator and Auctionator.API and Auctionator.API.v1
    if a and a.GetAuctionPriceByItemID then return a end
end
ns.hasAuctionator = function() return auctionator() ~= nil end

local function ahLookup(byLink, byID, link, itemID)
    local api = auctionator()
    if not api then return nil end
    if link and api[byLink] then
        local ok, v = pcall(api[byLink], CALLER, link)
        if ok and type(v) == "number" then return v end
    end
    if api[byID] then
        local ok, v = pcall(api[byID], CALLER, itemID)
        if ok and type(v) == "number" then return v end
    end
end

-- Gear is priced per item level and suffix; the item ID lookup returns a different, lower row.
local function ahUnitPrice(link, itemID)
    local price = ahLookup("GetAuctionPriceByItemLink", "GetAuctionPriceByItemID", link, itemID)
    if price and price > 0 then return price end
end

function ns.ahAge(e)
    return ahLookup("GetAuctionAgeByItemLink", "GetAuctionAgeByItemID", e.link, e.itemID)
end

-- EllesmereUI Bags answers "which category is this item in"; nothing else does.
local function euiManager()
    local m = _G.EUI_CategoryManager
    if m and m.ClassifyItem and m.GetCategories then return m end
end
ns.hasEUICategories = function() return euiManager() ~= nil end

local function classify(mgr, link, itemID, bag, slot, quality)
    local ok, idx = pcall(mgr.ClassifyItem, mgr, link, itemID, bag, slot, quality)
    if not (ok and type(idx) == "number") then return nil end
    local cats = mgr:GetCategories()
    local cat = cats and cats[idx]
    return cat and cat.name, idx
end

function ns.categoryNames()
    local mgr = euiManager()
    if not mgr then return nil end
    local names = {}
    for i, c in ipairs(mgr:GetCategories() or {}) do names[i] = c.name end
    return names
end

function ns.groupMode()
    local mode = db().opts.groupBy
    if mode == "eui" and not euiManager() then return "none" end
    return mode
end

-- the game paints requirements the character fails (class, armor type, level) in red
local function cannotUse(bag, slot)
    if not (C_TooltipInfo and C_TooltipInfo.GetBagItem) then return false end
    local data = C_TooltipInfo.GetBagItem(bag, slot)
    if not data or not data.lines then return false end
    for i = 2, #data.lines do
        local c = data.lines[i].leftColor
        if c and c.r > 0.9 and c.g < 0.25 and c.b < 0.25 then return true end
    end
    return false
end

function ns.scan()
    local C = C_Container
    local out, missing = {}, false
    local mgr = ns.groupMode() == "eui" and euiManager() or nil
    local lastBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    for bag = 0, lastBag do
        for slot = 1, C.GetContainerNumSlots(bag) or 0 do
            local info = C.GetContainerItemInfo(bag, slot)
            if info and info.itemID and not info.hasNoValue then
                local name, link, quality, _, _, _, _, _, _, icon, sellPrice, _, _, bindType =
                    C_Item.GetItemInfo(info.hyperlink or info.itemID)
                if sellPrice == nil then
                    missing = true
                elseif sellPrice > 0 then
                    local inSet, setList
                    if C.GetContainerItemEquipmentSetInfo then inSet, setList = C.GetContainerItemEquipmentSetInfo(bag, slot) end
                    local e = {
                        bag = bag, slot = slot, itemID = info.itemID,
                        link = link or info.hyperlink, name = name, quality = quality or info.quality or 1,
                        icon = info.iconFileID or icon, count = info.stackCount or 1,
                        vendorUnit = sellPrice, ahUnit = ahUnitPrice(info.hyperlink or link, info.itemID),
                        bound = info.isBound and true or false,
                        boe = (bindType == 2 and not info.isBound) and true or false,
                        inSet = inSet and true or false,
                        setNames = type(setList) == "string" and setList or nil,
                    }
                    if e.bound and not e.inSet then e.unusable = cannotUse(bag, slot) end
                    if mgr then e.category, e.categoryOrder = classify(mgr, e.link, e.itemID, bag, slot, e.quality) end
                    out[#out + 1] = e
                end
            end
        end
    end
    Logic.sortByValue(out)
    ns.entries = out
    ns.missingInfo = missing
    ns.stat.scans = ns.stat.scans + 1
    ns.sellStats = nil
    return out
end

-- sold versus expired listings per item name, from ForeverMail's mail history
function ns.sellsFor(e)
    if ns.sellStats == nil then
        local fm = ForeverMailDB and ForeverMailDB.profile and ForeverMailDB.profile.receivedHistory
        ns.sellStats = fm and Logic.sellStats(fm) or false
    end
    if not ns.sellStats then return nil end
    return ns.sellStats[e.name or ""]
end
ns.hasForeverMail = function()
    return ForeverMailDB ~= nil and ForeverMailDB.profile ~= nil and ForeverMailDB.profile.receivedHistory ~= nil
end

function ns.queue()
    return Logic.queueList(ns.entries, db(), ns.ahAge)
end

-- the vendor's buyback list as it stood before a click, since the game removes the entry on purchase
local function snapshotBuyback()
    local list = {}
    local n = GetNumBuybackItems and GetNumBuybackItems() or 0
    for i = 1, n do
        local link = GetBuybackItemLink and GetBuybackItemLink(i)
        local name, icon, price, qty = GetBuybackItemInfo(i)
        list[i] = { itemID = link and tonumber(link:match("item:(%d+)")), qty = qty,
            link = link, name = name, icon = icon, price = price }
    end
    local old = ns.buyback
    ns.buyback = list
    return old
end

-- Sales made some other way (the game's junk button, Fojji, a bag right-click) still show in the vendor
-- buyback list, so any new entry that this addon did not sell itself is recorded as "Other".
local function recordOutsideSales(old)
    if not old then return end
    local now = time()
    local changed = false
    for _, n in ipairs(Logic.newBuybacks(old, ns.buyback)) do
        if n.itemID then
            local own = Logic.findOwnSale(db(), n.itemID, n.qty, now)
            if own then
                own.claimed = true
            else
                local quality = select(3, C_Item.GetItemInfo(n.link or n.itemID))
                Logic.addSold(db(), { t = now, session = ns.session, itemID = n.itemID, link = n.link,
                    name = n.name, quality = quality or 1, icon = n.icon, count = n.qty or 1,
                    total = n.price or 0, how = "Other", claimed = true })
                changed = true
            end
        end
    end
    if changed and ns.updateUI then ns.updateUI() end
end

local function hookBuyback()
    if ns.buybackHooked or not _G.BuybackItem then return end
    ns.buybackHooked = true
    hooksecurefunc("BuybackItem", function(index)
        local rec = ns.buyback and ns.buyback[index]
        if rec and rec.itemID and Logic.markBuyback(db(), rec.itemID, rec.qty, time()) then
            if ns.updateUI then ns.updateUI() end
        end
    end)
end

local function stillThere(e)
    local info = C_Container.GetContainerItemInfo(e.bag, e.slot)
    return info and info.itemID == e.itemID and not info.isLocked
end

function ns.sellOne(e, how)
    if not ns.merchantOpen then
        print("Going for a Song: open a vendor first.")
        return false
    end
    if not stillThere(e) then return false end
    C_Container.UseContainerItem(e.bag, e.slot)
    Logic.addSold(db(), {
        t = time(), session = ns.session, itemID = e.itemID, link = e.link, name = e.name,
        quality = e.quality, icon = e.icon, count = e.count, total = e.vendorUnit * e.count, how = how or "Click",
    })
    ns.stat.sold = ns.stat.sold + 1
    return true
end

-- list of { e = entry, how = "Queue" }
function ns.sellMany(list, label)
    if #list == 0 then return end
    local queue, total = {}, 0
    for _, t in ipairs(list) do
        queue[#queue + 1] = t
        total = total + t.e.vendorUnit * t.e.count
    end
    local sold, ticker = 0, nil
    ticker = C_Timer.NewTicker(0.12, function()
        local t = table.remove(queue, 1)
        if t and ns.sellOne(t.e, t.how) then sold = sold + 1 end
        if #queue == 0 then
            ticker:Cancel()
            Logic.pruneSold(db(), time())
            print(("Going for a Song: %s sold %d item(s), about %s."):format(label, sold, Logic.plainMoney(total)))
            ns.refresh()
        end
    end)
end

-- one click on a row: sells at once, or asks first when a warning applies
function ns.requestSell(e, how)
    local warnings = Logic.warnings(e, db())
    if #warnings == 0 then
        ns.sellOne(e, how)
        return
    end
    ns.confirmOne(e, warnings, function(noAsk)
        if noAsk then Logic.acknowledge(db(), e.itemID, warnings) end
        ns.sellOne(e, how)
    end)
end

function ns.sellQueue()
    local list = ns.queue()
    if #list == 0 then return end
    local flagged, plain = {}, {}
    for _, e in ipairs(list) do
        local w = Logic.warnings(e, db())
        if #w > 0 then flagged[#flagged + 1] = { e = e, warnings = w } else plain[#plain + 1] = { e = e, how = "Queue" } end
    end
    if #flagged == 0 then
        ns.sellMany(plain, "queue")
        return
    end
    ns.confirmMany(flagged, function(chosen)
        for _, e in ipairs(chosen) do plain[#plain + 1] = { e = e, how = "Queue" } end
        ns.sellMany(plain, "queue")
    end)
end

function ns.autoSell()
    local o = db().opts
    if not (o.autoOnOpen or o.grayOn) then return end
    ns.scan()
    local targets = Logic.autoTargets(ns.entries, db())
    if not o.autoOnOpen then
        local grays = {}
        for _, t in ipairs(targets) do if t.how == "Gray" then grays[#grays + 1] = t end end
        targets = grays
    end
    ns.sellMany(targets, "auto-sell")
end

function ns.refresh()
    ns.scan()
    if ns.updateUI then ns.updateUI() end
end

local function registerScanHook()
    local api = auctionator()
    if not (api and api.RegisterForDBUpdate) then return end
    pcall(api.RegisterForDBUpdate, CALLER, function()
        db().lastScan = time()
        if ns.updateUI then ns.updateUI() end
    end)
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("MERCHANT_SHOW")
frame:RegisterEvent("MERCHANT_CLOSED")
frame:RegisterEvent("MERCHANT_UPDATE")
frame:RegisterEvent("BAG_UPDATE_DELAYED")
frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
frame:RegisterEvent("EQUIPMENT_SETS_CHANGED")

local refreshPending = false
local function refreshSoon()
    if refreshPending or not ns.merchantOpen then return end
    refreshPending = true
    C_Timer.After(0.2, function()
        refreshPending = false
        ns.refresh()
    end)
end

frame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= "GoingForASong" then return end
        SaibaSelloutDB = Logic.fillDefaults(SaibaSelloutDB or {})
    elseif event == "PLAYER_LOGIN" then
        registerScanHook()
        hookBuyback()
        Logic.pruneSold(db(), time())
    elseif event == "MERCHANT_SHOW" then
        ns.merchantOpen = true
        snapshotBuyback()
        if ns.showUI then ns.showUI() end
        C_Timer.After(0.3, function()
            if not ns.merchantOpen then return end
            ns.autoSell()
            ns.refresh()
        end)
    elseif event == "MERCHANT_CLOSED" then
        ns.merchantOpen = false
        if ns.hideUI then ns.hideUI() end
    elseif event == "MERCHANT_UPDATE" then
        recordOutsideSales(snapshotBuyback())
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if ns.missingInfo then refreshSoon() end
    else
        refreshSoon()
    end
end)

SLASH_SELLOUT1 = "/song"
SLASH_SELLOUT2 = "/sellout"
SlashCmdList.SELLOUT = function(msg)
    msg = (msg or ""):lower()
    if msg == "debug" then
        ns.scan()
        local withAH, sets, bound = 0, 0, 0
        for _, e in ipairs(ns.entries) do
            if e.ahUnit then withAH = withAH + 1 end
            if e.inSet then sets = sets + 1 end
            if e.bound then bound = bound + 1 end
        end
        print(("Going for a Song: merchant=%s items=%d withAH=%d inSet=%d bound=%d queue=%d auctionator=%s eui=%s forevermail=%s skin=%s sold=%d"):format(
            tostring(ns.merchantOpen), #ns.entries, withAH, sets, bound, #ns.queue(),
            tostring(auctionator() ~= nil), tostring(euiManager() ~= nil), tostring(ns.hasForeverMail()),
            tostring(ns.skinName or "none"), #db().sold))
    else
        print("Going for a Song opens beside the vendor window. /sellout debug prints counts.")
    end
end
