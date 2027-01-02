local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local Logic, BagLogic, Skin = ns.Logic, ns.BagLogic, ns.Skin
local S = ns.BagShared
local rowOfButton = S.rowOfButton
local EUI_ARROW, ITEM_ICON = S.EUI_ARROW, S.ITEM_ICON

local SLOT_ART = {
    "NormalTexture",
    "IconBorder",
    "icon",
    "Count",
    "NewItemTexture",
    "BattlepayItemTexture",
    "flash",
    "searchOverlay",
    "ItemContextOverlay",
    "Cooldown",
}

local function hideSlotArt(btn)
    for _, key in ipairs(SLOT_ART) do
        if btn[key] then
            btn[key]:SetAlpha(0)
        end
    end
    if btn.newitemglowAnim then
        btn.newitemglowAnim:Stop()
    end
    local hl = btn:GetHighlightTexture()
    if hl then
        hl:SetAlpha(0)
    end
    local pushed = btn:GetPushedTexture()
    if pushed then
        pushed:SetTexture(nil)
        pushed:SetColorTexture(1, 1, 1, 0.04)
        pushed:ClearAllPoints()
        pushed:SetAllPoints(btn)
    end
end

local function hookSlotClicks(bags, btn, r)
    btn:HookScript("OnMouseUp", function(_, button)
        if button == "MiddleButton" then
            bags.onRowClick(r, button)
        end
    end)
    btn:HookScript("OnEnter", function()
        r:LockHighlight()
    end)
    btn:HookScript("OnLeave", function()
        r:UnlockHighlight()
    end)
    if bags.hasActs then
        btn:HookScript("PostClick", function(self)
            if ns.takeSplit and not Win.linkClick() then
                ns.takeSplit(self, r)
            end
        end)
    end
    btn:HookScript("PostClick", function()
        if not (Win.linkClick() and r.rec and r.rec.e) then
            return
        end
        if StackSplitFrame and StackSplitFrame:IsShown() then
            StackSplitFrame:Hide()
        end
        Win.linkToChat(r.rec.e.link)
    end)
end

function Win.addSlot(bags, r)
    if bags.isGuild or r.slot or InCombatLockdown() then
        return
    end
    local slot = CreateFrame("Frame", nil, r)
    local btn = CreateFrame("ItemButton", nil, slot, "ContainerFrameItemButtonTemplate")
    btn:SetAllPoints(slot)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    hideSlotArt(btn)
    slot.btn = btn
    rowOfButton[btn] = r
    hookSlotClicks(bags, btn, r)
    r.slot = slot
    if bags.clickDebug then
        Win.hookClicks(bags, btn)
    end
end

function Api.addSlots(bags)
    for _, r in ipairs(bags.rows or {}) do
        Win.addSlot(bags, r)
    end
end

local function rowTextures(r, i)
    r.bg = Skin.tex(r, "BACKGROUND", (i % 2 == 0) and "rowA" or "rowB")
    r.bg:SetAllPoints()
    r.hdr = Skin.tex(r, "BACKGROUND", "header")
    r.hdr:SetAllPoints()
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetAllPoints()
    r.hl:SetColorTexture(1, 1, 1, 0.06)
    r.fail = r:CreateTexture(nil, "BACKGROUND", nil, 1)
    r.fail:SetAllPoints()
    r.fail:SetColorTexture(0.17, 0.15, 0.06, 1)
    r.next = r:CreateTexture(nil, "BACKGROUND", nil, 2)
    r.next:SetAllPoints()
    r.next:SetColorTexture(0.165, 0.145, 0.043, 1)
    r.nextBar = r:CreateTexture(nil, "ARTWORK")
    r.nextBar:SetColorTexture(1, 0.82, 0, 1)
    r.nextBar:SetPoint("TOPLEFT")
    r.nextBar:SetPoint("BOTTOMLEFT")
    r.nextBar:SetWidth(3)
end

local function rowDrag(bags, r)
    r:RegisterForDrag("LeftButton")
    if bags.isGuild then
        r:SetScript("OnDragStart", function(self)
            bags.onRowClick(self, "LeftButton")
        end)
        r:SetScript("OnReceiveDrag", function(self)
            bags.onRowClick(self, "LeftButton")
        end)
        return
    end
    r:SetScript("OnDragStart", function(self)
        local e = self.rec and self.rec.pick and self.rec.e
        if e and not InCombatLockdown() then
            C_Container.PickupContainerItem(e.bag, e.slot)
        end
    end)
end

local function logTip(self, rec)
    if rec.mail then
        return ns.inboxTip(self, rec)
    end
    if rec.rule then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink("item:" .. rec.itemID)
        GameTooltip:AddLine(
            rec.rule == "protect" and "Click: stop protecting it" or "Click: take it off the Auto-Sell List",
            0.6,
            0.6,
            0.6
        )
        GameTooltip:Show()
        return
    end
    if not (rec.link or rec.itemID) then
        return
    end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(rec.link or ("item:" .. rec.itemID))
    if rec.tipLine then
        GameTooltip:AddLine(rec.tipLine, 1, 1, 1)
    end
    GameTooltip:Show()
end

local function rowTip(bags, self)
    local rec = self.rec
    if rec and rec.kind == "log" then
        return logTip(self, rec)
    end
    local e = rec and rec.e
    if not e then
        return
    end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if bags.offline then
        GameTooltip:SetHyperlink(e.link or ("item:" .. e.itemID))
    elseif bags.isGuild then
        GameTooltip:SetGuildBankItem(e.tab, e.slot)
    else
        GameTooltip:SetBagItem(e.bag, e.slot)
    end
    GameTooltip:Show()
end

function Win.makeRow(bags, i)
    local r = CreateFrame("Button", nil, bags.drawTarget and bags.drawTarget.list or bags.list)
    r.target = bags.drawTarget or false
    r:RegisterForClicks("AnyUp")
    r:EnableMouseWheel(true)
    rowTextures(r, i)
    r.icon = Win.iconBox(r, ITEM_ICON)
    r.name = Skin.fs(r, 14, "text", "LEFT")
    r.name:SetWordWrap(false)
    r.title = Skin.fs(r, 14, "accent", "LEFT")
    r.title:SetWordWrap(false)
    r.acts = {}
    if bags.hasActs then
        for n, a in ipairs(BagLogic.ACTIONS) do
            r.acts[n] = Win.actionButton(bags, r, a)
        end
    end
    r.cells = {}
    for c = 1, #bags.COLS do
        r.cells[c] = { main = Skin.fs(r, 12, "text", "RIGHT"), sub = Skin.fs(r, 10, "dim", "RIGHT") }
    end
    r:SetScript("OnClick", function(self, button)
        bags.onRowClick(self, button)
    end)
    rowDrag(bags, r)
    r:SetScript("OnEnter", function(self)
        rowTip(bags, self)
    end)
    r:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    r:SetScript("OnMouseWheel", function(self, delta)
        if self.target then
            self.target.scroll(-delta)
        else
            bags.scroll(-delta)
        end
    end)
    r.slot, r.guard, r.fold, r.hdrArrow = false, false, false, false
    rowOfButton[r] = r
    Win.addSlot(bags, r)
    return r
end

function Win.euiArrow()
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("EllesmereUI")
end

function Win.turnArrow(t, open)
    t:SetRotation(open and math.pi / 2 or math.pi)
end

function Win.chevron(btn, size, tip)
    btn.arrow, btn.text = false, false
    if Win.euiArrow() then
        btn.arrow = btn:CreateTexture(nil, "OVERLAY")
        btn.arrow:SetSize(size, size)
        btn.arrow:SetPoint("CENTER")
        btn.arrow:SetTexture(EUI_ARROW)
        btn.arrow:SetAlpha(0.4)
    else
        btn.text = Skin.fs(btn, 13, "dim", "CENTER")
        btn.text:SetAllPoints()
    end
    btn:SetScript("OnEnter", function(self)
        if self.arrow then
            self.arrow:SetAlpha(0.9)
        end
        self.tipSide = "right"
        Skin.tip(self, tip(self))
    end)
    btn:SetScript("OnLeave", function(self)
        if self.arrow then
            self.arrow:SetAlpha(0.4)
        end
        GameTooltip:Hide()
    end)
end

function Win.headArrow(r)
    if r.hdrArrow then
        return r.hdrArrow
    end
    local t = r:CreateTexture(nil, "OVERLAY")
    t:SetSize(12, 12)
    t:SetTexture(EUI_ARROW)
    t:SetAlpha(0.6)
    r.hdrArrow = t
    return t
end

function Win.foldFor(bags, r)
    if r.fold then
        return r.fold
    end
    local f = CreateFrame("Button", nil, r)
    f:SetFrameLevel((r:GetFrameLevel() or 1) + 25)
    f.arrow, f.text = false, false
    if Win.euiArrow() then
        f.arrow = f:CreateTexture(nil, "OVERLAY")
        f.arrow:SetSize(12, 12)
        f.arrow:SetPoint("CENTER", f, "CENTER", 0, 0)
        f.arrow:SetTexture(EUI_ARROW)
        f.arrow:SetAlpha(0.4)
    else
        f.text = Skin.fs(f, 14, "text", "CENTER")
        f.text:SetAllPoints()
    end
    f:SetScript("OnClick", function()
        local e = r.rec and r.rec.e
        if not e then
            return
        end
        local key = BagLogic.stackKey(e)
        bags.openStacks = bags.openStacks or {}
        bags.openStacks[key] = not bags.openStacks[key] or nil
        bags.update()
    end)
    f:SetScript("OnEnter", function(self)
        if self.arrow then
            self.arrow:SetAlpha(0.9)
        end
        self.tipSide = "right"
        local open = bags.openStacks and r.rec and bags.openStacks[BagLogic.stackKey(r.rec.e)]
        Skin.tip(
            self,
            open and "Hide The Stacks" or "Show Each Stack",
            "Lists each stack of this item on its own row, to act on one stack."
        )
    end)
    f:SetScript("OnLeave", function(self)
        if self.arrow then
            self.arrow:SetAlpha(0.4)
        end
        GameTooltip:Hide()
    end)
    r.fold = f
    return f
end

function Win.layoutRow(bags, r, y, height, width)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", r.target and r.target.list or bags.list, "TOPLEFT", 0, -y)
    r:SetSize(width, height)
end

function Win.logCell(rec, key)
    if key == "count" then
        return rec.count and tostring(rec.count) or ""
    end
    if key == "vendor" then
        return rec.how or ""
    end
    if key == "ah" then
        return date("%b %d %H:%M", rec.t)
    end
    if key == "profit" then
        if rec.gold and rec.gold < 0 then
            return Logic.loss(rec.gold)
        end
        return rec.gold and rec.gold > 0 and Logic.money(rec.gold) or "|cff8898a8-|r"
    end
    return ""
end

function Win.extraButton(bags, r, field, w, onClick)
    bags.extras[r] = bags.extras[r] or {}
    if not bags.extras[r][field] then
        local b = Skin.button(r, "", w, 22, 11)
        b:SetScript("OnClick", function()
            onClick(r.rec)
        end)
        bags.extras[r][field] = b
    end
    return bags.extras[r][field]
end

function Win.keepLine(bags, r)
    bags.extras[r] = bags.extras[r] or {}
    if not bags.extras[r].keepLine then
        bags.extras[r].keepLine = Skin.fs(r, 11, "accent", "LEFT")
    end
    return bags.extras[r].keepLine
end
