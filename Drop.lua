local _, ns = ...
local BagLogic = ns.BagLogic
local bags = ns.bags

local INV_FIRST, INV_LAST = 1, 19

local dropFrom
function ns.dropSlot()
    return dropFrom
end

local function lockedGearSlot()
    for slot = INV_FIRST, INV_LAST do
        if IsInventoryItemLocked(slot) then
            return slot
        end
    end
end

-- Picking an item up locks the bag slot it came from, so a locked slot holding the cursor's item means the bags.
local function fromBags(itemID)
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.isLocked and info.itemID == itemID then
                return true
            end
        end
    end
    return false
end

local function bankSpace()
    local list = {}
    for _, bag in ipairs(ns.bankBags()) do
        local _, fam = C_Container.GetContainerNumFreeSlots(bag)
        list[#list + 1] = {
            bag = bag,
            family = fam or 0,
            free = C_Container.GetContainerFreeSlots(bag) or {},
            reagent = Enum and Enum.BagIndex and bag == Enum.BagIndex.Reagentbank or false,
        }
    end
    return list
end

-- Picking an item up locks its slot, so a locked bank slot holding the cursor's item means the bank.
local function fromBank(itemID)
    for _, bag in ipairs(ns.bankBags()) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.isLocked and info.itemID == itemID then
                return true
            end
        end
    end
    return false
end

-- One "Drop here" box per window: it puts what the cursor holds in that window's first free slot.
local function dropBox(w, space, where, target)
    local box
    local function put()
        local kind, itemID = GetCursorInfo()
        if kind ~= "item" then
            return
        end
        if target then
            return target()
        end
        local family = C_Item.GetItemFamily and C_Item.GetItemFamily(itemID) or 0
        local bag, slot = BagLogic.splitTarget(nil, family, space(), ns.isReagent(itemID))
        if bag then
            C_Container.PickupContainerItem(bag, slot)
        end
    end
    local function build()
        if box then
            return box
        end
        box = CreateFrame("Button", nil, UIParent)
        box:SetSize(220, 56)
        box:SetFrameStrata("DIALOG")
        box:RegisterForClicks("LeftButtonUp")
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
        box:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine("Drop here")
            GameTooltip:AddLine(
                "Puts what you hold in your first free " .. (where == "bags" and "bag" or where) .. " slot.",
                1,
                1,
                1,
                true
            )
            GameTooltip:Show()
        end)
        box:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        box:Hide()
        w.dropWin = box
        return box
    end
    -- Pinned to its window: right-click would drop what the cursor holds, so it cannot be dragged away.
    local function anchor(b)
        b:ClearAllPoints()
        b:SetPoint("BOTTOMRIGHT", w.frame, "BOTTOMRIGHT", -40, 60)
    end
    return function(show)
        local b = build()
        if show and not b:IsShown() then
            anchor(b)
        end
        b:SetShown(show and true or false)
    end
end

local bagsBox = dropBox(bags, ns.bagSpace, "bags")
local bankBox = dropBox(ns.bank, bankSpace, "bank")
local guildBox = dropBox(ns.guild, nil, "guild bank", function()
    local t, slot = ns.guildDropTarget()
    if t then
        ns.guildPut(t, slot)
    end
end)

function ns.updateDrop()
    local kind, itemID = GetCursorInfo()
    local held = kind == "item" and itemID
    local open = bags.frame and bags.frame:IsShown()
    local bankOpen = ns.where() == "bank" and not ns.bank.offline and ns.bank.frame and ns.bank.frame:IsShown()
    local holding = open and not bags.offline and held and not fromBags(itemID)
    local from = holding and lockedGearSlot() or nil
    bagsBox(holding)
    bankBox(bankOpen and held and not fromBank(itemID))
    local guildOpen = ns.guildOpen and ns.guild.frame and ns.guild.frame:IsShown()
    guildBox(guildOpen and held and not ns.guildHeld(itemID))
    if from ~= dropFrom then
        dropFrom = from
        if open then
            ns.updateBags()
        end
    end
end

local watch = CreateFrame("Frame")
watch:RegisterEvent("CURSOR_CHANGED")
watch:RegisterEvent("ITEM_LOCK_CHANGED")
watch:SetScript("OnEvent", function()
    ns.updateDrop()
end)
