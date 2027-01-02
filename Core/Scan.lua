local _, ns = ...
local Logic = ns.Logic
local db = ns.db

local NEVER_AUCTIONED = { [1] = true, [4] = true, [7] = true, [8] = true }
local BOUND_LINES = {
    "ITEM_SOULBOUND",
    "ITEM_ACCOUNTBOUND",
    "ITEM_BNETACCOUNTBOUND",
    "ITEM_BIND_TO_ACCOUNT",
    "ITEM_BIND_TO_BNETACCOUNT",
}

local function slotTip(bag, slot)
    local data
    return function()
        if data == nil then
            data = false
            if C_TooltipInfo and C_TooltipInfo.GetBagItem then
                local ok, d = pcall(C_TooltipInfo.GetBagItem, bag, slot)
                if ok and type(d) == "table" then
                    data = d
                end
            end
        end
        return data or nil
    end
end

local function boundLine(tip)
    local data = tip()
    if not data or not data.lines then
        return nil
    end
    for i = 2, math.min(#data.lines, 8) do
        local text = data.lines[i].leftText
        if type(text) == "string" and not (issecretvalue and issecretvalue(text)) then
            for _, name in ipairs(BOUND_LINES) do
                local line = _G[name]
                if line and text == line then
                    return text
                end
            end
        end
    end
    return nil
end

local function isBound(info, bindType, tip)
    if info.isBound or NEVER_AUCTIONED[bindType] then
        return true
    end
    return bindType ~= nil and bindType ~= 0 and boundLine(tip) ~= nil
end

local function hasRedLine(data)
    if not data or not data.lines then
        return false
    end
    for i = 2, #data.lines do
        local line = data.lines[i]
        for _, c in ipairs({ line.leftColor or false, line.rightColor or false }) do
            if c and c.r > 0.9 and c.g < 0.25 and c.b < 0.25 then
                return true
            end
        end
    end
    return false
end

function ns.cannotUseLink(link)
    if not (link and C_TooltipInfo and C_TooltipInfo.GetHyperlink) then
        return false
    end
    local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
    return ok and hasRedLine(data) or false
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

local repairTip
local function repairOf(bag, slot, tip)
    local get = C_Container.GetContainerItemDurability
    if not get then
        return false
    end
    local cur, max = get(bag, slot)
    if not (cur and max and max > 0 and cur < max) then
        return false
    end
    local cost
    local data = (tip or slotTip(bag, slot))()
    if data and type(data.repairCost) == "number" and data.repairCost > 0 then
        cost = data.repairCost
    end
    if not cost then
        repairTip = repairTip or CreateFrame("GameTooltip", "GoingForASongRepairTip", nil, "GameTooltipTemplate")
        repairTip:SetOwner(UIParent, "ANCHOR_NONE")
        local ok, _, c = pcall(repairTip.SetBagItem, repairTip, bag, slot)
        repairTip:Hide()
        if ok and type(c) == "number" and c > 0 then
            cost = c
        end
    end
    return true, cost, cur, max
end
ns.repairOf = repairOf

local function itemFields(info)
    local name, link, quality, ilvl, reqLevel, _, _, _, _, icon, sellPrice, classID, _, bindType =
        C_Item.GetItemInfo(info.hyperlink or info.itemID)
    if info.hasNoValue and sellPrice ~= nil then
        sellPrice = 0
    end
    return {
        itemID = info.itemID,
        link = link or info.hyperlink,
        name = name,
        quality = quality or info.quality or 1,
        icon = info.iconFileID or icon,
        count = info.stackCount or 1,
        ilvl = ilvl,
        reqLevel = reqLevel,
        classID = classID,
        vendorUnit = sellPrice,
        ahUnit = ns.ahUnitPrice(info.hyperlink or link, info.itemID),
    },
        bindType
end

local function setFields(e, bag, slot)
    local inSet, setList
    if C_Container.GetContainerItemEquipmentSetInfo then
        inSet, setList = C_Container.GetContainerItemEquipmentSetInfo(bag, slot)
    end
    e.inSet = inSet and true or false
    e.setNames = type(setList) == "string" and setList or nil
end

local function bindFields(e, info, bindType, tip)
    local bound = isBound(info, bindType, tip)
    e.bound = bound
    e.boe = (bindType == 2 and not bound) and true or false
    e.bindText = bound and boundLine(tip) or nil
end

local function stateFields(e, bag, slot, tip)
    e.unusable = hasRedLine(tip())
    if (e.classID == 2 or e.classID == 4) and not e.bound then
        e.damaged, e.repair = repairOf(bag, slot, tip)
    end
    e.category, e.categoryName = ns.categoryOf(e.link or e.itemID, bag, slot)
    if ns.where() == "auction" and ns.listingFor and not e.bound then
        e.liveUnit = ns.groupPrice(e)
        e.handPriced = ns.handPriced(e) or nil
    end
end

function ns.readSlot(bag, slot)
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if not (info and info.itemID) then
        return nil
    end
    local e, bindType = itemFields(info)
    e.bag, e.slot = bag, slot
    setFields(e, bag, slot)
    local tip = slotTip(bag, slot)
    bindFields(e, info, bindType, tip)
    stateFields(e, bag, slot, tip)
    return e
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

local OPEN_GRACE = 1
ns.openedAt = {}
local function onScreen(place, flag, ...)
    if not flag then
        return false
    end
    if GetTime() - (ns.openedAt[place] or -OPEN_GRACE) < OPEN_GRACE then
        return true
    end
    local seen = false
    for _, name in ipairs({ ... }) do
        local fr = _G[name]
        if fr and fr.IsShown then
            seen = true
            if fr:IsShown() then
                return true
            end
        end
    end
    return not seen
end

function ns.where()
    if onScreen("auction", ns.ahOpen, "AuctionHouseFrame", "AuctionFrame") then
        return "auction"
    end
    if SignedSealedDelivered.API.IsMailboxOpen() then
        return "mail"
    end
    if onScreen("vendor", ns.merchantOpen, "MerchantFrame") then
        return "vendor"
    end
    if onScreen("bank", ns.bankOpen, "BankFrame") then
        return "bank"
    end
    return nil
end

function ns.recommendation(e)
    return Logic.recommend(e, db(), ns.ahAge(e))
end
