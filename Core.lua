local _, ns = ...
local Logic = ns.Logic

ns.entries = {}
ns.merchantOpen = false
ns.mailOpen = false
ns.ahOpen = false
ns.session = tostring(time()) .. "-" .. tostring(math.random(1000, 9999))
ns.stat = { scans = 0, sold = 0 }

-- Settings, the ignore, auto-sell and warning lists belong to the character. History and prices are shared.
local PROFILE_KEYS = { opts = true, auto = true, queue = true, queueAmt = true, keep = true, sold = true, bags = true, bank = true, guild = true, noGray = true, override = true }
local RULE_KEYS = { mailLog = true, auctionLog = true, auctionSeen = true, known = true, lastScan = true, priceHist = true }

-- WoW Forever has no realms and GetRealmName is empty there; the game says which ruleset is active.
function ns.rulesetName()
    local rules, enum = _G.C_GameRules, Enum and Enum.GameRule
    if rules and rules.IsGameRuleActive and enum and enum.PvPRuleset then
        local function on(rule) return rule and rules.IsGameRuleActive(rule) end
        if on(enum.HardcoreRuleset) then return "Hardcore" end
        local pvp, rp = on(enum.PvPRuleset), on(enum.RPRuleset)
        if pvp and rp then return "RP PvP" end
        if pvp then return "PvP" end
        if rp then return "RP PvE" end
        return "PvE"
    end
    local realm = GetRealmName and GetRealmName() or ""
    return realm ~= "" and realm or "Unknown"
end

-- Ruleset and faction: the auction house, and so the mail and auction history, is split by both.
function ns.ruleKey()
    return ns.rulesetName() .. " " .. (UnitFactionGroup and UnitFactionGroup("player") or "")
end

-- Data kept before the ruleset could be read sits under "Unknown <faction>"; the first real ruleset takes it over.
local function rules()
    local key = ns.ruleKey()
    local r = SaibaSelloutDB.rulesets[key]
    if not r then
        local legacyKey = "Unknown " .. (UnitFactionGroup and UnitFactionGroup("player") or "")
        if legacyKey ~= key and SaibaSelloutDB.rulesets[legacyKey] then
            r = SaibaSelloutDB.rulesets[legacyKey]
            SaibaSelloutDB.rulesets[legacyKey] = nil
        else
            r = Logic.fillRule({})
        end
        SaibaSelloutDB.rulesets[key] = r
    end
    return r
end

local function profile()
    local name = ns.me or UnitName("player") or "Unknown"
    local p = SaibaSelloutDB.profiles[name]
    if not p then
        p = Logic.fillProfile({})
        SaibaSelloutDB.profiles[name] = p
    end
    return p
end

local ignoreView = setmetatable({}, {
    __index = function(_, id)
        local v = profile().ignore[id]
        if v ~= nil then return v end
        return SaibaSelloutDB.ignoreAll[id]
    end,
    __newindex = function(_, id, v) profile().ignore[id] = v end,
})

local view = setmetatable({}, {
    __index = function(_, k)
        if k == "ignore" then return ignoreView end
        if k == "ignoreOwn" then return profile().ignore end
        if PROFILE_KEYS[k] then return profile()[k] end
        if RULE_KEYS[k] then return rules()[k] end
        return SaibaSelloutDB[k]
    end,
    __newindex = function(_, k, v)
        if k == "ignore" or k == "ignoreOwn" then profile().ignore = v
        elseif PROFILE_KEYS[k] then profile()[k] = v
        elseif RULE_KEYS[k] then rules()[k] = v
        else SaibaSelloutDB[k] = v end
    end,
})

local function db() return view end
ns.db = db

-- Saved data from before settings were per character belongs to the character that first loads it;
-- the old ignore list stays hidden on every character until the gamer narrows it.
local function migrate()
    local old = Logic.fillAccount(SaibaSelloutDB or {})
    SaibaSelloutDB = old
    if old.opts then
        local p = {}
        for _, k in ipairs({ "opts", "auto", "collapsed", "lastTab", "clickVer" }) do
            p[k] = old[k]
            old[k] = nil
        end
        p.ignore = {}
        for id, v in pairs(old.ignore or {}) do old.ignoreAll[id] = v end
        old.ignore = nil
        old.profiles[ns.me] = Logic.fillProfile(p)
    end
    Logic.fillProfile(profile())
    Logic.fillRule(rules())
    for _, r in pairs(SaibaSelloutDB.rulesets or {}) do Logic.ownLogs(r) end
    -- history was shared by everyone before: sales go to this character, mail and auctions to this ruleset
    local mine, shared = profile(), rules()
    if old.sold then
        if #mine.sold == 0 then mine.sold = old.sold end
        old.sold = nil
    end
    for k in pairs(RULE_KEYS) do
        if old[k] then
            -- a scan time from before there were rulesets cannot be placed on one
            if k ~= "lastScan" and next(shared[k]) == nil then shared[k] = old[k] end
            old[k] = nil
        end
    end
    -- item listings were once divided by their stack size, so the prices recorded for them are far too low
    for _, r in pairs(SaibaSelloutDB.rulesets or {}) do
        if r.priceHist and not r.priceEach then
            for k in pairs(r.priceHist) do if type(k) == "string" then r.priceHist[k] = nil end end
            r.priceEach = true
        end
    end
end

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

-- Auctionator keeps the age of a price in whole days; the time of its last scan fills in the hours and minutes.
local function scanAge(link, itemID)
    local days = ahLookup("GetAuctionAgeByItemLink", "GetAuctionAgeByItemID", link, itemID)
    if days == nil then return nil end
    if days >= 1 then return days * 86400 end
    local scanned = db().lastScan
    return scanned and math.max(0, time() - scanned) or 0
end

-- The one auction price of an item away from a live check: Auctionator's scan or this addon's own last check,
-- whichever is newer. Returns price, "scan" or "own", and when it was seen.
-- Gear is priced per item level and suffix; the item ID lookup returns a different, lower row.
function ns.marketPrice(link, itemID)
    local scan = ahLookup("GetAuctionPriceByItemLink", "GetAuctionPriceByItemID", link, itemID)
    if not (scan and scan > 0) then scan = nil end
    local age = scan and scanAge(link, itemID)
    local hist = db().priceHist or {}
    local own = (link and hist[link]) or hist[itemID]
    return Logic.newerPrice(scan, age and (time() - age), own and own[#own])
end

local function ahUnitPrice(link, itemID) return (ns.marketPrice(link, itemID)) end
ns.ahUnitPrice = ahUnitPrice

function ns.ahAge(e)
    local _, _, t = ns.marketPrice(e.link, e.itemID)
    return t and math.max(0, time() - t) or nil
end

local function songbook() return _G.Songbook and _G.Songbook.API end
ns.hasCategories = function() return songbook() ~= nil end

function ns.categoryList()
    local out = {}
    local api = songbook()
    local ok, cats = false, nil
    if api then ok, cats = pcall(api.GetCategories) end
    for _, c in ipairs(Logic.leafCategories(ok and cats or {})) do out[#out + 1] = c end
    return out
end

-- The character's equipment sets, each with the item ids in it. Matched by item id, since
-- C_EquipmentSet.GetItemLocations crashes the WoW Forever client for some sets: every copy of an item counts.
function ns.gearSets()
    local E = _G.C_EquipmentSet
    if not (E and E.GetEquipmentSetIDs and E.GetEquipmentSetInfo and E.GetItemIDs) then return {} end
    local out = {}
    for _, id in ipairs(E.GetEquipmentSetIDs() or {}) do
        local name, icon = E.GetEquipmentSetInfo(id)
        local items = {}
        for _, itemID in pairs(E.GetItemIDs(id) or {}) do
            if type(itemID) == "number" and itemID > 0 then items[itemID] = true end
        end
        if name then out[#out + 1] = { id = id, name = name, icon = icon, items = items } end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Songbook's whole list, parents included
function ns.allCategories()
    local api = songbook()
    if not api then return {} end
    local ok, cats = pcall(api.GetCategories)
    return ok and cats or {}
end

-- key, name; nil while the item's data loads (Songbook then calls the listener)
function ns.categoryOf(item, bag, slot)
    local api = songbook()
    if not (api and item) then return nil end
    local ok, key, name = pcall(api.GetItemCategory, item, bag, slot)
    if ok then return key, name end
end


function ns.classifyRecord(r)
    return (ns.categoryOf(r.link or r.itemID))
end

ns.classifyForSold = ns.classifyRecord

-- Enum.ItemBind: 1 bind on pickup, 4 quest, 7 and 8 account or Battle.net bound. None of these can go on the auction house.
local NEVER_AUCTIONED = { [1] = true, [4] = true, [7] = true, [8] = true }
local BOUND_LINES = { "ITEM_SOULBOUND", "ITEM_ACCOUNTBOUND", "ITEM_BNETACCOUNTBOUND", "ITEM_BIND_TO_ACCOUNT", "ITEM_BIND_TO_BNETACCOUNT" }

-- A slot's tooltip, read at most once however many questions are asked of it.
local function slotTip(bag, slot)
    local data
    return function()
        if data == nil then
            data = false
            if C_TooltipInfo and C_TooltipInfo.GetBagItem then
                local ok, d = pcall(C_TooltipInfo.GetBagItem, bag, slot)
                if ok and type(d) == "table" then data = d end
            end
        end
        return data or nil
    end
end

-- The container info can say not bound for an item whose tooltip says Soulbound or Warbound.
-- the tooltip's binding line ("Soulbound", "Account Bound"...), or nil
local function boundLine(tip)
    local data = tip()
    if not data or not data.lines then return nil end
    for i = 2, math.min(#data.lines, 8) do
        local text = data.lines[i].leftText
        if type(text) == "string" and not (issecretvalue and issecretvalue(text)) then
            for _, name in ipairs(BOUND_LINES) do
                local line = _G[name]
                if line and text == line then return text end
            end
        end
    end
    return nil
end

local function isBound(info, bindType, tip)
    if info.isBound or NEVER_AUCTIONED[bindType] then return true end
    return bindType ~= nil and bindType ~= 0 and boundLine(tip) ~= nil
end

-- the game paints requirements the character fails (class, armor type, level) in red
local function hasRedLine(data)
    if not data or not data.lines then return false end
    for i = 2, #data.lines do
        local line = data.lines[i]
        for _, c in ipairs({ line.leftColor or false, line.rightColor or false }) do
            if c and c.r > 0.9 and c.g < 0.25 and c.b < 0.25 then return true end
        end
    end
    return false
end


-- saved copies have no live slot, so their tooltip comes from the link
function ns.cannotUseLink(link)
    if not (link and C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return false end
    local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
    return ok and hasRedLine(data) or false
end

local HEARTHSTONE = 6948
local QUEST_CLASS = Enum and Enum.ItemClass and Enum.ItemClass.Questitem or 12

local function isQuestItem(bag, slot, itemID)
    local q = C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(bag, slot)
    if type(q) == "table" and (q.isQuestItem or q.questID) then return true end
    local instant = C_Item.GetItemInfoInstant or _G.GetItemInfoInstant
    local classID = instant and select(6, instant(itemID))
    return classID == QUEST_CLASS
end

-- Damaged gear cannot be posted until repaired. The cost comes from the tooltip's data where the client puts it
-- there, else from the old SetBagItem return; nil when neither gives it (the item still counts as damaged).
local repairTip
local function repairOf(bag, slot, tip)
    local get = C_Container.GetContainerItemDurability
    if not get then return false end
    local cur, max = get(bag, slot)
    if not (cur and max and max > 0 and cur < max) then return false end
    local cost
    local data = (tip or slotTip(bag, slot))()
    if data and type(data.repairCost) == "number" and data.repairCost > 0 then cost = data.repairCost end
    if not cost then
        repairTip = repairTip or CreateFrame("GameTooltip", "GoingForASongRepairTip", nil, "GameTooltipTemplate")
        repairTip:SetOwner(UIParent, "ANCHOR_NONE")
        local ok, _, c = pcall(repairTip.SetBagItem, repairTip, bag, slot)
        repairTip:Hide()
        if ok and type(c) == "number" and c > 0 then cost = c end
    end
    return true, cost, cur, max
end
ns.repairOf = repairOf

-- One bag slot as an entry, for any item: vendorUnit is nil while the item's data has not arrived.
function ns.readSlot(bag, slot)
    local C = C_Container
    local info = C.GetContainerItemInfo(bag, slot)
    if not (info and info.itemID) then return nil end
    local name, link, quality, ilvl, _, _, _, _, _, icon, sellPrice, classID, _, bindType =
        C_Item.GetItemInfo(info.hyperlink or info.itemID)
    if info.hasNoValue and sellPrice ~= nil then sellPrice = 0 end
    local inSet, setList
    if C.GetContainerItemEquipmentSetInfo then inSet, setList = C.GetContainerItemEquipmentSetInfo(bag, slot) end
    local tip = slotTip(bag, slot)
    local bound = isBound(info, bindType, tip)
    local e = {
        bag = bag, slot = slot, itemID = info.itemID,
        link = link or info.hyperlink, name = name, quality = quality or info.quality or 1,
        icon = info.iconFileID or icon, count = info.stackCount or 1, ilvl = ilvl, classID = classID,
        vendorUnit = sellPrice, ahUnit = ahUnitPrice(info.hyperlink or link, info.itemID),
        bound = bound,
        boe = (bindType == 2 and not bound) and true or false,
        bindText = bound and boundLine(tip) or nil,
        inSet = inSet and true or false,
        setNames = type(setList) == "string" and setList or nil,
    }
    e.unusable = hasRedLine(tip())
    if (classID == 2 or classID == 4) and not e.bound then e.damaged, e.repair = repairOf(bag, slot, tip) end
    e.category, e.categoryName = ns.categoryOf(e.link or e.itemID, bag, slot)
    if ns.where() == "auction" and ns.listingFor and not e.bound then
        e.liveUnit = ns.listingFor(e)
        e.handPriced = ns.handPriced(e) or nil
    end
    return e
end

function ns.bagRange()
    return 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
end

function ns.scan()
    local C = C_Container
    Logic.expireIgnores(db(), time(), UnitLevel and UnitLevel("player") or 1)
    local out, missing = {}, false
    local first, last = ns.bagRange()
    for bag = first, last do
        for slot = 1, C.GetContainerNumSlots(bag) or 0 do
            local e = ns.readSlot(bag, slot)
            if not e or e.itemID == HEARTHSTONE then
            elseif e.vendorUnit == nil then
                missing = true
            elseif e.vendorUnit == 0 and isQuestItem(bag, slot, e.itemID) then
            else
                out[#out + 1] = e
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

-- the window the gamer is working at: "auction", "mail", "vendor" or nil
-- A close event can be missed, so a window counts as open only while its frame is still on screen. The frame
-- can show a moment after its open event, so it counts as open just after that event either way.
local OPEN_GRACE = 1
ns.openedAt = {}
local function onScreen(place, flag, ...)
    if not flag then return false end
    if GetTime() - (ns.openedAt[place] or -OPEN_GRACE) < OPEN_GRACE then return true end
    local seen = false
    for _, name in ipairs({ ... }) do
        local fr = _G[name]
        if fr and fr.IsShown then
            seen = true
            if fr:IsShown() then return true end
        end
    end
    return not seen
end

function ns.where()
    if onScreen("auction", ns.ahOpen, "AuctionHouseFrame", "AuctionFrame") then return "auction" end
    if onScreen("mail", ns.mailOpen, "MailFrame", "ForeverMailMainFrame") then return "mail" end
    if onScreen("vendor", ns.merchantOpen, "MerchantFrame") then return "vendor" end
    if onScreen("bank", ns.bankOpen, "BankFrame") then return "bank" end
    return nil
end

function ns.recommendation(e)
    return Logic.recommend(e, db(), ns.ahAge(e))
end

-- the vendor's buyback list as it stood before a click, since the game removes the entry on purchase
function ns.readBuyback()
    local list = {}
    local n = GetNumBuybackItems and GetNumBuybackItems() or 0
    for i = 1, n do
        local link = GetBuybackItemLink and GetBuybackItemLink(i)
        local name, icon, price, qty = GetBuybackItemInfo(i)
        list[i] = { index = i, itemID = link and tonumber(link:match("item:(%d+)")), qty = qty,
            link = link, name = name, icon = icon, price = price }
    end
    return list
end

local function snapshotBuyback()
    local list = ns.readBuyback()
    local old = ns.buyback
    ns.buyback = list
    return old
end

-- Sales made some other way (the game's junk button, Fojji, a bag right-click) still show in the vendor
-- buyback list, so any new entry that this addon did not sell itself is recorded as "Other".
local function recordOutsideSales(old)
    if not old then return end
    local now = time()
    for _, n in ipairs(Logic.newBuybacks(old, ns.buyback)) do
        if n.itemID then
            local own = Logic.findOwnSale(db(), n.itemID, n.qty, now)
            if own then
                own.claimed = true
            else
                local quality = select(3, C_Item.GetItemInfo(n.link or n.itemID))
                local category = ns.classifyForSold({ link = n.link, itemID = n.itemID })
                Logic.addSold(db(), { t = now, session = ns.session, itemID = n.itemID, link = n.link,
                    name = n.name, quality = quality or 1, icon = n.icon, count = n.qty or 1,
                    total = n.price or 0, how = "Other", claimed = true, category = category })
            end
        end
    end
end

local function hookBuyback()
    if ns.buybackHooked or not _G.BuybackItem then return end
    ns.buybackHooked = true
    hooksecurefunc("BuybackItem", function(index)
        local rec = ns.buyback and ns.buyback[index]
        if rec and rec.itemID then Logic.markBuyback(db(), rec.itemID, rec.qty, time()) end
    end)
end

function ns.stillThere(e)
    local info = C_Container.GetContainerItemInfo(e.bag, e.slot)
    return info and info.itemID == e.itemID and not info.isLocked
end

local function recordSale(e, how, count)
    local category = ns.classifyForSold(e)
    Logic.addSold(db(), {
        t = time(), session = ns.session, itemID = e.itemID, link = e.link, name = e.name,
        quality = e.quality, icon = e.icon, count = count, total = e.vendorUnit * count, how = how or "Click",
        category = category,
    })
    ns.stat.sold = ns.stat.sold + 1
end

-- Slots claimed by a split that has not landed yet, so two splits at once never pick the same empty slot.
local reserved = {}

local function emptySlot()
    local C = C_Container
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
        for slot = 1, C.GetContainerNumSlots(bag) or 0 do
            if not reserved[bag .. ":" .. slot] and not C.GetContainerItemInfo(bag, slot) then return bag, slot end
        end
    end
end

-- The vendor sells a whole stack per click, so part of a stack is first split into an empty slot.
local function sellPart(e, take, how)
    local bag, slot = emptySlot()
    if not bag then return false end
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
            if not ns.merchantOpen then return end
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

-- take sells only that many of the stack
function ns.sellOne(e, how, take)
    if not ns.merchantOpen then return false end
    if not ns.stillThere(e) then return false end
    if e.vendorUnit == 0 then return false end
    if take and take < e.count then return sellPart(e, take, how) end
    C_Container.UseContainerItem(e.bag, e.slot)
    if how == "Queue" then Logic.spendAmt(db(), e, "vendor") end
    Logic.clearOnce(db(), e.itemID, "vendor")
    recordSale(e, how, e.count)
    return true
end

-- A bag-window row: every stack of the item, less what Keep an amount holds back.
function ns.sellItem(row)
    local stacks = row.stacks or { row }
    local keep = Logic.partProtect(db(), row.itemID, "vendor")
    local list = {}
    if keep then
        for _, t in ipairs(Logic.sellPlan(stacks, keep)) do
            list[#list + 1] = { e = t.e, how = "Click", take = t.take < t.e.count and t.take or nil }
        end
    else
        for _, st in ipairs(stacks) do list[#list + 1] = { e = st, how = "Click" } end
    end
    ns.sellMany(list)
end

-- With the bank open, using a bag item moves it into the bank, as a right-click does.
local function depositStacks(stacks, done)
    local queue = {}
    for _, st in ipairs(stacks) do queue[#queue + 1] = st end
    if #queue == 0 then return end
    local ticker
    ticker = C_Timer.NewTicker(0.12, function()
        local st = table.remove(queue, 1)
        if st and ns.where() == "bank" and ns.stillThere(st) then C_Container.UseContainerItem(st.bag, st.slot) end
        if #queue == 0 then
            ticker:Cancel()
            if done then done() end
            ns.refresh()
        end
    end)
end

-- A stack row deposits only its stack, so only what that stack had queued for the bank is done.
function ns.bankItem(row)
    depositStacks(row.stacks or { row }, function()
        if row.stacks then Logic.doneOnce(db(), row.itemID, "bank") else Logic.spendAmt(db(), row, "bank") end
    end)
end

function ns.bankQueued()
    ns.scan()
    local items = Logic.queuedFor(ns.entries, db(), "bank")
    depositStacks(items, function()
        for _, e in ipairs(items) do Logic.doneOnce(db(), e.itemID, "bank") end
    end)
end

-- list of { e = entry, how = "Queue" }
function ns.sellMany(list)
    if #list == 0 then return end
    local queue = {}
    for _, t in ipairs(list) do queue[#queue + 1] = t end
    local ticker
    ticker = C_Timer.NewTicker(0.12, function()
        local t = table.remove(queue, 1)
        if t then ns.sellOne(t.e, t.how, t.take) end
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
        if t.how == "Queue" or (t.how == "Auto" and o.autoOnOpen) or t.how == "Gray" then targets[#targets + 1] = t end
    end
    ns.sellMany(targets)
end

local function itemName(e) return e.name or ("item " .. e.itemID) end

-- Repair All would also pay for gear that is going to a vendor, so only what still profits at auction is offered.
local function repairNow(list)
    if not ns.merchantOpen or InCombatLockdown() then return end
    local done, spent = {}, 0
    for _, e in ipairs(list) do
        local still = C_Container.GetContainerItemID(e.bag, e.slot) == e.itemID
        if still and GetMoney() >= e.repair then
            ShowRepairCursor()
            C_Container.PickupContainerItem(e.bag, e.slot)
            HideRepairCursor()
            spent = spent + e.repair
            done[#done + 1] = itemName(e)
        end
    end
    if #done > 0 then
        print("|cff66ccffGoing for a Song:|r repaired for auction (" .. Logic.money(spent) .. "): " .. table.concat(done, ", "))
    end
    ns.refresh()
end

StaticPopupDialogs.GOINGFORASONG_REPAIR = {
    text = "Repair these items queued for auction? Each still makes a profit at auction after its repair.\n\n%s\n\nTotal: %s",
    button1 = "Repair",
    button2 = CANCEL,
    OnAccept = function(self, data) repairNow(data) end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

function ns.offerRepairs()
    if not (CanMerchantRepair and CanMerchantRepair()) or InCombatLockdown() then return end
    ns.scan()
    local fresh = Logic.toRepair(ns.entries, db(), db().opts, ns.ahAge)
    if #fresh == 0 then return end
    local lines, total = {}, 0
    for _, e in ipairs(fresh) do
        lines[#lines + 1] = itemName(e) .. ": " .. Logic.money(e.repair) .. ", then " .. Logic.money(Logic.profitEa(e, db().opts) * e.count) .. " profit"
        total = total + e.repair
    end
    local dialog = StaticPopup_Show("GOINGFORASONG_REPAIR", table.concat(lines, "\n"), Logic.money(total))
    if dialog then dialog.data = fresh end
end

-- The list can shift between drawing the row and the click (another sale), so the entry is found again by link.
function ns.buyBack(rec)
    if not ns.merchantOpen then return end
    local sale = rec.buyback
    for i = GetNumBuybackItems() or 0, 1, -1 do
        local link = GetBuybackItemLink(i)
        local qty = select(4, GetBuybackItemInfo(i))
        local id = link and tonumber(link:match("item:(%d+)"))
        if (sale.link and link == sale.link) or (not sale.link and id == sale.itemID and qty == sale.qty) then
            snapshotBuyback()
            BuybackItem(i)
            C_Timer.After(0.3, function() snapshotBuyback(); ns.refresh() end)
            return
        end
    end
    print("|cff66ccffGoing for a Song:|r " .. (sale.name or "that item") .. " is no longer in the merchant's buyback list.")
end

local lastWhisper
local function tradeChannel()
    for i = 1, 20 do
        local id, name = GetChannelName(i)
        if id and id > 0 and type(name) == "string" and name:find("^Trade") then return id end
    end
end

-- Sent from the click itself: Say and channel messages need the key or mouse press to still be happening.
function ns.sendLink(link)
    if not link then return end
    local home = LE_PARTY_CATEGORY_HOME and IsInGroup(LE_PARTY_CATEGORY_HOME)
    local instance = LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and not home
    local chatType, target = Logic.linkTarget({ raid = IsInRaid() and not instance, instance = instance,
        party = IsInGroup() and not instance, whisper = lastWhisper, now = time(), trade = tradeChannel() })
    if not db().opts.linkPreview then return SendChatMessage(link, chatType, nil, target) end
    -- Preview: the chat box opens already pointed at where the link would go, to read or edit before Enter.
    local box = ChatEdit_ChooseBoxForSend()
    ChatEdit_ActivateChat(box)
    box:SetAttribute("chatType", chatType)
    if chatType == "WHISPER" then box:SetAttribute("tellTarget", target) end
    if chatType == "CHANNEL" then box:SetAttribute("channelTarget", target) end
    ChatEdit_UpdateHeader(box)
    box:Insert(link)
end

function ns.addAuto(itemID)
    local name = C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID) or ("Item " .. itemID)
    local sell = select(11, C_Item.GetItemInfo(itemID))
    if sell == 0 then return false end
    for _, e in ipairs(ns.entries) do
        if e.itemID == itemID and e.inSet then return false end
    end
    Logic.setAuto(db(), itemID, true)
    return true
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
    local dropped = Logic.dropLosers(db(), ns.entries or {}, db().opts)
    if #dropped > 0 then
        print("|cff66ccffGoing for a Song:|r off the auction queue, a vendor pays more now: " .. table.concat(dropped, ", "))
    end
    ns.updateBags()
end

BINDING_HEADER_GOINGFORASONG = "Going for a Song"
BINDING_NAME_GOINGFORASONG_BAGS = "Show or hide the bag window"
BINDING_NAME_GOINGFORASONG_POST = "Post the item posting next"
BINDING_NAME_GOINGFORASONG_SKIP = "Skip the item posting next"
function GoingForASong_ToggleBags() ns.toggleBags() end

-- An earlier version bound Shift-A to a game key binding; this addon no longer takes any game keys.
function ns.releaseOldKey()
    if GetBindingAction and SetBinding and SaveBindings and GetBindingAction("SHIFT-A", true) == "GOINGFORASONG_AUTO" then
        SetBinding("SHIFT-A")
        SaveBindings(GetCurrentBindingSet())
    end
end

-- Auctionator fires its price update many times during a scan, so the list is read again once the scan reports
-- it has finished, or once the updates have been quiet for a few seconds.
local function registerScanHook()
    local api = auctionator()
    if not (api and api.RegisterForDBUpdate) then return end
    local generation = 0
    local function refreshAfter(seconds)
        generation = generation + 1
        local mine = generation
        C_Timer.After(seconds, function()
            if mine ~= generation then return end
            db().lastScan = time()
            ns.refresh()
        end)
    end
    pcall(api.RegisterForDBUpdate, CALLER, function() refreshAfter(4) end)
    local bus, A = _G.Auctionator and _G.Auctionator.EventBus, _G.Auctionator
    local done = {}
    for _, group in ipairs({ A and A.IncrementalScan, A and A.FullScan }) do
        if group and group.Events and group.Events.ScanComplete then done[#done + 1] = group.Events.ScanComplete end
    end
    if bus and bus.Register and #done > 0 then
        pcall(bus.Register, bus, { ReceiveEvent = function() refreshAfter(1) end }, done)
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("MERCHANT_SHOW")
frame:RegisterEvent("MERCHANT_CLOSED")
frame:RegisterEvent("MERCHANT_UPDATE")
frame:RegisterEvent("CHAT_MSG_WHISPER")
frame:RegisterEvent("CHAT_MSG_WHISPER_INFORM")
frame:RegisterEvent("MAIL_SHOW")
frame:RegisterEvent("MAIL_CLOSED")
frame:RegisterEvent("AUCTION_HOUSE_SHOW")
frame:RegisterEvent("AUCTION_HOUSE_CLOSED")
frame:RegisterEvent("BANKFRAME_OPENED")
frame:RegisterEvent("BANKFRAME_CLOSED")
frame:RegisterEvent("BAG_UPDATE_DELAYED")
frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
frame:RegisterEvent("EQUIPMENT_SETS_CHANGED")

-- The game may close the mailbox without MAIL_CLOSED reaching this addon, so the mail window hiding also counts.
local MAIL_FRAMES = { "MailFrame", "ForeverMailMainFrame" }
local mailHooked = {}
local mailTicker

local function mailShowing()
    for _, name in ipairs(MAIL_FRAMES) do
        local fr = _G[name]
        if fr and fr.IsShown and fr:IsShown() then return true end
    end
    return false
end

local function mailGone()
    ns.mailOpen = false
    if ns.mailClosed then ns.mailClosed() end
end

local function watchMail()
    for _, name in ipairs(MAIL_FRAMES) do
        local fr = _G[name]
        if fr and fr.HookScript and not mailHooked[name] then
            mailHooked[name] = true
            fr:HookScript("OnHide", function()
                C_Timer.After(0.2, function() if ns.mailOpen and not mailShowing() then mailGone() end end)
            end)
        end
    end
    if mailTicker then mailTicker:Cancel() end
    local ticks, hidden, seen = 0, 0, false
    local ticker
    ticker = C_Timer.NewTicker(1, function()
        ticks = ticks + 1
        if not ns.mailOpen then return ticker:Cancel() end
        if mailShowing() then
            seen, hidden = true, 0
        else
            hidden = hidden + 1
            if hidden >= 3 and (seen or ticks >= 5) then
                ticker:Cancel()
                mailGone()
            end
        end
    end)
    mailTicker = ticker
end

local refreshPending = false
local function refreshSoon()
    local open = _G.GoingForASongBags and _G.GoingForASongBags:IsShown()
    if refreshPending or not (ns.where() or open) then return end
    refreshPending = true
    C_Timer.After(0.2, function()
        refreshPending = false
        ns.refresh()
    end)
end

local function categoriesChanged()
    refreshSoon()
end

local function startCategories()
    local api = songbook()
    if not api then return end
    ns.BagLogic.setInside(api.IsInside)
    api.AddListener(categoriesChanged)
end

frame:SetScript("OnEvent", function(_, event, arg1, ...)
    if event == "ADDON_LOADED" then
        if arg1 ~= "GoingForASong" then return end
        ns.me = UnitName("player") or "Unknown"
        migrate()
    elseif event == "PLAYER_LOGIN" then
        registerScanHook()
        if ns.rememberCharacter then ns.rememberCharacter() end
        if ns.buildMinimap then ns.buildMinimap() end
        ns.releaseOldKey()
        hookBuyback()
        Logic.pruneSold(db(), time())
        startCategories()
        if ns.followBags then ns.followBags() end
    elseif event == "MERCHANT_SHOW" then
        ns.merchantOpen, ns.openedAt.vendor = true, GetTime()
        snapshotBuyback()
        ns.bags.vendorArea(true)
        C_Timer.After(0.3, function()
            if not ns.merchantOpen then return end
            ns.autoSell()
            ns.refresh()
        end)
    elseif event == "MERCHANT_CLOSED" then
        ns.merchantOpen = false
        if StaticPopup_Hide then StaticPopup_Hide("GOINGFORASONG_REPAIR") end
        ns.bags.vendorArea(false)
        refreshSoon()
    elseif event == "MAIL_SHOW" then
        ns.mailOpen, ns.openedAt.mail = true, GetTime()
        watchMail()
    elseif event == "MAIL_CLOSED" then
        mailGone()
    elseif event == "AUCTION_HOUSE_SHOW" then
        ns.ahOpen, ns.openedAt.auction = true, GetTime()
        ns.ahShown()
        ns.bags.auctionArea(true)
        refreshSoon()
    elseif event == "AUCTION_HOUSE_CLOSED" then
        ns.ahOpen = false
        ns.bags.auctionArea(false)
        refreshSoon()
    elseif event == "BANKFRAME_OPENED" then
        ns.bankOpen, ns.openedAt.bank = true, GetTime()
        C_Timer.After(0.3, function() if ns.bankOpen then ns.bankQueued() end end)
    elseif event == "BANKFRAME_CLOSED" then
        ns.bankOpen = false
    elseif event == "CHAT_MSG_WHISPER" or event == "CHAT_MSG_WHISPER_INFORM" then
        local who = ...
        -- a name can be a secret value in combat; those are left out rather than compared
        if type(who) == "string" and not (issecretvalue and issecretvalue(who)) then lastWhisper = { name = who, t = time() } end
    elseif event == "MERCHANT_UPDATE" then
        recordOutsideSales(snapshotBuyback())
        refreshSoon()
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if ns.missingInfo then refreshSoon() end
    else
        refreshSoon()
    end
end)

-- what the client gives for each damaged item, to check where it keeps the repair cost
function ns.debugRepair()
    local first, last = ns.bagRange()
    local found = 0
    for bag = first, last do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local damaged, cost, cur, max = repairOf(bag, slot)
            if damaged then
                found = found + 1
                local info = C_Container.GetContainerItemInfo(bag, slot)
                local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
                print(("|cff66ccffGoing for a Song:|r %s durability %d/%d, repair %s (tooltip data repairCost: %s)"):format(
                    info and info.hyperlink or "?", cur, max, cost and Logic.plainMoney(cost) or "unknown",
                    tostring(ok and type(data) == "table" and data.repairCost)))
            end
        end
    end
    if found == 0 then print("|cff66ccffGoing for a Song:|r no damaged gear in your bags.") end
end

SLASH_GOINGFORASONG1 = "/gfas"
SlashCmdList.GOINGFORASONG = function(input)
    if (input or ""):match("^%s*bags") then ns.toggleBags()
    elseif (input or ""):match("^%s*takeover") then ns.offerTakeover()
    elseif (input or ""):match("^%s*preview") then
        local o = db().opts
        o.linkPreview = not o.linkPreview
        print("|cff66ccffGoing for a Song:|r Ctrl+Shift+click " .. (o.linkPreview
            and "opens the chat box with the link, to check before sending." or "sends the link at once."))
    elseif (input or ""):match("^%s*debug%s+gameguild") then ns.guildGameOnly()
    elseif (input or ""):match("^%s*debug%s+guild") then ns.debugGuild()
    elseif (input or ""):match("^%s*debug%s+repair") then ns.debugRepair()
    elseif (input or ""):match("^%s*debug%s+click") then ns.bags.debugClicks()
    elseif (input or ""):match("^%s*debug%s+combat") then ns.debugCombat()
    elseif (input or ""):match("^%s*debug%s+view") then ns.debugView((input or ""):match("^%s*debug%s+view%s*(.-)%s*$")) end
end

-- why the bag window will not open in combat: any secure frame inside it, or pinned to it, locks it
function ns.debugCombat()
    local say = function(s) print("|cff66ccffGoing for a Song:|r " .. s) end
    local f = _G.GoingForASongBags
    if not f then return say("bag window not built yet; open it once first.") end
    local locked = f:IsProtected()
    say("in combat: " .. tostring(InCombatLockdown() and true or false) .. ", bag window locked: " .. tostring(locked and true or false))
    local found = 0
    local function scan(frame)
        for _, c in ipairs({ frame:GetChildren() }) do
            local _, explicit = c:IsProtected()
            if explicit then
                found = found + 1
                say("secure inside: " .. (c:GetDebugName() or "?"))
            end
            scan(c)
        end
    end
    scan(f)
    local function inWindow(r)
        while r do
            if r == f then return true end
            r = r.GetParent and r:GetParent()
        end
    end
    for _, name in ipairs({ "GoingForASongHearth", "FojjiCoreQuickDisenchant" }) do
        local b = _G[name]
        if b and b.GetNumPoints then
            for i = 1, b:GetNumPoints() do
                local _, to = b:GetPoint(i)
                if inWindow(to) then
                    found = found + 1
                    say(name .. " is pinned to " .. (to.GetDebugName and to:GetDebugName() or "?"))
                end
            end
        end
    end
    if found == 0 then say(locked and "locked, but no cause found." or "nothing locking it.") end
end

