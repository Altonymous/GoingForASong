local _, ns = ...
local bags = ns.bags

local DISENCHANT = 13262

local function shown(f) return f ~= nil and f:IsShown() end

local function isProtected(itemID) return itemID and ns.db().ignore[itemID] ~= nil end

-- What a plain click on a protected item would do to it here, or nil.
local function threat()
    if shown(MerchantFrame) or shown(AuctionHouseFrame) or shown(AuctionFrame) then return "sold" end
    if shown(ScrappingMachineFrame) then return "scrapped" end
    if shown(TradeFrame) then return "traded" end
    if shown(SendMailFrame) then return "mailed" end
    if SpellIsTargeting and SpellIsTargeting() and C_Spell and C_Spell.IsCurrentSpell
        and C_Spell.IsCurrentSpell(DISENCHANT) then return "disenchanted" end
end

local function say(link, what, part)
    local whose = part and (part .. " of it are protected") or "is protected"
    print(("|cffffd100Going for a Song|r: %s %s: it is not %s."):format(link or "That item", whose, what))
end

-- how many of a partly protected row's item are held back, by guard
local partOf = setmetatable({}, { __mode = "k" })

-- A plain button of our own over the row's item button takes its clicks and drags while a click would lose the
-- item, so the game's secure button is never touched.
local function guardFor(r)
    if r.guard then return r.guard end
    local g = CreateFrame("Button", nil, r)
    g:SetFrameLevel((r:GetFrameLevel() or 1) + 20)
    g:RegisterForClicks("AnyUp")
    g:RegisterForDrag("LeftButton")
    -- the game sells a whole stack on right-click, so a partly protected item sells only what is above its amount
    local function sellsSome()
        local e = r.rec and r.rec.e
        if not (e and partOf[g] and shown(MerchantFrame)) then return nil end
        local whole = r.rec.stack and r.rec.parent or e
        return (whole.count or 1) > partOf[g] and whole or nil
    end
    g:SetScript("OnClick", function(_, button)
        local e = r.rec and r.rec.e
        if not e then return end
        local whole = sellsSome()
        if whole and button == "RightButton" then return ns.sellItem(whole) end
        say(e.link, threat() or "sold", partOf[g])
    end)
    g:SetScript("OnDragStart", function()
        local e = r.rec and r.rec.e
        if e then say(e.link, threat() or "sold", partOf[g]) end
    end)
    -- the guard hides the game's sell cursor, so it is shown again where a right-click still sells some
    g:SetScript("OnEnter", function()
        r:GetScript("OnEnter")(r)
        local e = sellsSome() and r.rec.e
        if e and e.bag and e.slot and ShowContainerSellCursor then ShowContainerSellCursor(e.bag, e.slot) end
    end)
    g:SetScript("OnLeave", function()
        GameTooltip:Hide()
        if ResetCursor then ResetCursor() end
    end)
    g:Hide()
    if ns.claimRowFrame then ns.claimRowFrame(g, r) end
    r.guard = g
    return g
end

-- part: how many of a partly protected item are held back; the whole item is guarded then too
function ns.placeGuard(r, x, protected, part)
    if not (protected or part) or not threat() then
        if r.guard then r.guard:Hide() end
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
    if bags.frame and bags.frame:IsShown() then ns.updateBags() end
end

-- Blizzard's delete dialog hides itself once the cursor is empty.
local function onDelete()
    local kind, itemID, link = GetCursorInfo()
    if kind ~= "item" or not isProtected(itemID) then return end
    ClearCursor()
    say(link, "destroyed")
end

-- The game's Sell All Junk button sells every grey on the server and cannot be stopped without taint, so the
-- protected greys it is about to sell are named first.
local function onSellAllJunk()
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.quality == 0 and isProtected(info.itemID) then
                print(("|cffffd100Going for a Song|r: Sell All Junk sells %s even though it is protected."):format(info.hyperlink or "a grey"))
            end
        end
    end
end

local watch = CreateFrame("Frame")
for _, ev in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "TRADE_SHOW",
    "TRADE_CLOSED", "MAIL_SHOW", "MAIL_CLOSED", "CURRENT_SPELL_CAST_CHANGED", "DELETE_ITEM_CONFIRM" }) do
    pcall(watch.RegisterEvent, watch, ev)
end
watch:SetScript("OnEvent", function(_, event)
    if event == "DELETE_ITEM_CONFIRM" then return onDelete() end
    -- the windows show a moment after their events
    C_Timer.After(0, redraw)
end)
if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("MerchantFrame.SellAllJunkButtonClicked", onSellAllJunk, watch)
end
if MailFrameTab_OnClick then hooksecurefunc("MailFrameTab_OnClick", function() C_Timer.After(0, redraw) end) end

ns.protectThreat = threat
