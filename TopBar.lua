local _, ns = ...
local Logic, Skin = ns.Logic, ns.Skin
local bags = ns.bags

local ICON = 30
local KEYRING = Enum and Enum.BagIndex and Enum.BagIndex.Keyring

local function state() return ns.db().bags end

local function tip(owner, text, sub)
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(text)
    if sub then GameTooltip:AddLine(sub, 1, 1, 1, true) end
    GameTooltip:Show()
end

local function iconButton(parent, icon, label, onClick, sub)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(ICON, ICON)
    b.edge = b:CreateTexture(nil, "BORDER")
    b.edge:SetAllPoints()
    b.edge:SetColorTexture(0.25, 0.25, 0.25, 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexture(type(icon) == "number" and icon or ("Interface\\Icons\\" .. icon))
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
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

local function say(msg) ns.alert("Going for a Song: " .. msg) end

function ns.sortBags()
    if InCombatLockdown() then return say("bags cannot be sorted in combat.") end
    if not (C_Container and C_Container.SortBags) then return say("this client has no bag sort.") end
    if GetCursorInfo and GetCursorInfo() then return say("put down the item on your cursor first.") end
    C_Container.SortBags()
end

ns.iconButton = iconButton

-- Buttons that cannot act on what the window shows stay in place, greyed, so the bar does not jump about.
function ns.restButton(b, off)
    b:EnableMouse(not off)
    b:SetAlpha(off and 0.35 or 1)
    if type(b.icon) == "table" then b.icon:SetDesaturated(off) end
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

local HEARTHSTONE = 6948

function ns.hearthID() return HEARTHSTONE end

local function hasHearth()
    local count = C_Item.GetItemCount and C_Item.GetItemCount(HEARTHSTONE) or (GetItemCount and GetItemCount(HEARTHSTONE))
    return (count or 0) > 0
end

-- Using an item takes a secure button, and a secure child would stop the window opening in combat, so this one
-- hangs off UIParent over a spot in the top bar. Being pinned to the spot locks the window in combat too, so it
-- is unpinned as well as hidden just before combat (the game will not hearth then anyway) and pinned back after.
local function makeHearth(top, spot)
    local b = CreateFrame("Button", "GoingForASongHearth", UIParent, "SecureActionButtonTemplate")
    b:SetAllPoints(spot)
    -- the window is top-level and rises over anything in its own strata when clicked, so this sits one above
    b:SetFrameStrata("DIALOG")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "item")
    b:SetAttribute("item", "item:" .. HEARTHSTONE)
    b.edge = b:CreateTexture(nil, "BORDER")
    b.edge:SetAllPoints()
    b.edge:SetColorTexture(0.25, 0.25, 0.25, 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexture(C_Item.GetItemIconByID and C_Item.GetItemIconByID(HEARTHSTONE) or 134414)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cd:SetAllPoints(b.icon)
    -- the game sizes its countdown for 36 px action buttons, which spills off this 30 px icon
    local count = b.cd.GetCountdownFontString and b.cd:GetCountdownFontString()
    if count then count:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE") end
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.15)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetItemByID(HEARTHSTONE)
        local home = GetBindLocation and GetBindLocation()
        if home then GameTooltip:AddLine("Click to go home to " .. home, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide()
    bags.hearthBtn = b

    -- a plain stand-in on the window's own spot, so the button does not vanish in combat; not secure, so it
    -- cannot lock the window
    local ghost = CreateFrame("Frame", nil, spot)
    ghost:SetAllPoints(spot)
    ghost:SetFrameLevel((spot:GetFrameLevel() or 1) + 5)
    local gEdge = ghost:CreateTexture(nil, "BORDER")
    gEdge:SetAllPoints()
    gEdge:SetColorTexture(0.25, 0.25, 0.25, 1)
    local gIcon = ghost:CreateTexture(nil, "ARTWORK")
    gIcon:SetPoint("TOPLEFT", 1, -1)
    gIcon:SetPoint("BOTTOMRIGHT", -1, 1)
    gIcon:SetTexture(b.icon:GetTexture())
    gIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    gIcon:SetDesaturated(true)
    gIcon:SetVertexColor(0.15, 0.15, 0.15)
    local swords = ghost:CreateTexture(nil, "OVERLAY")
    swords:SetSize(28, 28)
    swords:SetPoint("CENTER")
    swords:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
    swords:SetTexCoord(0.5, 1, 0, 0.5)
    -- drawn twice, the copy added on top, as the game's icon alone is too faint over the dimmed stone
    local glow = ghost:CreateTexture(nil, "OVERLAY", nil, 1)
    glow:SetAllPoints(swords)
    glow:SetTexture(swords:GetTexture())
    glow:SetTexCoord(0.5, 1, 0, 0.5)
    glow:SetBlendMode("ADD")
    ghost:EnableMouse(true)
    ghost:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Hearthstone: not in combat", 1, 0.82, 0)
        GameTooltip:Show()
    end)
    ghost:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ghost:Hide()
    bags.hearthGhost = ghost

    local function cooldown()
        local get = C_Container.GetItemCooldown or GetItemCooldown
        if not get then return end
        local start, dur = get(HEARTHSTONE)
        if start and dur and dur > 0 then b.cd:SetCooldown(start, dur) else b.cd:Clear() end
    end
    local function sync()
        if InCombatLockdown() then return end
        b:SetShown(bags.frame and bags.frame:IsShown() and hasHearth() or false)
        cooldown()
    end
    ns.syncHearth = sync
    top:HookScript("OnShow", sync)
    top:HookScript("OnHide", sync)
    local w = CreateFrame("Frame")
    for _, ev in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "BAG_UPDATE_DELAYED", "BAG_UPDATE_COOLDOWN" }) do
        w:RegisterEvent(ev)
    end
    w:SetScript("OnEvent", function(_, event)
        -- fires just before the lockdown, the last moment the button may be hidden or moved
        if event == "PLAYER_REGEN_DISABLED" then
            b:Hide()
            b:ClearAllPoints()
            ghost:SetShown(hasHearth())
            return
        end
        if event == "BAG_UPDATE_COOLDOWN" then return cooldown() end
        if event == "PLAYER_REGEN_ENABLED" then
            b:SetAllPoints(spot)
            ghost:Hide()
        end
        sync()
    end)
    sync()
end

-- built only once the character carries a Hearthstone, so one without never has a secure button by the window
function ns.buildHearth(top, spot)
    local function try()
        if bags.hearthBtn or InCombatLockdown() or not hasHearth() then return end
        makeHearth(top, spot)
    end
    local w = CreateFrame("Frame")
    w:RegisterEvent("BAG_UPDATE_DELAYED")
    w:RegisterEvent("PLAYER_REGEN_ENABLED")
    w:SetScript("OnEvent", function(self)
        try()
        if bags.hearthBtn then self:UnregisterAllEvents() end
    end)
    try()
    if bags.hearthBtn then w:UnregisterAllEvents() end
end

function ns.buildTopBar(top, search)
    local right = search
    local function place(b)
        b:SetPoint("RIGHT", right, "LEFT", -10, 0)
        right = b
    end

    local sort = iconButton(top, "INV_Pet_Broom", "Sort Items", ns.sortBags,
        "Asks the game to sort your bags and fill partial stacks. Not in combat.")
    bags.sortBtn = sort
    place(sort)

    if hasKeyring() then
        local key = iconButton(top, "INV_Misc_Key_13", "Keyring", function(self)
            state().keyring = not state().keyring or nil
            ns.updateBags()
        end, function() return ns.keyringShown() and "Your keys are in the list" or "Click to list your keys" end)
        bags.keyBtn = key
        place(key)
    end

    local bagBtn = iconButton(top, "INV_Misc_Bag_08", "Bags", nil, "Shows or hides your bags, to swap them.")
    local bar = buildBagBar(bagBtn)
    bagBtn:SetScript("OnClick", function(self)
        bar:SetShown(not bar:IsShown())
    end)
    bags.bagBtn, bags.bagBar = bagBtn, bar
    place(bagBtn)

    -- the icons right of this act on the bags; those left of it go somewhere else
    -- a frame, not a bare texture: the Hearthstone is a protected button anchored along this chain, and
    -- protected frames cannot hang off a region
    local function divider()
        local d = CreateFrame("Frame", nil, top)
        d:SetSize(1, ICON)
        d.line = d:CreateTexture(nil, "ARTWORK")
        d.line:SetAllPoints()
        d.line:SetColorTexture(1, 1, 1, 0.2)
        place(d)
        return d
    end
    bags.topDivider = divider()

    ns.buildSwitch(top, bags, "bags", place)

    local beforeGuild = right
    -- achievement_guildperk_bountifulbags, by file ID
    local guildBtn = iconButton(top, 413571, "Guild Bank", function()
        if not ns.guildOpen and IsInGuild and IsInGuild() then ns.guild.toggle() end
    end, function()
        if not (IsInGuild and IsInGuild()) then return "You are not in a guild." end
        return ns.guildOpen and "Your guild bank is open." or "Shows what your guild bank held at your last visit."
    end)
    local function paintGuild()
        local off = ns.guildOpen or not (IsInGuild and IsInGuild())
        guildBtn.icon:SetDesaturated(off and true or false)
        guildBtn.icon:SetAlpha(off and 0.35 or 0.9)
    end
    guildBtn:HookScript("OnEnter", paintGuild)
    guildBtn:HookScript("OnLeave", paintGuild)
    for _, ev in ipairs({ "PLAYER_GUILD_UPDATE", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
        "GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED" }) do
        guildBtn:RegisterEvent(ev)
    end
    -- the guild bank's own handler sets ns.guildOpen on the same events, so the paint waits a frame for it
    guildBtn:SetScript("OnEvent", function() C_Timer.After(0, paintGuild) end)
    paintGuild()
    bags.guildBtn, bags.paintGuild = guildBtn, paintGuild
    place(guildBtn)

    -- achievement_guildperk_mobilebanking, by file ID like the Bank action
    -- At the banker the bank window is the visit itself: closing it would end it, so the icon rests.
    local bankBtn = iconButton(top, 413587, "Bank", function() if not (ns.where() == "bank") then ns.bank.toggle() end end,
        function()
            return (ns.where() == "bank") and "Your bank is open." or "Shows what your bank held at your last visit."
        end)
    local function paintBank(open)
        bankBtn.icon:SetDesaturated(open)
        if open then bankBtn.icon:SetAlpha(0.35) end
    end
    bankBtn:HookScript("OnEnter", function() paintBank((ns.where() == "bank") and true or false) end)
    bankBtn:HookScript("OnLeave", function() paintBank((ns.where() == "bank") and true or false) end)
    bankBtn:RegisterEvent("BANKFRAME_OPENED")
    bankBtn:RegisterEvent("BANKFRAME_CLOSED")
    bankBtn:SetScript("OnEvent", function(self, event)
        local open = event == "BANKFRAME_OPENED"
        paintBank(open)
        if not open then self.icon:SetAlpha(0.9) end
    end)
    paintBank((ns.where() == "bank") and true or false)
    bags.bankBtn = bankBtn
    place(bankBtn)
    bags.hearthDivider = divider()
    -- the new design reaches the bank and guild bank through the Activity panel, so their buttons leave the bar
    function bags.topBarNewDesign(on)
        guildBtn:SetShown(not on)
        bankBtn:SetShown(not on)
        bags.hearthDivider:ClearAllPoints()
        bags.hearthDivider:SetPoint("RIGHT", on and beforeGuild or bankBtn, "LEFT", -10, 0)
    end

    local spot = CreateFrame("Frame", nil, top)
    spot:SetSize(ICON, ICON)
    place(spot)
    ns.buildHearth(top, spot)

    local cog = iconButton(top, "INV_Misc_Gear_01", "Settings", function() ns.toggleSettings() end,
        "Shows or hides the settings beside the window.")
    bags.settingsBtn = cog
    place(cog)

    local watch = CreateFrame("Frame", nil, top)
    watch:RegisterEvent("PLAYER_REGEN_DISABLED")
    watch:RegisterEvent("PLAYER_REGEN_ENABLED")
    watch:SetScript("OnEvent", function(_, event)
        local fight = event == "PLAYER_REGEN_DISABLED"
        sort:EnableMouse(not fight and not bags.offline)
        sort.icon:SetAlpha(fight and 0.2 or 0.9)
    end)

    return right
end
