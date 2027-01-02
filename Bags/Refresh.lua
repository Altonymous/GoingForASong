local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local Logic, BagLogic, Skin = ns.Logic, ns.BagLogic, ns.Skin
local S = ns.BagShared
local LOG_VIEWS = S.LOG_VIEWS

local function readTree(bags)
    local entries = bags.read()
    local cats = ns.allCategories and ns.allCategories() or {}
    bags.tree = BagLogic.tree(cats, ns.gearSets(), Win.pinnedViews(bags, entries))
    bags.counts = BagLogic.counts(entries, bags.tree)
    local s = Win.state(bags)
    if s.selected and not BagLogic.find(bags.tree, s.selected) then
        s.selected = nil
    end
    if s.area and not BagLogic.find(bags.tree, s.area) then
        s.area = nil
    end
    return entries, s
end

local function searchFor(query)
    if query == "" then
        return nil
    end
    return function(e)
        return Logic.matches(query, e.name, e.categoryName)
    end
end

local function footMatches(bags, entries, search)
    local act = bags.footFilter
    if not act then
        return search
    end
    if not bags.footSet then
        bags.footSet = {}
        for _, e in ipairs(entries) do
            if BagLogic.footMatch(act, e, Win.actionContext(e)) then
                bags.footSet[e.link or e.itemID] = true
            end
        end
    end
    return function(e)
        return (not search or search(e)) and bags.footSet[e.link or e.itemID]
    end
end

local function auctionQueue(bags, allEntries)
    if bags.hasActs and BagLogic.find(bags.tree, "gfas:auction") then
        local auctionPool = BagLogic.inArea(allEntries, bags.tree, "gfas:auction")
        local _, order = BagLogic.sections(auctionPool, bags.tree, nil, nil, Win.sectionOpts(bags), Win.auctionDefs())
        bags.skipped = bags.skipped or {}
        bags.postQueue = order["gfas:sec:queued"]
        bags.done = bags.done or {}
        bags.postNextE = BagLogic.postNext(bags.postQueue, bags.skipped, bags.chosenNext, auctionPool, bags.done)
    else
        bags.postQueue, bags.postNextE = {}, nil
    end
    if bags.hasActs and ns.watchNext then
        ns.watchNext(ns.where() == "auction" and bags.postNextE or nil)
    end
end

local function logData(area, query, s)
    local data = {}
    for _, rec in ipairs(ns.guildLog(area)) do
        if query == "" or Logic.matches(query, rec.name or "", rec.how or "") then
            data[#data + 1] = rec
        end
    end
    BagLogic.sortHistory(data, s.histSort, s.histDesc)
    return data
end

local function addRuleRows(bags, s, allEntries, query)
    if not ((s.area == "gfas:protected" or s.area == "gfas:autosell") and bags.hasActs and not bags.offline) then
        return
    end
    local carried = {}
    for _, e in ipairs(allEntries) do
        carried[e.itemID] = true
    end
    local kind = s.area == "gfas:protected" and "protect" or "auto"
    for _, rec in ipairs(BagLogic.ruleRows(kind, Win.db(), carried, query, s.collapsed)) do
        bags.data[#bags.data + 1] = rec
    end
end

local function listData(bags, s, view)
    if s.area == "gfas:history" then
        return bags.eventHistory(nil, view.query)
    end
    if LOG_VIEWS[s.area] then
        return logData(s.area, view.query, s)
    end
    if s.area == "gfas:auction" and bags.hasActs then
        return BagLogic.sections(
            view.entries,
            bags.tree,
            s.selected,
            view.matches,
            Win.sectionOpts(bags),
            Win.auctionDefs()
        )
    end
    return BagLogic.rows(view.entries, bags.tree, s.selected, view.matches, {
        hideEmpty = (bags.footFilter or s.area) and true or Win.db().opts.bagsHideEmpty,
        collapsed = s.collapsed,
        openStacks = bags.openStacks,
        sortKey = s.sortKey,
        descending = s.descending,
    })
end

local function restButtons(bags, list)
    for _, b in ipairs(list) do
        if b then
            ns.restButton(b, bags.offline)
        end
    end
    if bags.offline and bags.bagBar then
        bags.bagBar:Hide()
    end
end

local function bankSlots(bags)
    local slots = bags.freeCounts and BagLogic.usedLabel(bags.freeCounts)
        or BagLogic.allBagsLabel((bags.total - bags.free) .. " / " .. bags.total .. " Slots")
    if not bags.offline or bags.viewing or bags.known then
        return slots
    end
    if not ns.hasSyndicator() then
        return "|cff8898a8install Syndicator to see it here|r"
    end
    return "|cff8898a8visit a banker to see it here|r"
end

local function paintTitle(bags)
    if bags.isGuild then
        if ns.paintGuildTop then
            ns.paintGuildTop(bags)
        end
        return
    end
    if bags.isBank then
        bags.titleText:SetText(bags.ownerName() .. "'s Bank")
        bags.freeText:SetText(bankSlots(bags))
        restButtons(bags, { bags.sortBtn or false, bags.bagBtn or false, bags.depositBtn or false })
        return
    end
    bags.titleText:SetText(bags.ownerName() .. "'s Inventory")
    bags.freeText:SetText(
        bags.freeCounts and BagLogic.freeLabel(bags.freeCounts) or BagLogic.allBagsLabel(bags.free .. " Slots Free")
    )
    restButtons(bags, { bags.sortBtn or false, bags.bagBtn or false, bags.keyBtn or false })
end

local function paintHistoryButton(bags)
    if not bags.historyBtn then
        return
    end
    local on = Win.state(bags).area == "gfas:history"
    bags.historyBtn.on:SetShown(on)
    bags.historyBtn.lit:SetShown(on)
    if bags.historyBtn.text then
        Skin.font(bags.historyBtn.text, 12, on and "accent" or "text")
    end
end

local function drawAll(bags, allEntries)
    bags.drawSide()
    Win.paintHeader(bags)
    for _, t in ipairs(bags.targets or {}) do
        t.data = t.list:IsVisible() and Win.targetData(bags, t, allEntries) or nil
    end
    bags.drawList()
    bags.drawFoot()
    if bags.hasActs and ns.postPanelInit then
        ns.postPanelInit()
        ns.postRefresh()
    end
    bags.paintMakeRoom()
    paintHistoryButton(bags)
    if ns.paintMailPanel then
        ns.paintMailPanel()
    end
    if ns.paintInboxPanel then
        ns.paintInboxPanel()
    end
    if ns.mailPage then
        ns.mailPage.paint()
        ns.auctionHistory.paint()
        ns.vendorHistory.paint()
    end
    if ns.vendorShop then
        ns.vendorShop.paint()
        ns.vendorReturns.paint()
    end
end

local function beforeRead(bags)
    bags.lastUpdate = time()
    if bags.hasActs and ns.activity then
        ns.activity.onUpdate()
    end
    if bags.hasActs then
        bags.trackRecent()
    end
end

function Api.update(bags)
    if ns.holdJunkButton then
        ns.holdJunkButton()
    end
    local f = bags.frame
    if not (f and f:IsShown()) then
        return
    end
    beforeRead(bags)
    local allEntries, s = readTree(bags)
    local entries = BagLogic.inArea(allEntries, bags.tree, s.area)
    bags.catCounts = BagLogic.counts(entries, bags.tree)
    if s.selected and (bags.catCounts[s.selected] or 0) == 0 then
        s.selected = nil
    end
    local query = bags.query or ""
    local search = searchFor(query)
    bags.footCounts =
        BagLogic.footCounts(BagLogic.shown(entries, bags.tree, s.selected, search), Win.actionContext, Win.netAH)
    local matches = footMatches(bags, entries, search)
    auctionQueue(bags, allEntries)
    bags.data = listData(bags, s, { entries = entries, matches = matches, query = query })
    addRuleRows(bags, s, allEntries, query)
    paintTitle(bags)
    drawAll(bags, allEntries)
end
