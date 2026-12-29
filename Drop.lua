local _, ns = ...
local BagLogic = ns.BagLogic
local bags = ns.bags

local INV_FIRST, INV_LAST = 1, 19

local function state() return ns.db().bags end

local dropFrom
function ns.dropSlot() return dropFrom end

local function lockedGearSlot()
    for slot = INV_FIRST, INV_LAST do
        if IsInventoryItemLocked(slot) then return slot end
    end
end

-- Picking an item up locks the bag slot it came from, so a locked slot holding the cursor's item means the bags.
local function fromBags(itemID)
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.isLocked and info.itemID == itemID then return true end
        end
    end
    return false
end

local function bankSpace()
    local list = {}
    for _, bag in ipairs(ns.bankBags()) do
        local _, fam = C_Container.GetContainerNumFreeSlots(bag)
        list[#list + 1] = { bag = bag, family = fam or 0, free = C_Container.GetContainerFreeSlots(bag) or {} }
    end
    return list
end

-- Picking an item up locks its slot, so a locked bank slot holding the cursor's item means the bank.
local function fromBank(itemID)
    for _, bag in ipairs(ns.bankBags()) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.isLocked and info.itemID == itemID then return true end
        end
    end
    return false
end

-- One "Drop here" box per window: it puts what the cursor holds in that window's first free slot.
local function dropBox(w, space, where, stateOf)
    local box
    local function put()
        local kind, itemID = GetCursorInfo()
        if kind ~= "item" then return end
        local family = C_Item.GetItemFamily and C_Item.GetItemFamily(itemID) or 0
        local bag, slot = BagLogic.splitTarget(nil, family, space())
        if bag then C_Container.PickupContainerItem(bag, slot) end
    end
    local function build()
        if box then return box end
        box = CreateFrame("Button", nil, UIParent)
        box:SetSize(220, 56)
        box:SetFrameStrata("DIALOG")
        box:SetMovable(true)
        box:SetClampedToScreen(true)
        box:RegisterForClicks("LeftButtonUp")
        -- The left button is the drop, so moving takes the right one.
        box:RegisterForDrag("RightButton")
        box.edge = box:CreateTexture(nil, "BACKGROUND")
        box.edge:SetAllPoints()
        box.edge:SetColorTexture(0.97, 0.82, 0, 1)
        box.bg = box:CreateTexture(nil, "BORDER")
        box.bg:SetPoint("TOPLEFT", 2, -2)
        box.bg:SetPoint("BOTTOMRIGHT", -2, 2)
        box.bg:SetColorTexture(0.18, 0.16, 0.05, 0.95)
        box.text = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        box.text:SetPoint("CENTER")
        box.text:SetText("Drop here\nto put it in your " .. where)
        box:SetScript("OnClick", put)
        box:SetScript("OnReceiveDrag", put)
        box:SetScript("OnDragStart", function(self) self:StartMoving() end)
        box:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            local point, _, rel, x, y = self:GetPoint()
            stateOf().dropPos = { point = point, rel = rel, x = x, y = y }
        end)
        box:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine("Drop here")
            GameTooltip:AddLine("Puts what you hold in your first free " .. (where == "bank" and "bank" or "bag")
                .. " slot. Right-drag to move this.", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        box:SetScript("OnLeave", function() GameTooltip:Hide() end)
        box:Hide()
        w.dropWin = box
        return box
    end
    local function anchor(b)
        b:ClearAllPoints()
        local p = stateOf().dropPos
        if p then b:SetPoint(p.point, UIParent, p.rel, p.x, p.y)
        else b:SetPoint("BOTTOMRIGHT", w.frame, "BOTTOMRIGHT", -40, 60) end
    end
    return function(show)
        local b = build()
        if show and not b:IsShown() then anchor(b) end
        b:SetShown(show and true or false)
    end
end

local bagsBox = dropBox(bags, ns.bagSpace, "bags", state)
local bankBox = dropBox(ns.bank, bankSpace, "bank", function()
    local d = ns.db()
    d.bank = d.bank or {}
    return d.bank
end)

function ns.updateDrop()
    local kind, itemID = GetCursorInfo()
    local held = kind == "item" and itemID
    local open = bags.frame and bags.frame:IsShown()
    local bankOpen = ns.bank.frame and ns.bank.frame:IsShown()
    local holding = open and held and not fromBags(itemID)
    local from = holding and lockedGearSlot() or nil
    bagsBox(holding)
    bankBox(bankOpen and held and not fromBank(itemID))
    if from ~= dropFrom then
        dropFrom = from
        if open then ns.updateBags() end
    end
end

local watch = CreateFrame("Frame")
watch:RegisterEvent("CURSOR_CHANGED")
watch:RegisterEvent("ITEM_LOCK_CHANGED")
watch:SetScript("OnEvent", function() ns.updateDrop() end)
