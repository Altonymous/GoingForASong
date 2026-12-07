local _, ns = ...
local Logic = ns.Logic

ns.entries = {}
ns.merchantOpen = false
ns.mailOpen = false
ns.ahOpen = false
ns.session = tostring(time()) .. "-" .. tostring(math.random(1000, 9999))
ns.stat = { scans = 0, sold = 0 }

-- Settings, the ignore, auto-sell and warning lists belong to the character. History and prices are shared.
local PROFILE_KEYS = { opts = true, auto = true, queue = true, noAsk = true, collapsed = true, lastTab = true, sold = true }
local RULE_KEYS = { mailLog = true, auctionLog = true, auctionSeen = true, known = true, lastScan = true }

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
        for _, k in ipairs({ "opts", "auto", "noAsk", "collapsed", "lastTab", "clickVer" }) do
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

-- Gear is priced per item level and suffix; the item ID lookup returns a different, lower row.
local function ahUnitPrice(link, itemID)
    local price = ahLookup("GetAuctionPriceByItemLink", "GetAuctionPriceByItemID", link, itemID)
    if price and price > 0 then return price end
end

-- Auctionator keeps the age of a price in whole days; the time of its last scan fills in the hours and minutes.
function ns.ahAge(e)
    local days = ahLookup("GetAuctionAgeByItemLink", "GetAuctionAgeByItemID", e.link, e.itemID)
    if days == nil then return nil end
    if days >= 1 then return days * 86400 end
    local scanned = db().lastScan
    return scanned and math.max(0, time() - scanned) or 0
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

function ns.groupModeFor(list)
    if db().opts[list .. "GroupBy"] == "eui" and euiManager() then return "eui" end
    return "day"
end

function ns.soldGroupMode() return ns.groupModeFor("sold") end

function ns.classifyRecord(r)
    local ok, category, order = pcall(ns.classifyForSold, r)
    if ok then return category, order end
end

function ns.classifyForSold(e)
    local mgr = euiManager()
    if not mgr then return nil end
    return classify(mgr, e.link, e.itemID, e.bag, e.slot, e.quality)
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
        local line = data.lines[i]
        for _, c in ipairs({ line.leftColor or false, line.rightColor or false }) do
            if c and c.r > 0.9 and c.g < 0.25 and c.b < 0.25 then return true end
        end
    end
    return false
end

-- A new visit starts a fresh order; until then sold items stay in their place as gone rows.
function ns.resetLayout() ns.layout = nil end

local HEARTHSTONE = 6948
local QUEST_CLASS = Enum and Enum.ItemClass and Enum.ItemClass.Questitem or 12

local function isQuestItem(bag, slot, itemID)
    local q = C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(bag, slot)
    if type(q) == "table" and (q.isQuestItem or q.questID) then return true end
    local instant = C_Item.GetItemInfoInstant or _G.GetItemInfoInstant
    local classID = instant and select(6, instant(itemID))
    return classID == QUEST_CLASS
end

function ns.scan()
    local C = C_Container
    Logic.expireIgnores(db(), time(), UnitLevel and UnitLevel("player") or 1)
    local out, missing = {}, false
    local mgr = ns.groupMode() == "eui" and euiManager() or nil
    local lastBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    for bag = 0, lastBag do
        for slot = 1, C.GetContainerNumSlots(bag) or 0 do
            local info = C.GetContainerItemInfo(bag, slot)
            if info and info.itemID and info.itemID ~= HEARTHSTONE then
                local name, link, quality, _, _, _, _, _, _, icon, sellPrice, _, _, bindType =
                    C_Item.GetItemInfo(info.hyperlink or info.itemID)
                if info.hasNoValue then sellPrice = 0 end
                if sellPrice == nil then
                    missing = true
                elseif sellPrice == 0 and isQuestItem(bag, slot, info.itemID) then
                else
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
    out = Logic.keepLayout(ns.layout, out)
    ns.layout = out
    ns.entries = out
    ns.missingInfo = missing
    ns.stat.scans = ns.stat.scans + 1
    ns.sellStats = nil
    return out
end

-- the window the gamer is working at: "auction", "mail", "vendor" or nil
-- A close event can be missed, so a window counts as open only while its frame is still on screen.
local function onScreen(flag, ...)
    if not flag then return false end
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
    if onScreen(ns.ahOpen, "AuctionHouseFrame", "AuctionFrame") then return "auction" end
    if onScreen(ns.mailOpen, "MailFrame", "ForeverMailMainFrame") then return "mail" end
    if onScreen(ns.merchantOpen, "MerchantFrame") then return "vendor" end
    return nil
end

function ns.recommendation(e)
    return Logic.recommend(e, db(), ns.ahAge(e))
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
                local category, order = ns.classifyForSold({ link = n.link, itemID = n.itemID, quality = quality or 1 })
                Logic.addSold(db(), { t = now, session = ns.session, itemID = n.itemID, link = n.link,
                    name = n.name, quality = quality or 1, icon = n.icon, count = n.qty or 1,
                    total = n.price or 0, how = "Other", claimed = true, category = category, categoryOrder = order })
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
    if e.vendorUnit == 0 then
        print("Going for a Song: " .. (e.name or "this item") .. " has no vendor price, so the vendor will not buy it.")
        return false
    end
    C_Container.UseContainerItem(e.bag, e.slot)
    if db().queue[e.itemID] == "vendor" then db().queue[e.itemID] = nil end
    local category, order = ns.classifyForSold(e)
    Logic.addSold(db(), {
        t = time(), session = ns.session, itemID = e.itemID, link = e.link, name = e.name,
        quality = e.quality, icon = e.icon, count = e.count, total = e.vendorUnit * e.count, how = how or "Click",
        category = category, categoryOrder = order,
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

function ns.autoSell()
    local o = db().opts
    ns.scan()
    local targets = {}
    for _, t in ipairs(Logic.autoTargets(ns.entries, db())) do
        if t.how == "Queue" or (t.how == "Auto" and o.autoOnOpen) or t.how == "Gray" then targets[#targets + 1] = t end
    end
    ns.sellMany(targets, "auto-sell")
end

function ns.addAuto(itemID)
    local name = C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID) or ("Item " .. itemID)
    local sell = select(11, C_Item.GetItemInfo(itemID))
    if sell == 0 then
        print("Going for a Song: " .. name .. " has no vendor price, so it cannot be sold.")
        return false
    end
    for _, e in ipairs(ns.entries) do
        if e.itemID == itemID and e.inSet then
            print("Going for a Song: " .. name .. " is in an equipment set, so it cannot go on the Auto-Sell List.")
            return false
        end
    end
    Logic.setAuto(db(), itemID, true)
    print("Going for a Song: " .. name .. " is on the Auto-Sell List.")
    if ns.updateUI then ns.updateUI() end
    return true
end

function ns.refresh()
    ns.scan()
    if ns.updateUI then ns.updateUI() end
end

function ns.toggleWindow()
    local f = _G.GoingForASongFrame
    if f and f:IsShown() then
        f:Hide()
    elseif ns.showUI then
        ns.scan()
        ns.showUI()
    end
end

BINDING_HEADER_GOINGFORASONG = "Going for a Song"
BINDING_NAME_GOINGFORASONG_TOGGLE = "Show or hide the window"

function GoingForASong_Toggle() ns.toggleWindow() end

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
frame:RegisterEvent("MAIL_SHOW")
frame:RegisterEvent("MAIL_CLOSED")
frame:RegisterEvent("AUCTION_HOUSE_SHOW")
frame:RegisterEvent("AUCTION_HOUSE_CLOSED")
frame:RegisterEvent("BAG_UPDATE_DELAYED")
frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
frame:RegisterEvent("EQUIPMENT_SETS_CHANGED")

local function closeIfIdle()
    if ns.where() then
        if ns.updateUI then ns.updateUI() end
    elseif ns.hideUI then
        ns.hideUI()
    end
end
ns.closeIfIdle = closeIfIdle

-- the panel follows the mailbox and the auction house as it does the vendor; the Auction items are handled once the bags are read
function ns.openedAt(where)
    if ns.resetFilter then ns.resetFilter() end
    if ns.showUI then ns.showUI() end
    C_Timer.After(0.4, function()
        if ns.where() ~= where then return end
        ns.refresh()
        if ns.autoAuction then ns.autoAuction(where) end
    end)
end

local refreshPending = false
local function refreshSoon()
    local open = _G.GoingForASongFrame and _G.GoingForASongFrame:IsShown()
    if refreshPending or not (ns.where() or open) then return end
    refreshPending = true
    C_Timer.After(0.2, function()
        refreshPending = false
        ns.refresh()
    end)
end

frame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= "GoingForASong" then
            if ns.hookCraftFrames then ns.hookCraftFrames() end
            return
        end
        ns.me = UnitName("player") or "Unknown"
        migrate()
    elseif event == "PLAYER_LOGIN" then
        registerScanHook()
        if ns.rememberCharacter then ns.rememberCharacter() end
        if ns.buildMinimap then ns.buildMinimap() end
        ns.releaseOldKey()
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
        ns.closeIfIdle()
    elseif event == "MAIL_SHOW" then
        ns.mailOpen = true
        ns.openedAt("mail")
    elseif event == "MAIL_CLOSED" then
        ns.mailOpen = false
        if ns.mailClosed then ns.mailClosed() end
        ns.closeIfIdle()
    elseif event == "AUCTION_HOUSE_SHOW" then
        ns.ahOpen = true
        if ns.ahShown then ns.ahShown() end
        ns.openedAt("auction")
    elseif event == "AUCTION_HOUSE_CLOSED" then
        ns.ahOpen = false
        ns.closeIfIdle()
    elseif event == "MERCHANT_UPDATE" then
        recordOutsideSales(snapshotBuyback())
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if ns.missingInfo then refreshSoon() end
    else
        refreshSoon()
    end
end)
