local _, ns = ...
local BagLogic = ns.BagLogic

local SLOT_TAKES = {
    [1] = "HEAD",
    [2] = "NECK",
    [3] = "SHOULDER",
    [4] = "BODY",
    [5] = "CHEST ROBE",
    [6] = "WAIST",
    [7] = "LEGS",
    [8] = "FEET",
    [9] = "WRIST",
    [10] = "HAND",
    [11] = "FINGER",
    [12] = "FINGER",
    [13] = "TRINKET",
    [14] = "TRINKET",
    [15] = "CLOAK",
    [16] = "WEAPON 2HWEAPON WEAPONMAINHAND",
    [17] = "WEAPON WEAPONOFFHAND SHIELD HOLDABLE",
    [18] = "RANGED RANGEDRIGHT THROWN RELIC",
    [19] = "TABARD",
}

function BagLogic.slotTakes(invSlot, equipLoc)
    local takes = SLOT_TAKES[invSlot]
    local loc = equipLoc and equipLoc:match("^INVTYPE_(.+)$")
    if not (takes and loc) then
        return false
    end
    for t in takes:gmatch("%S+") do
        if t == loc then
            return true
        end
    end
    return false
end

function BagLogic.splitTargets(srcBag, itemFamily, bagList, isReagent)
    local function fits(b)
        if b.reagent then
            return isReagent == true
        end
        return b.family == 0 or bit.band(itemFamily or 0, b.family) ~= 0
    end
    local order = {}
    for _, b in ipairs(bagList) do
        if b.bag == srcBag then
            order[#order + 1] = b
        end
    end
    for _, b in ipairs(bagList) do
        if b.bag ~= srcBag and b.family == 0 then
            order[#order + 1] = b
        end
    end
    for _, b in ipairs(bagList) do
        if b.bag ~= srcBag and b.family ~= 0 then
            order[#order + 1] = b
        end
    end
    local out = {}
    for _, b in ipairs(order) do
        if fits(b) then
            for _, slot in ipairs(b.free) do
                out[#out + 1] = { bag = b.bag, slot = slot }
            end
        end
    end
    return out
end

function BagLogic.freeCounts(bagList)
    local c = { general = 0, generalSlots = 0, reagent = 0, profession = 0, hasReagent = false, hasProfession = false }
    for _, b in ipairs(bagList) do
        if b.reagent then
            c.reagent, c.hasReagent = c.reagent + (b.free or 0), true
        elseif (b.family or 0) ~= 0 then
            c.profession, c.hasProfession = c.profession + (b.free or 0), true
        else
            c.general, c.generalSlots = c.general + (b.free or 0), c.generalSlots + (b.slots or 0)
        end
    end
    return c
end

local I = "Interface\\Icons\\"
BagLogic.SLOT_ICONS = {
    bags = I .. "INV_Misc_Bag_07",
    bank = I .. "INV_Box_02",
    reagent = I .. "INV_Misc_Herb_07",
    profession = I .. "INV_Pick_02",
}

local function kindEntries(out, c, where)
    if c.hasReagent then
        out[#out + 1] = {
            key = "reagent",
            text = c.reagent .. " free",
            title = "Free Reagent Slots",
            body = "Empty slots in the reagent bags of your " .. where .. ".",
        }
    end
    if c.hasProfession then
        out[#out + 1] = {
            key = "profession",
            text = c.profession .. " free",
            title = "Free Profession Bag Slots",
            body = "Empty slots in the profession bags of your "
                .. where
                .. ", which hold only their own kind of item.",
        }
    end
    return out
end

function BagLogic.slotEntries(c, free, total, isBank)
    if isBank then
        if not c then
            return {
                {
                    key = "bank",
                    text = (total - free) .. " / " .. total .. " used",
                    title = "Bank Slots",
                    body = "Slots used in your bank, of all it has, every bag counted together.",
                },
            }
        end
        return kindEntries({
            {
                key = "bank",
                text = (c.generalSlots - c.general) .. " / " .. c.generalSlots .. " used",
                title = "Bank Slots",
                body = "Slots used in your bank, of all it has, not counting reagent or profession bags.",
            },
        }, c, "bank")
    end
    if not c then
        return {
            {
                key = "bags",
                text = free .. " free",
                title = "Free Bag Slots",
                body = "Empty slots in all your bags, counted together.",
            },
        }
    end
    return kindEntries({
        {
            key = "bags",
            text = c.general .. " free",
            title = "Free Bag Slots",
            body = "Empty slots in your bags, not counting reagent or profession bags.",
        },
    }, c, "bags")
end

function BagLogic.splitTarget(srcBag, itemFamily, bagList, isReagent)
    local t = BagLogic.splitTargets(srcBag, itemFamily, bagList, isReagent)[1]
    if t then
        return t.bag, t.slot
    end
end

function BagLogic.splitMax(total, maxStack)
    return math.max(math.min(total - 1, maxStack or total), 1)
end

local function pickStacks(stacks, n)
    local exact, over, top
    for _, st in ipairs(stacks) do
        if not st.locked then
            if st.count == n then
                exact = exact or st
            end
            if st.count > n and (not over or st.count < over.count) then
                over = st
            end
            if not top or st.count > top.count then
                top = st
            end
        end
    end
    return exact, over, top
end

local function gatherPlan(stacks, top)
    local rest = {}
    for _, st in ipairs(stacks) do
        if st ~= top and not st.locked then
            rest[#rest + 1] = st
        end
    end
    return { mode = "gather", piece = top, sources = rest }
end

function BagLogic.splitPlan(stacks, n, auto)
    local exact, over, top = pickStacks(stacks, n)
    if not top then
        return nil
    end
    if over and (auto or not exact) then
        return { mode = "split", from = auto and top or over, once = not auto }
    end
    if exact then
        return { mode = "apart", piece = exact }
    end
    return gatherPlan(stacks, top)
end

function BagLogic.merge(entries)
    local out, byKey = {}, {}
    for _, e in ipairs(entries) do
        local key = BagLogic.stackKey(e)
        local row = byKey[key]
        if row then
            row.count = row.count + (e.count or 1)
            row.stacks[#row.stacks + 1] = e
        else
            row = setmetatable({ count = e.count or 1, stacks = { e } }, { __index = e })
            byKey[key] = row
            out[#out + 1] = row
        end
    end
    return out
end
