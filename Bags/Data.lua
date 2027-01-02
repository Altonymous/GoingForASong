local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local Logic, BagLogic = ns.Logic, ns.BagLogic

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

function Win.qualityHex(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c and c.hex then
        return c.hex
    end
    if c and c.r then
        return ("|cff%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255)
    end
    return "|cffffffff"
end

function Win.signed(n)
    if n >= 0 then
        return "|cff78d088+|r" .. Logic.money(n)
    end
    return Logic.loss(n)
end

function Win.stackable(e)
    local most = C_Item.GetItemMaxStackSizeByID and C_Item.GetItemMaxStackSizeByID(e.itemID)
    return (most or 1) > 1
end

local NONE = "|cff8898a8-|r"
local CELLS = {}

function CELLS.count(e, count)
    local stacks = e.stacks and #e.stacks or 1
    return count > 1 and tostring(count) or "", stacks > 1 and (stacks .. " stacks") or ""
end

function CELLS.tags(e)
    local t = Logic.tags(Win.db(), e)
    return t[1] and ("|cffc8c0a8" .. t[1] .. "|r") or "", t[2] and table.concat(t, ", ", 2) or ""
end

function CELLS.ilvl(e)
    return tostring(BagLogic.gearLevel(e) or ""), ""
end

function CELLS.req(e)
    return (e.reqLevel or 0) > 1 and tostring(e.reqLevel) or "", ""
end

function CELLS.vendor(e, count)
    local repair = e.damaged and e.repair and not e.bound and ("|cffff9933repair|r " .. Logic.money(e.repair)) or nil
    if not e.vendorUnit or e.vendorUnit == 0 then
        return NONE, repair or ""
    end
    return Logic.money(e.vendorUnit * count),
        repair or (count > 1 and e.vendorUnit >= 1 and (Logic.money(e.vendorUnit) .. " ea")) or ""
end

local function staleNote(e, unit, o)
    if not unit then
        return "|cff8898a8no recent price|r"
    end
    local age = not e.liveUnit and ns.ahAge and ns.ahAge(e)
    return (o.staleOn and age and age > Logic.staleSeconds(o)) and "|cff8898a8no recent price|r"
end

function CELLS.ah(e, count)
    if e.bound then
        return NONE, ""
    end
    local unit = Logic.unitPrice(e)
    local old = staleNote(e, unit, Win.db().opts)
    if not unit then
        return NONE, old
    end
    return Logic.money(unit * count), old or count > 1 and unit >= 1 and (Logic.money(unit) .. " ea") or ""
end

function CELLS.profit(e, count)
    local p = (not e.bound and e.vendorUnit) and Logic.profitEa(e, Win.db().opts)
    if not p then
        return NONE, ""
    end
    return Win.signed(p * count), count > 1 and math.abs(p) >= 1 and (Win.signed(p) .. " ea") or ""
end

function Win.cell(e, key)
    local fill = CELLS[key]
    if not fill then
        return "", ""
    end
    return fill(e, e.count or 1)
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
