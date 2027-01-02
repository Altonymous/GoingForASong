local _, ns = ...
local bags = ns.bags
local Logic = ns.Logic

local DISENCHANT = 13262

local function shown(f)
    return f ~= nil and f:IsShown()
end

local function isProtected(itemID)
    return itemID and ns.db().ignore[itemID] ~= nil
end

-- What a plain click on a protected item would do to it here, or nil.
local function threat()
    local where = ns.where()
    if where == "vendor" or where == "auction" then
        return "sold"
    end
    if shown(ScrappingMachineFrame) then
        return "scrapped"
    end
    if shown(TradeFrame) then
        return "traded"
    end
    if SignedSealedDelivered.API.IsSendShown() then
        return "mailed"
    end
    if
        SpellIsTargeting
        and SpellIsTargeting()
        and C_Spell
        and C_Spell.IsCurrentSpell
        and C_Spell.IsCurrentSpell(DISENCHANT)
    then
        return "disenchanted"
    end
end

-- how many of a partly protected row's item are held back, by guard
local partOf = setmetatable({}, { __mode = "k" })

-- A right-click at Send Mail attaches what is above the protected amount at once, and asks before it takes protected ones.
local function mailProtected(r, g)
    local e = r.rec.e
    -- the drawn row can be behind the bags (part of it already went into this mail), so the bags are read again
    ns.scan()
    local whole = ns.stackedRow(e)
    local held, keep = whole.count, partOf[g]
    if held == 0 then
        return
    end
    if keep and held > keep then
        return ns.attachToMail(whole, held - keep)
    end
    ns.confirmProtected(e, "mail", { protected = not keep, partProtect = keep, held = held }, function(remove)
        if remove then
            Logic.setKeep(ns.db(), e.itemID, 0)
            Logic.setIgnored(ns.db(), e.itemID, false)
        end
        ns.attachToMail(whole, held, true)
    end)
end

-- A plain button of our own over the row's item button takes its clicks and drags while a click would lose the
-- item, so the game's secure button is never touched.
local function guardFor(r)
    if r.guard then
        return r.guard
    end
    local g = CreateFrame("Button", nil, r)
    g:SetFrameLevel((r:GetFrameLevel() or 1) + 20)
    g:RegisterForClicks("AnyUp")
    g:RegisterForDrag("LeftButton")
    -- the game sells a whole stack on right-click, so a partly protected item sells only what is above its amount
    local function sellsSome()
        local e = r.rec and r.rec.e
        if not (e and partOf[g] and ns.where() == "vendor") then
            return nil
        end
        local whole = r.rec.stack and r.rec.parent or e
        return (whole.count or 1) > partOf[g] and whole or nil
    end
    g:SetScript("OnClick", function(_, button)
        local e = r.rec and r.rec.e
        if not e then
            return
        end
        local whole = sellsSome()
        if whole and button == "RightButton" then
            return ns.sellItem(whole)
        end
        if button == "RightButton" and threat() == "mailed" and ns.attachToMail then
            return mailProtected(r, g)
        end
        -- a right-click that would sell or post asks first, the same as the row's Vendor or Auction button
        local act = ({ vendor = "vendor", auction = "auction" })[ns.where()]
        if act and button == "RightButton" and ns.onProtectedClick then
            return ns.onProtectedClick(r, act)
        end
        ns.alert("Protected")
    end)
    g:SetScript("OnDragStart", function()
        local e = r.rec and r.rec.e
        if e then
            ns.alert("Protected")
        end
    end)
    -- the guard hides the game's sell cursor, so it is shown again where a right-click still sells some
    g:SetScript("OnEnter", function()
        r:GetScript("OnEnter")(r)
        local e = sellsSome() and r.rec.e
        if e and e.bag and e.slot and ShowContainerSellCursor then
            ShowContainerSellCursor(e.bag, e.slot)
        end
    end)
    g:SetScript("OnLeave", function()
        GameTooltip:Hide()
        if ResetCursor then
            ResetCursor()
        end
    end)
    g:Hide()
    if ns.claimRowFrame then
        ns.claimRowFrame(g, r)
    end
    r.guard = g
    return g
end

-- part: how many of a partly protected item are held back; the whole item is guarded then too
function ns.placeGuard(r, x, protected, part)
    if not (protected or part) or not threat() then
        if r.guard then
            r.guard:Hide()
        end
        return
    end
    local g = guardFor(r)
    partOf[g] = not protected and part or nil
    g:ClearAllPoints()
    g:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
    g:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT", x, 0)
    g:Show()
end

local function redraw()
    if bags.frame and bags.frame:IsShown() then
        ns.updateBags()
    end
end

-- Blizzard's delete dialog hides itself once the cursor is empty.
local function onDelete()
    local kind, itemID, link = GetCursorInfo()
    if kind ~= "item" or not isProtected(itemID) then
        return
    end
    ClearCursor()
    ns.alert("Protected")
end

-- a grey protected only by an amount counts too: Sell All Junk sells the whole stack, kept ones and all
local function protectedGreys()
    local links, named = {}, {}
    local keep = ns.db().keep or {}
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and info.quality == 0 and info.itemID
            if id and isProtected(id) then
                links[#links + 1] = info.hyperlink or "a grey"
            elseif id and (keep[id] or 0) > 0 and not named[id] then
                named[id] = true
                links[#links + 1] = (info.hyperlink or "a grey") .. " (Keep: " .. keep[id] .. ")"
            end
        end
    end
    return links
end

-- The game's Sell All Junk sells every grey on the server and cannot be stopped once clicked, so while a protected
-- grey is in the bags its button is greyed out; Going for a Song's own Sell All Junk still sells the rest. The game
-- turns the button back on whenever it redraws the merchant, so it is turned off again after each.
local junkHeld = {}
local junkHooked = false

local function junkButton()
    return _G.MerchantSellAllJunkButton
end

local function holdJunkButton()
    local b = junkButton()
    if not b then
        return
    end
    junkHeld = ns.where() == "vendor" and protectedGreys() or {}
    if #junkHeld > 0 then
        b:Disable()
    elseif ns.where() == "vendor" then
        b:Enable()
    end
end

local function hookJunkButton()
    local b = junkButton()
    if junkHooked or not (b and b.HookScript) then
        return
    end
    junkHooked = true
    -- a disabled button sends no OnEnter unless asked, and the tooltip is there to say why it is disabled
    if b.SetMotionScriptsWhileDisabled then
        b:SetMotionScriptsWhileDisabled(true)
    end
    hooksecurefunc(b, "Enable", function(self)
        if #junkHeld > 0 then
            self:Disable()
        end
    end)
    hooksecurefunc(b, "SetEnabled", function(self, on)
        if on and #junkHeld > 0 then
            self:Disable()
        end
    end)
    b:HookScript("OnEnter", function(self)
        if #junkHeld == 0 then
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Protected in Going for a Song", 1, 0.82, 0)
        for _, link in ipairs(junkHeld) do
            GameTooltip:AddLine(link)
        end
        GameTooltip:AddLine(
            "Sell All Junk would sell these too. Going for a Song's own Sell All Junk sells the rest.",
            1,
            1,
            1,
            true
        )
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

ns.holdJunkButton = holdJunkButton

-- Reached only if the button was pressed anyway; the protected greys it sells are named.
local function onSellAllJunk()
    for _, link in ipairs(protectedGreys()) do
        ns.alert(("Sell All Junk sells %s even though it is protected."):format(link))
    end
end

local watch = CreateFrame("Frame")
for _, ev in ipairs({
    "MERCHANT_SHOW",
    "MERCHANT_CLOSED",
    "AUCTION_HOUSE_SHOW",
    "AUCTION_HOUSE_CLOSED",
    "TRADE_SHOW",
    "TRADE_CLOSED",
    "MAIL_SHOW",
    "MAIL_CLOSED",
    "CURRENT_SPELL_CAST_CHANGED",
    "DELETE_ITEM_CONFIRM",
    "BAG_UPDATE_DELAYED",
}) do
    pcall(watch.RegisterEvent, watch, ev)
end
-- the Send tab can open without any event, so the guards follow its window
local sendHooked = false
local function hookSend()
    if sendHooked or not (SendMailFrame and SendMailFrame.HookScript) then
        return
    end
    sendHooked = true
    SendMailFrame:HookScript("OnShow", function()
        C_Timer.After(0, redraw)
    end)
    SendMailFrame:HookScript("OnHide", function()
        C_Timer.After(0, redraw)
    end)
end

watch:SetScript("OnEvent", function(_, event)
    if event == "DELETE_ITEM_CONFIRM" then
        return onDelete()
    end
    if event == "MERCHANT_SHOW" then
        hookJunkButton()
    end
    if event == "BAG_UPDATE_DELAYED" then
        return holdJunkButton()
    end
    if event == "MERCHANT_SHOW" then
        C_Timer.After(0, holdJunkButton)
    end
    if event == "MAIL_SHOW" then
        hookSend()
    end
    -- the windows show a moment after their events
    C_Timer.After(0, redraw)
end)
if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("MerchantFrame.SellAllJunkButtonClicked", onSellAllJunk, watch)
end
if MailFrameTab_OnClick then
    hooksecurefunc("MailFrameTab_OnClick", function()
        C_Timer.After(0, redraw)
    end)
end

ns.protectThreat = threat

local VERB = { auction = "Auction", vendor = "Sell", mail = "Mail" }

local function confirmBox()
    if ns.protectConfirm then
        return ns.protectConfirm
    end
    local Skin = ns.Skin
    local f = CreateFrame("Frame", "GoingForASongProtectConfirm", UIParent)
    f:SetSize(320, 140)
    f:SetFrameStrata("DIALOG")
    f:SetPoint("CENTER", 0, 120)
    f:EnableMouse(true)
    local bg = Skin.tex(f, "BACKGROUND", "bg")
    bg:SetAllPoints()
    Skin.border(f)
    f.text = Skin.fs(f, 13, "text", "LEFT")
    f.text:SetPoint("TOPLEFT", 14, -14)
    f.text:SetWidth(292)
    f.check = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    f.check:SetSize(24, 24)
    f.check:SetPoint("TOPLEFT", f.text, "BOTTOMLEFT", -4, -10)
    Skin.widget("check", f.check)
    local lbl = Skin.fs(f, 12, "text", "LEFT")
    lbl:SetPoint("LEFT", f.check, "RIGHT", 4, 0)
    lbl:SetText("Remove Protection")
    f.no = Skin.button(f, "No", 70, 22)
    f.no:SetPoint("BOTTOMRIGHT", -12, 12)
    f.no:SetScript("OnClick", function()
        f:Hide()
    end)
    f.yes = Skin.button(f, "Yes", 70, 22)
    f.yes:SetPoint("RIGHT", f.no, "LEFT", -6, 0)
    f.yes:SetScript("OnClick", function()
        f:Hide()
        if f.onYes then
            f.onYes(f.check:GetChecked() and true or false)
        end
    end)
    f:SetScript("OnKeyDown", function(self, key)
        if key == "ESCAPE" then
            self:SetPropagateKeyboardInput(false)
            self:Hide()
        else
            self:SetPropagateKeyboardInput(true)
        end
    end)
    f:Hide()
    ns.protectConfirm = f
    return f
end

-- Asks before an action reaches protected ones; onYes(removeProtection) runs on Yes.
function ns.confirmProtected(e, act, ctx, onYes)
    local f = confirmBox()
    local held = ctx.held or e.count or 1
    local how = ctx.protected and "all of these items" or (math.min(ctx.partProtect or held, held) .. " of these items")
    f.text:SetText(
        ("%s\n\nYou have protected %s.\nAre you sure you would like to %s the protected ones?"):format(
            e.link or e.name or "This item",
            how,
            VERB[act] or act
        )
    )
    f.check:SetChecked(false)
    f.onYes = onYes
    f:SetHeight(f.text:GetStringHeight() + 90)
    f:Show()
end
