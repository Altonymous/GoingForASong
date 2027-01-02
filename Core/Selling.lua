local _, ns = ...
local Logic = ns.Logic
local db = ns.db

function ns.readBuyback()
    local list = {}
    local n = GetNumBuybackItems and GetNumBuybackItems() or 0
    for i = 1, n do
        local link = GetBuybackItemLink and GetBuybackItemLink(i)
        local name, icon, price, qty = GetBuybackItemInfo(i)
        list[i] = {
            index = i,
            itemID = link and tonumber(link:match("item:(%d+)")),
            qty = qty,
            link = link,
            name = name,
            icon = icon,
            price = price,
        }
    end
    return list
end

local function snapshotBuyback()
    local list = ns.readBuyback()
    local old = ns.buyback
    ns.buyback = list
    return old
end

ns.snapshotBuyback = snapshotBuyback

function ns.stillThere(e)
    local info = C_Container.GetContainerItemInfo(e.bag, e.slot)
    return info and info.itemID == e.itemID and not info.isLocked
end

local function recordSale(e, how, count)
    local category = ns.classifyForSold(e)
    Logic.addSold(db(), {
        t = time(),
        session = ns.session,
        itemID = e.itemID,
        link = e.link,
        name = e.name,
        quality = e.quality,
        icon = e.icon,
        count = count,
        total = e.vendorUnit * count,
        how = how or "Click",
        category = category,
    })
    ns.stat.sold = ns.stat.sold + 1
end

local reserved = {}

local function emptySlot()
    local C = C_Container
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
        for slot = 1, C.GetContainerNumSlots(bag) or 0 do
            if not reserved[bag .. ":" .. slot] and not C.GetContainerItemInfo(bag, slot) then
                return bag, slot
            end
        end
    end
end

local function sellPart(e, take, how)
    local bag, slot = emptySlot()
    if not bag then
        return false
    end
    local key = bag .. ":" .. slot
    reserved[key] = true
    C_Container.SplitContainerItem(e.bag, e.slot, take)
    C_Container.PickupContainerItem(bag, slot)
    local tries = 0
    local function sell()
        tries = tries + 1
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info and info.itemID == e.itemID and not info.isLocked then
            reserved[key] = nil
            if not ns.merchantOpen then
                return
            end
            C_Container.UseContainerItem(bag, slot)
            recordSale(e, how, take)
            ns.refresh()
        elseif tries < 20 then
            C_Timer.After(0.1, sell)
        else
            reserved[key] = nil
        end
    end
    C_Timer.After(0.1, sell)
    return true
end

function ns.sellOne(e, how, take)
    if not ns.merchantOpen then
        return false
    end
    if not ns.stillThere(e) then
        return false
    end
    if e.vendorUnit == 0 then
        return false
    end
    if take and take < e.count then
        return sellPart(e, take, how)
    end
    C_Container.UseContainerItem(e.bag, e.slot)
    if how == "Queue" then
        Logic.spendAmt(db(), e, "vendor")
    end
    Logic.clearOnce(db(), e.itemID, "vendor")
    recordSale(e, how, e.count)
    return true
end

function ns.sellItem(row)
    local stacks = row.stacks or { row }
    local keep = Logic.partProtect(db(), row.itemID, "vendor")
    local list = {}
    if keep then
        for _, t in ipairs(Logic.sellPlan(stacks, keep)) do
            list[#list + 1] = { e = t.e, how = "Click", take = t.take < t.e.count and t.take or nil }
        end
    else
        for _, st in ipairs(stacks) do
            list[#list + 1] = { e = st, how = "Click" }
        end
    end
    ns.sellMany(list)
end

function ns.sellMany(list)
    if #list == 0 then
        return
    end
    local queue = {}
    for _, t in ipairs(list) do
        queue[#queue + 1] = t
    end
    local ticker
    ticker = C_Timer.NewTicker(0.12, function()
        local t = table.remove(queue, 1)
        if t then
            ns.sellOne(t.e, t.how, t.take)
        end
        if #queue == 0 then
            ticker:Cancel()
            Logic.pruneSold(db(), time())
            ns.refresh()
        end
    end)
end

function ns.autoSell()
    local o = db().opts
    ns.scan()
    local targets = {}
    for _, t in ipairs(Logic.autoTargets(ns.entries, db())) do
        if t.how == "Queue" or (t.how == "Auto" and o.autoOnOpen) or t.how == "Gray" then
            targets[#targets + 1] = t
        end
    end
    ns.sellMany(targets)
end

function ns.buyBack(rec)
    if not ns.merchantOpen then
        return
    end
    local sale = rec.buyback
    for i = GetNumBuybackItems() or 0, 1, -1 do
        local link = GetBuybackItemLink(i)
        local qty = select(4, GetBuybackItemInfo(i))
        local id = link and tonumber(link:match("item:(%d+)"))
        if (sale.link and link == sale.link) or (not sale.link and id == sale.itemID and qty == sale.qty) then
            snapshotBuyback()
            BuybackItem(i)
            C_Timer.After(0.3, function()
                snapshotBuyback()
                ns.refresh()
            end)
            return
        end
    end
    ns.alert("Going for a Song: " .. (sale.name or "that item") .. " is no longer in the merchant's buyback list.")
end

local HEARTHSTONE = 6948

local QUEST_CLASS = Enum and Enum.ItemClass and Enum.ItemClass.Questitem or 12

local function isQuestItem(bag, slot, itemID)
    local q = C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(bag, slot)
    if type(q) == "table" and (q.isQuestItem or q.questID) then
        return true
    end
    local instant = C_Item.GetItemInfoInstant or _G.GetItemInfoInstant
    local classID = instant and select(6, instant(itemID))
    return classID == QUEST_CLASS
end

function ns.bagRange()
    return 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
end

local function scannedSlot(bag, slot, before)
    local e = ns.readSlot(bag, slot)
    if not e or e.itemID == HEARTHSTONE then
        return nil
    end
    if e.vendorUnit == nil then
        return ns.lastComplete(before, e), true
    end
    if e.vendorUnit == 0 and isQuestItem(bag, slot, e.itemID) then
        return nil
    end
    return e
end

function ns.scan()
    local C = C_Container
    Logic.expireIgnores(db(), time(), UnitLevel and UnitLevel("player") or 1)
    local out, missing, before = {}, false, ns.slotIndex(ns.entries)
    local first, last = ns.bagRange()
    for bag = first, last do
        for slot = 1, C.GetContainerNumSlots(bag) or 0 do
            local e, partial = scannedSlot(bag, slot, before)
            if partial then
                missing = true
            end
            out[#out + 1] = e
        end
    end
    Logic.sortByValue(out)
    ns.entries = out
    ns.missingInfo = missing
    ns.stat.scans = ns.stat.scans + 1
    ns.sellStats = nil
    return out
end

function ns.recommendation(e)
    return Logic.recommend(e, db(), ns.ahAge(e))
end

local function slotKey(e)
    return e.bag .. ":" .. e.slot
end

function ns.slotIndex(entries)
    local index = {}
    for _, e in ipairs(entries or {}) do
        index[slotKey(e)] = e
    end
    return index
end

function ns.lastComplete(index, e)
    local old = index[slotKey(e)]
    if not (old and old.itemID == e.itemID) then
        return nil
    end
    local kept = {}
    for k, v in pairs(old) do
        kept[k] = v
    end
    kept.count = e.count
    return kept
end

local function recordOutsideSales(old)
    if not old then
        return
    end
    local now = time()
    for _, n in ipairs(Logic.newBuybacks(old, ns.buyback)) do
        if n.itemID then
            local own = Logic.findOwnSale(db(), n.itemID, n.qty, now)
            if own then
                own.claimed = true
            else
                local quality = select(3, C_Item.GetItemInfo(n.link or n.itemID))
                local category = ns.classifyForSold({ link = n.link, itemID = n.itemID })
                Logic.addSold(db(), {
                    t = now,
                    session = ns.session,
                    itemID = n.itemID,
                    link = n.link,
                    name = n.name,
                    quality = quality or 1,
                    icon = n.icon,
                    count = n.qty or 1,
                    total = n.price or 0,
                    how = "Other",
                    claimed = true,
                    category = category,
                })
            end
        end
    end
end

local function hookBuyback()
    if ns.buybackHooked or not _G.BuybackItem then
        return
    end
    ns.buybackHooked = true
    hooksecurefunc("BuybackItem", function(index)
        local rec = ns.buyback and ns.buyback[index]
        if rec and rec.itemID then
            Logic.markBuyback(db(), rec.itemID, rec.qty, time())
        end
    end)
end

function ns.merchantItem(index)
    local read = C_MerchantFrame and C_MerchantFrame.GetItemInfo
    if read then
        local info = read(index)
        return type(info) == "table" and info or nil
    end
    local legacy = _G.GetMerchantItemInfo
    if legacy then
        local name, _, price, stackCount, _, _, _, hasExtendedCost = legacy(index)
        return { name = name, price = price, stackCount = stackCount, hasExtendedCost = hasExtendedCost }
    end
end

local function hookBuy()
    if ns.buyHooked or not _G.BuyMerchantItem then
        return
    end
    ns.buyHooked = true
    hooksecurefunc("BuyMerchantItem", function(index, quantity)
        local info = ns.merchantItem(index)
        local itemID = GetMerchantItemID and GetMerchantItemID(index)
        if not (itemID and info and type(info.price) == "number") then
            return
        end
        local name, price = info.name, info.price
        local stack = math.max(1, tonumber(info.stackCount) or 1)
        local count = quantity or stack
        Logic.addBought(db(), {
            t = time(),
            itemID = itemID,
            link = GetMerchantItemLink and GetMerchantItemLink(index) or nil,
            name = name,
            count = count,
            total = math.floor((price or 0) * count / stack + 0.5),
        })
    end)
end

ns.hookBuyback, ns.hookBuy, ns.recordOutsideSales = hookBuyback, hookBuy, recordOutsideSales
