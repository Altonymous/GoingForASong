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

local function freeSlot(itemID)
    local family = C_Item.GetItemFamily and C_Item.GetItemFamily(itemID) or 0
    local list = {}
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
        local _, fam = C_Container.GetContainerNumFreeSlots(bag)
        list[#list + 1] = { bag = bag, family = fam or 0, free = C_Container.GetContainerFreeSlots(bag) or {} }
    end
    return BagLogic.splitTarget(nil, family, list)
end

local function put()
    local kind, itemID = GetCursorInfo()
    if kind ~= "item" then return end
    local bag, slot = freeSlot(itemID)
    if bag then C_Container.PickupContainerItem(bag, slot) end
end

local win
local function build()
    if win then return win end
    win = CreateFrame("Button", nil, UIParent)
    win:SetSize(220, 56)
    win:SetFrameStrata("DIALOG")
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:RegisterForClicks("LeftButtonUp")
    -- The left button is the drop, so moving takes the right one.
    win:RegisterForDrag("RightButton")
    win.edge = win:CreateTexture(nil, "BACKGROUND")
    win.edge:SetAllPoints()
    win.edge:SetColorTexture(0.97, 0.82, 0, 1)
    win.bg = win:CreateTexture(nil, "BORDER")
    win.bg:SetPoint("TOPLEFT", 2, -2)
    win.bg:SetPoint("BOTTOMRIGHT", -2, 2)
    win.bg:SetColorTexture(0.18, 0.16, 0.05, 0.95)
    win.text = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    win.text:SetPoint("CENTER")
    win.text:SetText("Drop here\nto put it in your bags")
    win:SetScript("OnClick", put)
    win:SetScript("OnReceiveDrag", put)
    win:SetScript("OnDragStart", function(self) self:StartMoving() end)
    win:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, rel, x, y = self:GetPoint()
        state().dropPos = { point = point, rel = rel, x = x, y = y }
    end)
    win:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Drop here")
        GameTooltip:AddLine("Puts what you hold in your first free bag slot. Right-drag to move this.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    win:SetScript("OnLeave", function() GameTooltip:Hide() end)
    win:Hide()
    bags.dropWin = win
    return win
end

local function anchor(w)
    w:ClearAllPoints()
    local p = state().dropPos
    if p then w:SetPoint(p.point, UIParent, p.rel, p.x, p.y)
    else w:SetPoint("BOTTOMRIGHT", bags.frame, "BOTTOMRIGHT", -40, 60) end
end

function ns.updateDrop()
    local kind, itemID = GetCursorInfo()
    local open = bags.frame and bags.frame:IsShown()
    local holding = open and kind == "item" and itemID and not fromBags(itemID)
    local from = holding and lockedGearSlot() or nil
    local w = build()
    if holding and not w:IsShown() then anchor(w) end
    w:SetShown(holding and true or false)
    if from ~= dropFrom then
        dropFrom = from
        if open then ns.updateBags() end
    end
end

local watch = CreateFrame("Frame")
watch:RegisterEvent("CURSOR_CHANGED")
watch:RegisterEvent("ITEM_LOCK_CHANGED")
watch:SetScript("OnEvent", function() ns.updateDrop() end)
