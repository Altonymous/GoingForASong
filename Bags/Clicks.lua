local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local Logic, BagLogic = ns.Logic, ns.BagLogic
local S = ns.BagShared
local RESET_KEY = S.RESET_KEY

local function modifiedClick()
    return IsModifiedClick and IsModifiedClick()
end

local function altOnly()
    return IsAltKeyDown and IsAltKeyDown() and not IsControlKeyDown() and not IsShiftKeyDown()
end

local function rowLink(rec)
    local link = rec.kind == "log" and rec.link
    if link then
        return link
    end
    return rec.e and rec.e.link
end

local function logClick(bags, rec, button, row)
    if rec.mail then
        return ns.inboxClick(rec, button, row)
    end
    if rec.rule then
        return bags.ruleClick(rec, row)
    end
    if button == "LeftButton" and modifiedClick() and rec.link and HandleModifiedItemClick then
        HandleModifiedItemClick(rec.link)
    end
end

local function areaClick(bags, row, e, button)
    local area = row.target and row.target.area or Win.state(bags).area
    if bags.hasActs and area == "gfas:mail" and button == "RightButton" and ns.attachToCurrentMail then
        ns.attachToCurrentMail(e)
        return true
    end
    if row.target and area == "gfas:autosell" and button == "LeftButton" and not modifiedClick() then
        Logic.setAuto(Win.db(), e.itemID, false)
        bags.update()
        return true
    end
    return false
end

local function loadToPost(bags, e)
    local d = Win.db()
    if Logic.queueOf(d, e.itemID) ~= "auction" then
        Logic.setQueue(d, e.itemID, "auction")
    end
    bags.chosenNext = BagLogic.stackKey(e)
    if bags.skipped then
        bags.skipped[bags.chosenNext] = nil
    end
    if ns.activity then
        ns.activity.show("auction", "Sell")
    end
    bags.update()
end

local function searchesOnClick()
    local mode = Win.db().opts.ahClick or "follow"
    if mode ~= "follow" then
        return mode == "search"
    end
    local s = ns.activity and ns.activity.state()
    return (s and s.sections.auction or "Buy") == "Buy"
end

local function pickClick(bags, e, button)
    if button == "LeftButton" then
        if not InCombatLockdown() then
            C_Container.PickupContainerItem(e.bag, e.slot)
        end
        return true
    end
    if button ~= "RightButton" then
        return false
    end
    if searchesOnClick() and ns.buy then
        ns.activity.show("auction", "Buy")
        ns.buy.searchItem(e)
        return true
    end
    loadToPost(bags, e)
    return true
end

local function plainClick(bags, row, rec, button)
    local e = rec.e
    if button == "LeftButton" and modifiedClick() and e.link and HandleModifiedItemClick then
        HandleModifiedItemClick(e.link)
        return
    end
    if rec.pick and pickClick(bags, e, button) then
        return
    end
    if bags.isGuild and not bags.offline and ns.guildRowClick then
        ns.guildRowClick(row, button)
    end
end

local function itemClick(bags, row, rec, button)
    local e = rec.e
    if bags.hasActs and not rec.stack and button == "MiddleButton" then
        return bags.toggleProtect(row)
    end
    if areaClick(bags, row, e, button) then
        return
    end
    if bags.hasActs and not rec.stack and altOnly() then
        return bags.queueRecommended(row, button)
    end
    plainClick(bags, row, rec, button)
end

function Api.onRowClick(bags, row, button)
    local rec = row.rec
    if not rec then
        return
    end
    local link = Win.linkClick() and rowLink(rec)
    if link then
        return Win.linkToChat(link)
    end
    if rec.onClick then
        return rec.onClick(rec, button, row)
    end
    if rec.kind == "log" then
        return logClick(bags, rec, button, row)
    end
    if rec.kind ~= "item" then
        local c = Win.state(bags).collapsed
        c[rec.node.key] = not c[rec.node.key] or nil
        bags.update()
        return
    end
    itemClick(bags, row, rec, button)
end

function Api.toggleProtect(bags, row)
    local e = row.rec and row.rec.e
    if not e then
        return
    end
    local d = Win.db()
    if d.ignore[e.itemID] ~= nil then
        return bags.liftProtection(e, row)
    end
    Logic.setIgnored(d, e.itemID, true)
    bags.update()
end

function Api.queueRecommended(bags, row, button)
    local e = row.rec and row.rec.e
    if not e then
        return
    end
    local act = ns.recommendation(e)
    if act ~= "auction" and act ~= "vendor" then
        return ns.notice(
            act == "scan" and "Scan the auction house first: there is no recommendation yet."
                or "Nothing is recommended for this item."
        )
    end
    local d = Win.db()
    local ctx = Win.actionContext(e, row.rec)
    if not BagLogic.actionState(e, act, ctx) then
        return
    end
    if BagLogic.needsConfirm(act, ctx) then
        return bags.onAction(row, act, button)
    end
    d.queueAmt[e.itemID] = nil
    Logic.cycleQueue(d, e.itemID, act, button, e)
    bags.update()
end

local function protectAction(bags, d, row, e, button, from)
    if not row.rec.stack and (Win.stackable(e) or button == "RightButton") then
        return bags.openProtect(row, from)
    end
    if d.ignore[e.itemID] ~= nil then
        return bags.liftProtection(e, from or row)
    end
    Logic.setIgnored(d, e.itemID, true)
    bags.update()
end

local function needsRecipient(d, rec, e, act, ctx)
    return act == "mail"
        and not rec.stack
        and Logic.queueOf(d, e.itemID) ~= "mail"
        and #Logic.mailRecipients(d, e.itemID) == 0
        and not BagLogic.needsConfirm(act, ctx)
end

local function firstMail(bags, d, row, e, button, from)
    local guess = ns.mailGuess and ns.mailGuess(e)
    if not guess then
        return ns.openMailPick(e, from or row, button == "RightButton", Win.mailFree(e))
    end
    Logic.addMailRecipient(d, e.itemID, guess, nil, false, true)
    Logic.setQueue(d, e.itemID, "mail", false)
    bags.update()
end

local function confirmAction(bags, d, row, act, ctx, button, from)
    local e = row.rec.e
    return ns.confirmProtected(e, act, ctx, function(remove)
        if remove then
            Logic.setKeep(d, e.itemID, 0)
            Logic.setIgnored(d, e.itemID, false)
        else
            Logic.setOverride(d, e.itemID, act)
        end
        bags.onAction(row, act, remove and button or "LeftButton", from)
    end)
end

local function visitAction(e, act)
    local where = ns.where()
    if act == "vendor" and where == "vendor" then
        ns.sellItem(e)
        return true
    end
    if act == "bank" and where == "bank" then
        ns.bankItem(e)
        return true
    end
    if act == "auction" and where == "auction" then
        loadToPost(ns.bags, e)
        return true
    end
    return false
end

function Api.onAction(bags, row, act, button, from)
    local rec = row.rec
    local e = rec and rec.e
    if not e then
        return
    end
    local d = Win.db()
    if act == "protect" then
        return protectAction(bags, d, row, e, button, from)
    end
    local ctx = Win.actionContext(e, rec)
    if not BagLogic.actionState(e, act, ctx) then
        return
    end
    if needsRecipient(d, rec, e, act, ctx) then
        return firstMail(bags, d, row, e, button, from)
    end
    if BagLogic.needsConfirm(act, ctx) then
        return confirmAction(bags, d, row, act, ctx, button, from)
    end
    if button == "LeftButton" and visitAction(e, act) then
        return
    end
    if rec.stack then
        Logic.toggleStack(d, e.itemID, rec.parent.stacks, rec.index, act, rec.parent)
        bags.update()
        return
    end
    d.queueAmt[e.itemID] = nil
    Logic.cycleQueue(d, e.itemID, act, button, e)
    bags.update()
end

function Api.postProtected(bags, row)
    local rec = row.rec
    local e = rec and rec.e
    if not e then
        return
    end
    local d = Win.db()
    local function postNext()
        if Logic.queueOf(d, e.itemID) ~= "auction" then
            Logic.setQueue(d, e.itemID, "auction")
        end
        bags.chosenNext = BagLogic.stackKey(e)
        if bags.skipped then
            bags.skipped[bags.chosenNext] = nil
        end
        bags.update()
    end
    local ctx = Win.actionContext(e, rec)
    local asks = ctx.override ~= "auction" and (ctx.protected or (ctx.partProtect or 0) >= (ctx.held or 1))
    if not asks then
        return postNext()
    end
    ns.confirmProtected(e, "auction", ctx, function(remove)
        if remove then
            Logic.setKeep(d, e.itemID, 0)
            Logic.setIgnored(d, e.itemID, false)
        else
            Logic.setOverride(d, e.itemID, "auction")
        end
        postNext()
    end)
end

function Api.scroll(bags, step)
    if bags.protectBox then
        bags.protectBox:Hide()
    end
    bags.offset = math.max(0, math.min((bags.offset or 0) + step, math.max(0, #(bags.data or {}) - 1)))
    bags.drawList()
end

function Win.paintFold(f, open)
    if f.arrow then
        Win.turnArrow(f.arrow, open)
    else
        f.text:SetText(open and "-" or "+")
    end
end

function Win.filingDrag()
    local kind = GetCursorInfo()
    return kind == "item"
end

local function dropOnView(bags, key)
    local kind, itemID, link = GetCursorInfo()
    if kind ~= "item" or not itemID then
        return false
    end
    ClearCursor()
    local d = Win.db()
    if key == "gfas:protected" then
        Logic.setIgnored(d, itemID, true)
        ns.notice(("Protected %s."):format(link or "the item"))
    else
        Logic.setAuto(d, itemID, true)
        ns.notice(("%s is on the Auto-Sell List."):format(link or "The item"))
    end
    bags.update()
    return true
end

local function notCategory(bags, b, key)
    return bags.hasActs == false
        or b.isArea
        or b.isHeading
        or type(key) ~= "string"
        or (key:find("^gfas:") and key ~= RESET_KEY)
end

local function fileInto(api, b, itemID, link)
    local key = b.key
    ClearCursor()
    local item = link or "the item"
    if (key == RESET_KEY or key == "miscellaneous") and api.RemoveItemCategory then
        api.RemoveItemCategory(itemID)
        ns.notice(("%s is filed automatically again."):format(item))
    elseif api.SetItemCategory(itemID, key) then
        ns.notice(("Moved %s to %s."):format(item, b.name or key))
    else
        ns.alert(("Going for a Song: Songbook could not file %s in %s."):format(item, b.name or key))
    end
    return true
end

function Api.fileDropped(bags, b)
    local key = b.key
    if bags.hasActs and (key == "gfas:protected" or key == "gfas:autosell") then
        return dropOnView(bags, key)
    end
    if key == RESET_KEY and not Win.filingDrag() then
        return true
    end
    if notCategory(bags, b, key) then
        return false
    end
    local kind, itemID, link = GetCursorInfo()
    if kind ~= "item" or not itemID then
        return false
    end
    local api = _G.Songbook and _G.Songbook.API
    if not (api and api.SetItemCategory) then
        return false
    end
    return fileInto(api, b, itemID, link)
end
