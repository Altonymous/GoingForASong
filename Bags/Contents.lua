local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local BagLogic = ns.BagLogic

function Api.readBank(bags)
    bags.offline = ns.where() ~= "bank"
    if bags.offline then
        local items, free, total = ns.characterItems(nil, "bank")
        bags.known = items ~= nil
        bags.free, bags.total, bags.freeCounts = free or 0, total or 0, nil
        bags.entries = BagLogic.merge(items or {})
        return bags.entries
    end
    local out, space = {}, {}
    for _, bag in ipairs(ns.bankBags()) do
        local n = C_Container.GetContainerNumSlots(bag) or 0
        for slot = 1, n do
            local e = ns.readSlot(bag, slot)
            if e then
                out[#out + 1] = e
            end
        end
        if n > 0 then
            local free, family = C_Container.GetContainerNumFreeSlots(bag)
            space[#space + 1] = {
                free = free or 0,
                slots = n,
                family = family or 0,
                reagent = Enum and Enum.BagIndex and bag == Enum.BagIndex.Reagentbank or false,
            }
        end
    end
    bags.freeCounts = BagLogic.freeCounts(space)
    bags.entries = BagLogic.merge(out)
    bags.free, bags.total = bags.freeCounts.general, bags.freeCounts.generalSlots
    return bags.entries
end

function Api.ownerName(bags)
    if bags.viewing then
        return ns.characterLabel(bags.viewing, bags.kind)
    end
    return bags.myName()
end

function Api.myName()
    local name = SignedSealedDelivered.API.FullName("player") or ns.me or ""
    local class = select(2, UnitClass("player"))
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if color and color.colorStr then
        return "|c" .. color.colorStr .. name .. "|r"
    end
    return name
end

function Win.readOther(bags)
    local items, free, total = ns.characterItems(bags.viewing, bags.kind)
    if not items then
        bags.viewing = nil
        return bags.read()
    end
    bags.offline = true
    bags.free, bags.total, bags.freeCounts = free, total, nil
    bags.entries = BagLogic.merge(items)
    return bags.entries
end

local function readGuild(bags)
    local items, free, total = ns.readGuild(bags)
    bags.free, bags.total = free, total
    bags.entries = BagLogic.merge(items)
    return bags.entries
end

local function readBag(bags, bag, out, space)
    local n = C_Container.GetContainerNumSlots(bag) or 0
    for slot = 1, n do
        local e = ns.readSlot(bag, slot)
        if e and not (bags.hearthBtn and e.itemID == ns.hearthID()) then
            out[#out + 1] = e
        end
    end
    if n > 0 then
        local free, family = C_Container.GetContainerNumFreeSlots(bag)
        space[#space + 1] = { free = free or 0, slots = n, family = family or 0, reagent = bag > (NUM_BAG_SLOTS or 4) }
    end
end

local function readKeyring(out)
    if not (ns.keyringShown and ns.keyringShown()) then
        return
    end
    local keyring = ns.keyringBag()
    for slot = 1, C_Container.GetContainerNumSlots(keyring) or 0 do
        local e = ns.readSlot(keyring, slot)
        if e then
            out[#out + 1] = e
        end
    end
end

function Api.read(bags)
    if bags.viewing then
        return Win.readOther(bags)
    end
    if bags.isBank then
        return bags.readBank()
    end
    if bags.isGuild then
        return readGuild(bags)
    end
    bags.offline = false
    local out, space = {}, {}
    local first, last = ns.bagRange()
    for bag = first, last do
        readBag(bags, bag, out, space)
    end
    bags.freeCounts = BagLogic.freeCounts(space)
    local free = bags.freeCounts.general
    readKeyring(out)
    bags.entries, bags.free = BagLogic.merge(out), free
    return bags.entries
end
