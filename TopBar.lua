local _, ns = ...
local Logic, Skin = ns.Logic, ns.Skin
local bags = ns.bags

local ICON = 22
local EUI_MEDIA = "Interface\\AddOns\\EllesmereUIBags\\Media\\"
local KEYRING = Enum and Enum.BagIndex and Enum.BagIndex.Keyring

local function state() return ns.db().bags end

-- Its art stays on disk when EllesmereUI Bags is turned off, so being installed is enough.
local function euiBags()
    if not (C_AddOns and C_AddOns.GetAddOnInfo) then return false end
    local ok, name = pcall(C_AddOns.GetAddOnInfo, "EllesmereUIBags")
    return ok and name ~= nil
end

local function tip(owner, text, sub)
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(text)
    if sub then GameTooltip:AddLine(sub, 1, 1, 1, true) end
    GameTooltip:Show()
end

local function iconButton(parent, art, label, onClick, sub)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(ICON, ICON)
    -- a mode that is on wears the bag buttons' gold rim
    b.on = b:CreateTexture(nil, "OVERLAY")
    b.on:SetPoint("TOPLEFT", -3, 3)
    b.on:SetPoint("BOTTOMRIGHT", 3, -3)
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("bag-border") then b.on:SetAtlas("bag-border")
    else b.on:SetColorTexture(1, 0.82, 0, 0.25) end
    b.on:Hide()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    if art.atlas then b.icon:SetAtlas(art.atlas) else b.icon:SetTexture(art.file) end
    if art.crop then b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    b.icon:SetAlpha(0.9)
    b.label, b.sub = label, sub
    b:SetScript("OnEnter", function(self)
        self.icon:SetAlpha(1)
        tip(self, self.label, type(self.sub) == "function" and self.sub() or self.sub)
    end)
    b:SetScript("OnLeave", function(self)
        self.icon:SetAlpha(0.9)
        GameTooltip:Hide()
    end)
    b:SetScript("OnClick", onClick)
    return b
end

function ns.keyringShown()
    return KEYRING and state().keyring and true or false
end

function ns.keyringBag() return KEYRING end

local function hasKeyring()
    return KEYRING and (C_Container.GetContainerNumSlots(KEYRING) or 0) > 0
end

-- Bag bar: the backpack and the equipped bags. Dropping a bag on a slot equips or swaps it, any other item goes
-- into that bag, and a bag can be dragged out of its slot, as on the game's own bag bar.
local function bagSlot(bar, i)
    local b = CreateFrame("Button", nil, bar)
    b:SetSize(30, 30)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b.edge = b:CreateTexture(nil, "BORDER")
    b.edge:SetAllPoints()
    b.edge:SetColorTexture(0.25, 0.25, 0.25, 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.count:SetPoint("BOTTOMRIGHT", -2, 2)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.15)
    local function put(self)
        if InCombatLockdown() or not CursorHasItem() then return end
        if self.bag == 0 then return PutInBackpack() end
        PutItemInBag(C_Container.ContainerIDToInventoryID(self.bag))
    end
    b:SetScript("OnReceiveDrag", put)
    b:SetScript("OnClick", put)
    b:SetScript("OnDragStart", function(self)
        if InCombatLockdown() or self.bag == 0 then return end
        PickupBagFromSlot(C_Container.ContainerIDToInventoryID(self.bag))
    end)
    b:SetScript("OnEnter", function(self)
        local name = "Backpack"
        if self.bag ~= 0 then
            local link = GetInventoryItemLink("player", C_Container.ContainerIDToInventoryID(self.bag))
            name = link and C_Item.GetItemInfo(link) or ("Bag " .. self.bag)
        end
        local total = C_Container.GetContainerNumSlots(self.bag) or 0
        local free = C_Container.GetContainerNumFreeSlots(self.bag) or 0
        tip(self, name, total > 0 and ((total - free) .. " of " .. total .. " slots used") or "Empty bag slot")
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetPoint("LEFT", bar, "LEFT", 6 + (i - 1) * 34, 0)
    return b
end

local function paintBagBar(bar)
    local first, last = ns.bagRange()
    for i, b in ipairs(bar.slots) do
        local bag = first + i - 1
        b.bag = bag
        b:SetShown(bag <= last)
        if bag == 0 then
            b.icon:SetTexture("Interface\\Buttons\\Button-Backpack-Up")
        else
            b.icon:SetTexture(GetInventoryItemTexture("player", C_Container.ContainerIDToInventoryID(bag))
                or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag")
        end
        local total = C_Container.GetContainerNumSlots(bag) or 0
        b.count:SetText(total > 0 and (C_Container.GetContainerNumFreeSlots(bag) or 0) or "")
    end
    bar:SetWidth(12 + (last - first + 1) * 34 - 4)
end

local function buildBagBar(anchor)
    local bar = CreateFrame("Frame", nil, bags.frame)
    bar:SetHeight(42)
    -- Above the window, on its top edge and lined up with the Bags icon, as EllesmereUI hangs its bag popup.
    local function place(self)
        local f = bags.frame
        self:ClearAllPoints()
        self:SetPoint("BOTTOMRIGHT", f, "TOPLEFT", (anchor:GetRight() or 0) - (f:GetLeft() or 0), 2)
    end
    bar:SetFrameLevel((bags.frame:GetFrameLevel() or 1) + 30)
    bar.bg = Skin.tex(bar, "BACKGROUND", "bg")
    bar.bg:SetAllPoints()
    Skin.border(bar)
    bar.slots = {}
    local first, last = ns.bagRange()
    for i = 1, last - first + 1 do bar.slots[i] = bagSlot(bar, i) end
    bar:RegisterEvent("BAG_UPDATE_DELAYED")
    bar:RegisterEvent("PLAYERBANKSLOTS_CHANGED")
    bar:SetScript("OnEvent", function(self) if self:IsShown() then paintBagBar(self) end end)
    bar:SetScript("OnShow", function(self)
        place(self)
        paintBagBar(self)
    end)
    bar:Hide()
    return bar
end

-- Junk mode: while on, clicking a row's item adds it to the Auto-Sell List or takes it off, instead of the
-- game's click. A plain frame over each row catches the click, so the secure item button never sees it.
function ns.junkMode() return bags.junk and true or false end

function ns.junkClick(row)
    local e = row.rec and row.rec.e
    if not e then return end
    Logic.cycleQueue(ns.db(), e.itemID, "vendor", "RightButton", e)
    ns.updateBags()
end

local function setJunk(on)
    bags.junk = on or nil
    bags.junkBtn.on:SetShown(on and true or false)
    ns.updateBags()
end

-- The game's own keyring glyph under the gold rim of the bag buttons, as EllesmereUI draws it, so it sits with
-- the round Bags, Sort and Junk art.
local function keyArt(b)
    b.icon:ClearAllPoints()
    b.icon:SetSize(ICON - 5, ICON - 5)
    b.icon:SetPoint("CENTER")
    b.icon:SetTexCoord(0, 1, 0, 1)
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("bag-border") then
        b.rim = b:CreateTexture(nil, "OVERLAY")
        b.rim:SetAllPoints()
        b.rim:SetAtlas("bag-border")
    end
    local src = _G.KeyRingButtonIconTexture
    if not (src and src.GetTexture and src:GetTexture()) then
        local kb = _G.KeyRingButton
        src = kb and kb.GetNormalTexture and kb:GetNormalTexture()
    end
    local atlas = src and src.GetAtlas and src:GetAtlas()
    if atlas then
        b.icon:SetAtlas(atlas)
    elseif src and src:GetTexture() then
        b.icon:SetTexture(src:GetTexture())
        b.icon:SetTexCoord(src:GetTexCoord())
    else
        b.icon:SetTexture("Interface\\Buttons\\UI-Button-KeyRing")
        b.icon:SetTexCoord(0, 0.5625, 0, 0.609375)
    end
end

function ns.buildTopBar(top, search)
    local right = search
    local function place(b)
        b:SetPoint("RIGHT", right, "LEFT", -10, 0)
        right = b
    end
    local eui = euiBags()

    local sort = iconButton(top, eui and { file = EUI_MEDIA .. "clean-up.png" } or { file = "Interface\\Icons\\INV_Pet_Broom", crop = true },
        "Sort Items", function()
            if InCombatLockdown() or not C_Container.SortBags then return end
            C_Container.SortBags()
        end, "Asks the game to sort your bags. Not in combat.")
    bags.sortBtn = sort
    place(sort)

    if hasKeyring() then
        local key = iconButton(top, { file = "Interface\\Buttons\\UI-Button-KeyRing" }, "Keyring", function(self)
            state().keyring = not state().keyring or nil
            ns.updateBags()
        end, function() return ns.keyringShown() and "Your keys are in the list" or "Click to list your keys" end)
        keyArt(key)
        bags.keyBtn = key
        place(key)
    end

    local junk = iconButton(top, eui and { file = EUI_MEDIA .. "gold.png" } or { file = "Interface\\Icons\\INV_Misc_Coin_02", crop = true },
        "Junk", function() setJunk(not bags.junk) end,
        function() return bags.junk and "Click items to add them to the Auto-Sell List or take them off. Click here when done."
            or "Click, then click items to mark them as junk." end)
    bags.junkBtn = junk
    place(junk)


    local bagBtn = iconButton(top, { atlas = "bag-main" }, "Bags", nil, "Shows or hides your bags, to swap them.")
    local bar = buildBagBar(bagBtn)
    bagBtn:SetScript("OnClick", function(self)
        bar:SetShown(not bar:IsShown())
    end)
    bags.bagBtn, bags.bagBar = bagBtn, bar
    place(bagBtn)

    local watch = CreateFrame("Frame", nil, top)
    watch:RegisterEvent("PLAYER_REGEN_DISABLED")
    watch:RegisterEvent("PLAYER_REGEN_ENABLED")
    watch:SetScript("OnEvent", function(_, event)
        local fight = event == "PLAYER_REGEN_DISABLED"
        sort:EnableMouse(not fight)
        sort.icon:SetAlpha(fight and 0.2 or 0.9)
    end)

    return right
end
