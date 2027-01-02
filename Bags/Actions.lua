local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local Logic, BagLogic, Skin = ns.Logic, ns.BagLogic, ns.Skin
local S = ns.BagShared
local ACT_SIZE = S.ACT_SIZE

local QUEUE_ONCE = "Interface\\RaidFrame\\ReadyCheck-Ready"
local QUEUE_ALWAYS = "Interface\\Buttons\\UI-RefreshButton"

function Win.iconBox(parent, size)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(size, size)
    box.edge = Skin.tex(box, "BORDER", "border")
    box.edge:SetAllPoints()
    box.tex = box:CreateTexture(nil, "ARTWORK")
    box.tex:SetPoint("TOPLEFT", 1, -1)
    box.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    box.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    box.cd = CreateFrame("Cooldown", nil, box, "CooldownFrameTemplate")
    box.cd:SetAllPoints(box.tex)
    if box.cd.SetHideCountdownNumbers then
        box.cd:SetHideCountdownNumbers(false)
    end
    local cdText = box.cd.GetCountdownFontString and box.cd:GetCountdownFontString()
    if cdText then
        cdText:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
        cdText:ClearAllPoints()
        cdText:SetPoint("CENTER", box.tex, "CENTER", 1, 0)
        cdText:SetJustifyH("CENTER")
    end
    box.count = box:CreateFontString(nil, "OVERLAY")
    box.count:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
    box.count:SetPoint("BOTTOMRIGHT", -2, 2)
    box.held = false
    function box:Set(icon, quality, count)
        self.tex:SetTexture(icon or 134400)
        self.tex:SetVertexColor(1, 1, 1)
        local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
        if c and (quality or 1) >= 2 then
            self.edge:SetColorTexture(c.r, c.g, c.b, 1)
        else
            self.edge:SetColorTexture(0.23, 0.25, 0.28, 1)
        end
        self.count:SetText((count or 1) > 1 and count or "")
    end
    return box
end

local function partQueued(amounts)
    local part = {}
    for k, a in pairs(amounts) do
        if k ~= "keep" then
            part[k] = a.n
        end
    end
    return part
end

local function advice(d, e, protected, allKept)
    local override = d.override and d.override[e.itemID] or nil
    if protected or allKept then
        return override, nil
    end
    return override, ns.recommendation(e) or nil
end

function Win.actionContext(e, rec)
    local d = Win.db()
    local protected = d.ignore[e.itemID] ~= nil
    local queued, always = Logic.queueOf(d, e.itemID, e)
    local part
    local stack = rec and rec.stack
    if stack then
        local info = Logic.stackActs(d, e.itemID, rec.parent.stacks, rec.parent)[rec.index] or {}
        queued, always = info.act, info.always
    elseif d.queueAmt and d.queueAmt[e.itemID] then
        part = partQueued(d.queueAmt[e.itemID])
    end
    local held = (stack and rec.parent or e).count or 1
    local kept = Logic.partProtect(d, e.itemID)
    local override, recommended = advice(d, e, protected, (kept or 0) >= held)
    return {
        protected = protected,
        queued = queued,
        always = always,
        part = part,
        partProtect = kept,
        held = held,
        override = override,
        rec = recommended,
    }
end

function Win.wholeOnly(key)
    return key == "protect"
end

local function paintMark(b, queued)
    b.mark:SetShown(queued ~= nil)
    if not queued then
        return
    end
    local always = queued == "always"
    b.mark:SetTexture(always and QUEUE_ALWAYS or QUEUE_ONCE)
    b.mark:SetDesaturated(always)
    if always then
        b.mark:SetVertexColor(0.35, 1, 0.45)
    else
        b.mark:SetVertexColor(1, 1, 1)
    end
end

local function actionShade(queued, rec, pressed)
    if queued then
        return 0.35
    end
    return (rec or pressed) and 1 or 0.75
end

function Win.paintAction(bags, b, e, ctx)
    local enabled, queued, rec, pressed = BagLogic.actionState(e, b.key, ctx)
    if not queued and enabled and ctx.part and ctx.part[b.key] then
        queued = "once"
    end
    b.enabled = enabled
    b:SetAlpha(enabled and 1 or 0.25)
    b.tex:SetDesaturated(not enabled)
    local shade = actionShade(queued, rec, pressed)
    Win.paintRec(b, rec and not queued)
    b.tex:SetVertexColor(shade, shade, shade)
    paintMark(b, queued)
    if pressed then
        b.edge:SetColorTexture(0.53, 0.6, 0.66, 1)
    else
        b.edge:SetColorTexture(0.16, 0.18, 0.2, 1)
    end
    if bags.amtOf[b] then
        bags.amtOf[b]:SetText(ctx.partProtect and tostring(ctx.partProtect) or "")
    end
end

function Win.restAction(bags, b)
    b.enabled = false
    b:SetAlpha(0.25)
    b.tex:SetDesaturated(true)
    b.tex:SetVertexColor(0.75, 0.75, 0.75)
    Win.paintRec(b, false)
    b.mark:Hide()
    b.edge:SetColorTexture(0.16, 0.18, 0.2, 1)
    if bags.amtOf[b] then
        bags.amtOf[b]:SetText("")
    end
end

function Win.mailFree(e)
    return math.max(0, (e.count or 1) - (Logic.partProtect(Win.db(), e.itemID) or 0))
end

local function protectedTip(e, ctx)
    if ctx.partProtect then
        GameTooltip:AddLine(ctx.partProtect .. " protected", 0.47, 0.82, 0.53)
    end
    local d = Win.db()
    local v = d.ignore[e.itemID]
    if v ~= nil then
        local left = Logic.ignoreLeft(v, time())
        GameTooltip:AddLine(
            "Protected: " .. Logic.ignoreScope(d, e.itemID, d.charName, 3) .. (left and (", " .. left) or ""),
            0.47,
            0.82,
            0.53
        )
    elseif type(Logic.protectedWhere(d, e.itemID)) == "table" then
        GameTooltip:AddLine("Protected on: " .. Logic.ignoreScope(d, e.itemID, d.charName, 3), 0.6, 0.6, 0.6)
    end
end

local function protectTip(e, row, ctx)
    protectedTip(e, ctx)
    if Win.stackable(e) and not row.stack then
        GameTooltip:AddLine("Click: protect an amount, or All for here or every character, for a time", 0.6, 0.6, 0.6)
        return
    end
    GameTooltip:AddLine(
        ctx.protected and "Click: stop protecting" or "Click: protect it (no selling, mailing, trading or deleting)",
        0.6,
        0.6,
        0.6
    )
    if not row.stack then
        GameTooltip:AddLine("Right-click: choose where and for how long", 0.6, 0.6, 0.6)
    end
end

local function mailTip(e)
    local line = Logic.mailLine(Logic.mailRecipients(Win.db(), e.itemID), Win.mailFree(e))
    if line then
        GameTooltip:AddLine(line:gsub("^Mail to", "Goes to"), 1, 1, 1)
        GameTooltip:AddLine("Click the line under the name to choose someone else", 0.6, 0.6, 0.6)
        return
    end
    GameTooltip:AddLine("No one is set to get " .. (e.name or "it") .. " yet.", 1, 1, 1)
    GameTooltip:AddLine("Click: choose who, and queue it once", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("Right-click: choose who, every visit", 0.6, 0.6, 0.6)
end

local function queueTip(b, e, row, ctx, queued)
    if b.key == "protect" then
        protectTip(e, row, ctx)
    elseif ctx.part and ctx.part[b.key] and ctx.queued ~= b.key then
        GameTooltip:AddLine(ctx.part[b.key] .. " of " .. (e.count or 1) .. " queued", 0.47, 0.82, 0.53)
    elseif queued then
        GameTooltip:AddLine(queued == "always" and "Queued every visit" or "Queued once", 0.47, 0.82, 0.53)
    end
end

function Win.actionTip(b)
    local row = b:GetParent().rec
    local e = row and row.e
    if not e then
        return
    end
    local ctx = Win.actionContext(e, row)
    local _, queued = BagLogic.actionState(e, b.key, ctx)
    GameTooltip:SetOwner(b, "ANCHOR_TOP")
    GameTooltip:SetText(b.action.label)
    queueTip(b, e, row, ctx, queued)
    if b.key == "mail" and not row.stack then
        mailTip(e)
    end
    if b.key == "vendor" and not queued and not row.stack then
        GameTooltip:AddLine("Right-click: sell it every vendor visit", 0.6, 0.6, 0.6)
    end
    if row.stack and not Win.wholeOnly(b.key) then
        GameTooltip:AddLine("This stack only", 0.6, 0.6, 0.6)
    end
    GameTooltip:Show()
end

function Win.actionButton(bags, r, a)
    local b = CreateFrame("Button", nil, r)
    b:SetSize(ACT_SIZE, ACT_SIZE)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.key, b.action = a.key, a
    b.edge = b:CreateTexture(nil, "BORDER")
    b.edge:SetAllPoints()
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetPoint("TOPLEFT", 1, -1)
    b.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    if a.key == "protect" then
        b.back = b:CreateTexture(nil, "BORDER", nil, 1)
        b.back:SetPoint("TOPLEFT", 1, -1)
        b.back:SetPoint("BOTTOMRIGHT", -1, 1)
        b.back:SetColorTexture(0.08, 0.09, 0.1, 1)
        b.tex:SetTexture(ns.PROTECT_ICON)
        bags.amtOf[b] = Skin.fs(b, 10, "accent", "RIGHT")
        bags.amtOf[b]:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 3, -3)
    else
        b.tex:SetTexture(a.icon)
        if type(a.icon) == "number" or a.icon:find("Icons", 1, true) then
            b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
    end
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.15)
    b.mark = b:CreateTexture(nil, "OVERLAY")
    b.mark:SetPoint("TOPLEFT", 2, -2)
    b.mark:SetPoint("BOTTOMRIGHT", -2, 2)
    b.mark:Hide()
    b.glow = false
    b:SetScript("OnClick", function(self, button)
        bags.onAction(self:GetParent(), self.key, button, self)
        if GameTooltip:IsOwned(self) then
            Win.actionTip(self)
        end
    end)
    b:SetScript("OnEnter", Win.actionTip)
    b:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    return b
end

function Win.say(...)
    print("|cff66ccffGoing for a Song:|r", ...)
end

function Win.hookClicks(bags, btn)
    if bags.clickHooked[btn] then
        return
    end
    bags.clickHooked[btn] = true
    btn:HookScript("PreClick", function(self, button)
        local bag = self:GetParent():GetID()
        local okBag, bagID = pcall(function()
            return self.GetBagID and self:GetBagID()
        end)
        local id = C_Container.GetContainerItemID(bag, self:GetID())
        local mf = _G.MerchantFrame
        Win.say(
            ("click %s: frame bag %s slot %s, GetBagID %s, item %s, OnClick %s, MerchantFrame %s tab %s, combat %s"):format(
                tostring(button),
                tostring(bag),
                tostring(self:GetID()),
                okBag and tostring(bagID) or "error",
                tostring(id),
                self:GetScript("OnClick") and "set" or "none",
                mf and tostring(mf:IsShown()) or "missing",
                mf and tostring(mf.selectedTab) or "-",
                tostring(InCombatLockdown())
            )
        )
    end)
    btn:HookScript("PostClick", function(self)
        local bag, slot = self:GetParent():GetID(), self:GetID()
        C_Timer.After(0.5, function()
            Win.say(
                ("after the click: slot %s:%s holds %s"):format(
                    bag,
                    slot,
                    tostring(C_Container.GetContainerItemID(bag, slot))
                )
            )
        end)
    end)
end

function Api.debugClicks(bags)
    bags.clickDebug = true
    for _, r in ipairs(bags.rows or {}) do
        if r.slot then
            Win.hookClicks(bags, r.slot.btn)
        end
    end
    Win.say("logging bag-slot clicks until /reload: right-click an item at the merchant")
end

function Win.linkClick()
    return IsControlKeyDown() and IsShiftKeyDown()
end

function Win.linkToChat(link)
    ns.sendLink(link)
end

function Win.stackable(e)
    local most = C_Item.GetItemMaxStackSizeByID and C_Item.GetItemMaxStackSizeByID(e.itemID)
    return (most or 1) > 1
end

function Win.pulse(b)
    if b.glow then
        return b.glow
    end
    local g = b:CreateTexture(nil, "OVERLAY", nil, 3)
    g:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    g:SetBlendMode("ADD")
    g:SetVertexColor(1, 0.85, 0.2)
    g:SetSize(ACT_SIZE * 1.9, ACT_SIZE * 1.9)
    g:SetPoint("CENTER", b, "CENTER", 0, 0)
    local anim = b.CreateAnimationGroup and b:CreateAnimationGroup()
    if anim then
        anim:SetLooping("BOUNCE")
        local fade = anim:CreateAnimation("Alpha")
        if fade then
            fade:SetTarget(g)
            fade:SetFromAlpha(0.35)
            fade:SetToAlpha(1)
            fade:SetDuration(0.8)
        end
    end
    g.anim = anim or false
    b.glow = g
    return g
end

function Win.paintRec(b, on)
    if not (on or b.glow) then
        return
    end
    local g = Win.pulse(b)
    g:SetShown(on and true or false)
    if g.anim then
        if on then
            g.anim:Play()
        else
            g.anim:Stop()
        end
    end
end

function Win.paintHeld(box)
    box.tex:SetDesaturated(box.held or false)
end

function Win.paintCooldown(bags, r, e)
    local cd = r.icon and r.icon.cd
    if not cd then
        return
    end
    local start, dur, on
    if e and e.bag and e.slot and not bags.isGuild and not bags.offline and C_Container.GetContainerItemCooldown then
        start, dur, on = C_Container.GetContainerItemCooldown(e.bag, e.slot)
    end
    if start and dur and dur > 1.5 and on ~= 0 and on ~= false then
        cd:SetCooldown(start, dur)
    else
        cd:Clear()
    end
end
