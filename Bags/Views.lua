local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local Logic, BagLogic = ns.Logic, ns.BagLogic

local function idsWhere(entries, keep)
    local ids = {}
    for _, e in ipairs(entries) do
        if keep(e) then
            ids[e.itemID] = true
        end
    end
    return ids
end

local function unbound(e)
    return not e.bound
end

local function vendorable(e)
    return (e.vendorUnit or 0) > 0
end

local function placeViews(bags, entries, views)
    if bags.offline then
        return
    end
    views[#views + 1] = { key = "gfas:auction", name = "Auction", icon = 463874, items = idsWhere(entries, unbound) }
    views[#views + 1] = { key = "gfas:vendor", name = "Vendor", icon = 133785, items = idsWhere(entries, vendorable) }
    if not (bags.hasActs and ns.where() == "mail") then
        return
    end
    local mailable = idsWhere(entries, unbound)
    views[#views + 1] = {
        key = "gfas:inbox",
        name = "Inbox",
        icon = "Interface\\Icons\\INV_Letter_02",
        items = {},
        noCount = true,
    }
    views[#views + 1] = { key = "gfas:mail", name = "Mail", icon = "Interface\\Icons\\INV_Letter_15", items = mailable }
end

function Win.pinnedViews(bags, entries)
    local d = Win.db()
    local protected = idsWhere(entries, function(e)
        return d.ignore[e.itemID] ~= nil or d.keep[e.itemID]
    end)
    local protectedView = { key = "gfas:protected", name = "Protected", icon = ns.PROTECT_ICON, items = protected }
    if bags.isBank then
        return { protectedView }
    end
    if bags.isGuild then
        return ns.guildViews and ns.guildViews() or {}
    end
    local views = {
        {
            key = "gfas:recent",
            name = "Recent Items",
            icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
            items = BagLogic.idSet(Win.state(bags).recent or {}),
        },
        protectedView,
        {
            key = "gfas:cheapest",
            name = "Cheapest",
            icon = "Interface\\Icons\\INV_Misc_Coin_02",
            items = {},
            noCount = true,
        },
        {
            key = "gfas:autosell",
            name = "Auto-Sell",
            icon = 133784,
            items = idsWhere(entries, function(e)
                return d.auto[e.itemID]
            end),
        },
        {
            key = "gfas:history",
            name = "History",
            icon = "Interface\\Icons\\INV_Scroll_03",
            items = {},
            noCount = true,
        },
    }
    placeViews(bags, entries, views)
    return views
end

function Win.auctionDefs()
    return {
        {
            key = "gfas:sec:queued",
            name = "Queued for Auction",
            has = function(e)
                local c = Win.actionContext(e)
                if c.protected and c.override ~= "auction" then
                    return false
                end
                return c.queued == "auction" or (c.part and c.part.auction) and true or false
            end,
        },
        {
            key = "gfas:sec:recommended",
            name = "Recommended for Auction",
            has = function(e)
                local c = Win.actionContext(e)
                return c.rec == "auction" and (BagLogic.actionState(e, "auction", c)) and true or false
            end,
        },
        {
            key = "gfas:sec:other",
            name = "Other Auctionable Items",
            has = function()
                return true
            end,
        },
    }
end

function Win.vendorDefs(repairKeys)
    return {
        {
            key = "gfas:sec:repair",
            name = "Repair for Auction",
            has = function(e)
                return repairKeys[BagLogic.stackKey(e)] or false
            end,
        },
        {
            key = "gfas:sec:vrecommended",
            name = "Recommended for Vendor",
            has = function(e)
                local c = Win.actionContext(e)
                return c.rec == "vendor" and (BagLogic.actionState(e, "vendor", c)) and true or false
            end,
        },
        {
            key = "gfas:sec:vother",
            name = "Other Sellable Items",
            has = function()
                return true
            end,
        },
    }
end

function Win.mailDefs(groups)
    local defs = {}
    for i, g in ipairs(groups) do
        local inGroup = {}
        for _, it in ipairs(g.items) do
            inGroup[it.row.itemID] = true
        end
        local name = g.forPost and ("To " .. g.name .. " (to post)")
            or g.name and ("To " .. g.name)
            or "Queued, nobody picked yet"
        defs[#defs + 1] = {
            key = "gfas:sec:mail" .. i,
            name = name,
            has = function(e)
                return inGroup[e.itemID] or false
            end,
        }
    end
    defs[#defs + 1] = {
        key = "gfas:sec:mother",
        name = "Other Mailable Items",
        has = function(e)
            return not e.bound
        end,
    }
    return defs
end

function Win.sectionOpts(bags)
    local s = Win.state(bags)
    return {
        hideEmpty = true,
        collapsed = s.collapsed,
        openStacks = bags.openStacks,
        sortKey = s.sortKey,
        descending = s.descending,
    }
end

function Win.vendorData(bags, pool, selected, matches)
    local fresh, stale = {}, {}
    if CanMerchantRepair and CanMerchantRepair() then
        fresh, stale = Logic.toRepair(ns.entries or {}, Win.db(), Win.db().opts, ns.ahAge)
    end
    local keys = {}
    bags.repairFresh, bags.repairStale = fresh, {}
    for _, e in ipairs(fresh) do
        keys[BagLogic.stackKey(e)] = true
    end
    for _, e in ipairs(stale) do
        keys[BagLogic.stackKey(e)] = true
        bags.repairStale[BagLogic.stackKey(e)] = true
    end
    return BagLogic.sections(pool, bags.tree, selected, matches, Win.sectionOpts(bags), Win.vendorDefs(keys))
end

function Win.mailData(bags, pool, selected, matches)
    bags.mailGroups = Logic.mailGroups(Win.db(), bags.mailRows(), bags.mailFree, ns.postCharacter())
    return BagLogic.sections(pool, bags.tree, selected, matches, Win.sectionOpts(bags), Win.mailDefs(bags.mailGroups))
end

function Win.awayData(bags, area, allEntries)
    local d = Win.db()
    local defs
    if area == "gfas:vendor" then
        defs = {
            {
                key = "gfas:sec:vqueued",
                name = "Queued for Vendor and Auto-Sell",
                has = function(e)
                    return Logic.queueOf(d, e.itemID, e) == "vendor"
                end,
            },
        }
    elseif area == "gfas:mail" then
        bags.mailGroups = Logic.mailGroups(d, bags.mailRows(), bags.mailFree, ns.postCharacter())
        defs = Win.mailDefs(bags.mailGroups)
        defs[#defs] = nil
    else
        return {}
    end
    return BagLogic.sections(allEntries, bags.tree, nil, nil, Win.sectionOpts(bags), defs)
end

function Win.targetData(bags, t, allEntries)
    if t.source then
        return t.source()
    end
    local area = t.area
    if area == "gfas:inbox" then
        return ns.inboxRows("")
    end
    if t.away then
        return Win.awayData(bags, area, allEntries)
    end
    if not BagLogic.find(bags.tree, area) then
        return {}
    end
    local pool = BagLogic.inArea(allEntries, bags.tree, area)
    if area == "gfas:vendor" then
        return Win.vendorData(bags, pool)
    end
    if area == "gfas:mail" then
        return Win.mailData(bags, pool)
    end
    local data = BagLogic.rows(pool, bags.tree, nil, nil, Win.sectionOpts(bags))
    if area == "gfas:autosell" and not bags.offline then
        local carried = {}
        for _, e in ipairs(allEntries) do
            carried[e.itemID] = true
        end
        for _, rec in ipairs(BagLogic.ruleRows("auto", Win.db(), carried, "", Win.state(bags).collapsed)) do
            data[#data + 1] = rec
        end
    end
    return data
end

function Api.mailRows()
    local rows, seen = {}, {}
    for _, e in ipairs(ns.entries or {}) do
        if not seen[e.itemID] then
            seen[e.itemID] = true
            rows[#rows + 1] = ns.stackedRow(e)
        end
    end
    return rows
end

function Api.mailFree(_, row)
    return math.max(0, (row.count or 1) - (Logic.partProtect(Win.db(), row.itemID) or 0))
end

function Api.auctionClosed(bags)
    bags.skipped, bags.posted, bags.chosenNext, bags.done = {}, 0, nil, {}
end

function Api.showAuctionView(bags)
    local s = Win.state(bags)
    if s.area == "gfas:auction" then
        return
    end
    bags.areaBefore = s.area or false
    s.area = "gfas:auction"
    bags.offset = 0
end

function Api.leaveAuctionView(bags)
    local before = bags.areaBefore
    bags.areaBefore = nil
    local s = Win.state(bags)
    if before == nil or s.area ~= "gfas:auction" then
        return
    end
    s.area = before or nil
    bags.offset = 0
end

function Api.ruleClick(bags, rec, row)
    local d = Win.db()
    if rec.rule == "protect" then
        Logic.setKeep(d, rec.itemID, 0)
        if d.ignore[rec.itemID] ~= nil then
            return bags.liftProtection({ itemID = rec.itemID, name = rec.name }, row)
        end
    else
        Logic.setAuto(d, rec.itemID, false)
    end
    bags.update()
end

function Api.state(bags)
    return Win.state(bags)
end
