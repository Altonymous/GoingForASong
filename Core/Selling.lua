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

local function depositStacks(stacks, done)
    local queue = {}
    for _, st in ipairs(stacks) do
        queue[#queue + 1] = st
    end
    if #queue == 0 then
        return
    end
    local ticker
    ticker = C_Timer.NewTicker(0.12, function()
        local st = table.remove(queue, 1)
        if st and ns.where() == "bank" and ns.stillThere(st) then
            C_Container.UseContainerItem(st.bag, st.slot)
        end
        if #queue == 0 then
            ticker:Cancel()
            if done then
                done()
            end
            ns.refresh()
        end
    end)
end

function ns.bankItem(row)
    depositStacks(row.stacks or { row }, function()
        if row.stacks then
            Logic.doneOnce(db(), row.itemID, "bank")
        else
            Logic.spendAmt(db(), row, "bank")
        end
    end)
end

function ns.bankQueued()
    ns.scan()
    local items = Logic.queuedFor(ns.entries, db(), "bank")
    depositStacks(items, function()
        for _, e in ipairs(items) do
            Logic.doneOnce(db(), e.itemID, "bank")
        end
    end)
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

local function itemName(e)
    return e.name or ("item " .. e.itemID)
end

local function repairNow(list)
    if not ns.merchantOpen or InCombatLockdown() then
        return
    end
    for _, e in ipairs(list) do
        local still = C_Container.GetContainerItemID(e.bag, e.slot) == e.itemID
        if still and GetMoney() >= e.repair then
            ShowRepairCursor()
            C_Container.PickupContainerItem(e.bag, e.slot)
            HideRepairCursor()
        end
    end
    ns.refresh()
end

StaticPopupDialogs.GOINGFORASONG_REPAIR = {
    text = "Repair these items queued for auction? Each still makes a profit at auction after its repair.\n\n%s\n\nTotal: %s",
    button1 = "Repair",
    button2 = CANCEL,
    OnAccept = function(self, data)
        repairNow(data)
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

function ns.offerRepairs()
    if not (CanMerchantRepair and CanMerchantRepair()) or InCombatLockdown() then
        return
    end
    ns.scan()
    local fresh = Logic.toRepair(ns.entries, db(), db().opts, ns.ahAge)
    if #fresh == 0 then
        return
    end
    local lines, total = {}, 0
    for _, e in ipairs(fresh) do
        lines[#lines + 1] = itemName(e)
            .. ": "
            .. Logic.money(e.repair)
            .. ", then "
            .. Logic.money(Logic.profitEa(e, db().opts) * e.count)
            .. " profit"
        total = total + e.repair
    end
    local dialog = StaticPopup_Show("GOINGFORASONG_REPAIR", table.concat(lines, "\n"), Logic.money(total))
    if dialog then
        dialog.data = fresh
    end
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

local lastWhisper

function ns.noteWhisper(who)
    lastWhisper = { name = who, t = time() }
end
local function tradeChannel()
    for i = 1, 20 do
        local id, name = GetChannelName(i)
        if id and id > 0 and type(name) == "string" and name:find("^Trade") then
            return id
        end
    end
end

function ns.sendLink(link)
    if not link then
        return
    end
    local home = LE_PARTY_CATEGORY_HOME and IsInGroup(LE_PARTY_CATEGORY_HOME)
    local instance = LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and not home
    local chatType, target = Logic.linkTarget({
        raid = IsInRaid() and not instance,
        instance = instance,
        party = IsInGroup() and not instance,
        whisper = lastWhisper,
        now = time(),
        trade = tradeChannel(),
    })
    if not db().opts.linkPreview then
        return SendChatMessage(link, chatType, nil, target)
    end
    local box = ChatEdit_ChooseBoxForSend()
    ChatEdit_ActivateChat(box)
    box:SetAttribute("chatType", chatType)
    if chatType == "WHISPER" then
        box:SetAttribute("tellTarget", target)
    end
    if chatType == "CHANNEL" then
        box:SetAttribute("channelTarget", target)
    end
    ChatEdit_UpdateHeader(box)
    box:Insert(link)
end

function ns.stackedRow(e)
    local row = setmetatable({ count = 0, stacks = {} }, { __index = e })
    for _, o in ipairs(ns.entries) do
        if o.itemID == e.itemID then
            row.count = row.count + o.count
            row.stacks[#row.stacks + 1] = o
        end
    end
    return row
end

function ns.refresh()
    ns.lastRescan = time()
    ns.scan()
    Logic.dropLosers(db(), ns.entries or {}, db().opts)
    ns.updateBags()
end
