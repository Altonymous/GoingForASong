local _, ns = ...
local Win = ns.BagWin
local Logic, BagLogic, Skin = ns.Logic, ns.BagLogic, ns.Skin
local S = ns.BagShared
local ACT_GAP, ACT_SIZE = S.ACT_GAP, S.ACT_SIZE

local function hideIf(part)
    if part then
        part:Hide()
    end
end

local function hideLogParts(bags, r)
    Win.hideExtras(bags, r)
    r.bg:Show()
    r.hdr:Hide()
    r.title:Hide()
    r.fail:Hide()
    r.next:Hide()
    r.nextBar:Hide()
    hideIf(r.slot)
    for _, b in ipairs(r.acts) do
        b:Hide()
    end
    Win.paintHeld(r.icon)
    Win.paintCooldown(bags, r)
    hideIf(r.guard)
    hideIf(r.fold)
    hideIf(r.hdrArrow)
    r.icon:SetAlpha(1)
    r.name:SetAlpha(1)
end

local function sizeCell(cl, w, shown, oneLine)
    cl.main:SetWordWrap(not oneLine)
    cl.main:ClearAllPoints()
    cl.sub:ClearAllPoints()
    cl.main:SetShown(shown)
    cl.sub:SetShown(shown)
    cl.main:SetWidth(math.max(1, w - 8))
    cl.sub:SetWidth(math.max(1, w - 8))
end

local function setCell(cl, r, x, main, sub)
    if sub ~= "" then
        cl.main:SetPoint("BOTTOMLEFT", r, "LEFT", x, 1)
        cl.sub:SetPoint("TOPLEFT", r, "LEFT", x, -1)
    else
        cl.main:SetPoint("LEFT", r, "LEFT", x, 0)
    end
    cl.main:SetText(main)
    cl.sub:SetText(sub)
end

local function logCellText(rec, key)
    if not rec.cells then
        return Win.logCell(rec, key), ""
    end
    local v = rec.cells[key]
    if type(v) == "table" then
        return v[1] or "", v[2] or ""
    end
    return v or "", ""
end

local function logButtonTip(r, self)
    local it = r.rec and r.rec.button
    if not (it and it.tip) then
        return
    end
    GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
    GameTooltip:AddLine(it.label, 1, 1, 1)
    GameTooltip:AddLine(it.tip, 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
end

local function iconFor(bags, r, slot, key)
    local store = bags.extras[r]
    local name = "logIcon" .. (slot > 1 and slot or "") .. key
    local b = store[name]
    if not b then
        b = ns.Icons.button(r, key)
        b:SetScript("OnClick", function(self)
            if self.spec and self.spec.enabled then
                self.spec.onClick(r.rec, self)
            end
        end)
        store[name] = b
    end
    return b
end

local function askButton(bags, r)
    local store = bags.extras[r]
    local b = store.askBtn
    if not b then
        b = ns.Skin.button(r, "", 90, ns.Icons.SIZE, 12)
        b.fill = ns.Skin.tex(b, "BORDER", "tabOn")
        b.fill:SetAllPoints()
        ns.Skin.border(b, "accent")
        b.dumpName = "pay"
        b.asking = true
        b:SetScript("OnClick", function(self)
            if self.spec then
                self.spec.onClick(r.rec, self)
            end
        end)
        store.askBtn = b
    end
    return b
end

local function placeIcon(bags, r, spec, slot, x)
    local b = spec.asking and askButton(bags, r) or iconFor(bags, r, slot, spec.icon)
    b.spec = spec
    if spec.asking then
        b.text:SetText(spec.asking)
        b:SetWidth(math.max(60, (b.text:GetStringWidth() or 60) + 16))
    else
        ns.Icons.dim(b, not spec.enabled, spec.tip)
    end
    b:ClearAllPoints()
    b:SetPoint("LEFT", r, "LEFT", x + 4 + (slot - 1) * (ns.Icons.SIZE + 4), 0)
    b:Show()
end

local function logIcon(bags, r, spec, x)
    bags.extras[r] = bags.extras[r] or {}
    local b = bags.extras[r].logIcon
    if not b then
        b = ns.Icons.button(r, spec.icon)
        b:SetScript("OnClick", function()
            local it = r.rec and r.rec.button
            if it and it.enabled then
                it.onClick(r.rec)
            end
        end)
        bags.extras[r].logIcon = b
    end
    ns.Icons.dim(b, not spec.enabled, spec.tip)
    b:ClearAllPoints()
    b:SetPoint("LEFT", r, "LEFT", x + 4, 0)
    b:Show()
end

local function logIcons(bags, r, specs, x)
    bags.extras[r] = bags.extras[r] or {}
    for i, spec in ipairs(specs) do
        placeIcon(bags, r, spec, i, x)
    end
end

local function logButton(bags, r, spec, w, x)
    if spec.icon then
        return logIcon(bags, r, spec, x)
    end
    local b = Win.extraButton(bags, r, "logBtn", w - 8, function(it)
        if it.button and it.button.enabled then
            it.button.onClick(it)
        end
    end)
    b.text:SetText(spec.label)
    b:SetAlpha(spec.enabled and 1 or 0.45)
    b:SetScript("OnEnter", function(self)
        logButtonTip(r, self)
    end)
    b:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    b:ClearAllPoints()
    b:SetPoint("LEFT", r, "LEFT", x + 4, 0)
    b:Show()
end

local function fillLogCells(bags, r, rec, width)
    local x = width
    for c = #bags.COLS, 1, -1 do
        local col, cl = bags.COLS[c], r.cells[c]
        local w = bags.drawTarget and Win.colShown(bags, col) or Win.colW(bags, col, true)
        x = x - w
        sizeCell(cl, w, w > 0, true)
        cl.main:SetAlpha(1)
        local main, sub = logCellText(rec, col[1])
        setCell(cl, r, x, main, sub)
        if col[1] == "unqueue" and w > 0 then
            if rec.buttons then
                logIcons(bags, r, rec.buttons, x)
            elseif rec.button then
                logButton(bags, r, rec.button, w, x)
            end
        end
    end
    return x
end

local foldMarks = setmetatable({}, { __mode = "k" })

function Win.paintFoldMark(r, rec)
    local mark = foldMarks[r]
    if not rec.group or rec.folded == nil then
        if mark then
            mark.region:Hide()
        end
        return 0
    end
    if not mark then
        mark = Skin.arrow(r, 12)
        foldMarks[r] = mark
        r.foldMark = mark
    end
    mark.region:ClearAllPoints()
    mark.region:SetPoint("LEFT", r, "LEFT", 10 + (rec.indent or 0), 0)
    mark.Point(rec.folded and "right" or "down")
    mark.region:Show()
    return 18
end

function Win.fillLog(bags, r, rec, width)
    hideLogParts(bags, r)
    local x = fillLogCells(bags, r, rec, width)
    local lead = Win.paintFoldMark(r, rec)
    r.icon:ClearAllPoints()
    r.icon:SetPoint("LEFT", r, "LEFT", 10 + lead + (rec.indent or 0), 0)
    r.name:Show()
    r.name:ClearAllPoints()
    if rec.icon == false then
        r.icon:Hide()
        r.name:SetPoint("LEFT", r, "LEFT", 10 + lead + (rec.indent or 0), 0)
    else
        r.icon:Show()
        r.icon:Set(rec.icon, rec.quality, 1)
        r.icon.tex:SetDesaturated(false)
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
    end
    r.name:SetPoint("RIGHT", r, "LEFT", x - 6, 0)
    r.name:SetText(Win.qualityHex(rec.quality) .. (rec.name or "?") .. "|r" .. (rec.tag or ""))
end

local function isNextPost(bags, rec)
    if rec.stack or not bags.postNextE or Win.areaNow(bags) ~= "gfas:auction" then
        return false
    end
    return BagLogic.stackKey(rec.e) == BagLogic.stackKey(bags.postNextE)
end

local function cannotFit(e)
    local slot = ns.dropSlot and ns.dropSlot()
    return slot and not BagLogic.slotTakes(ns.dropSlot(), select(4, C_Item.GetItemInfoInstant(e.itemID)))
end

local function keptLook(bags, ctx)
    if ctx.override ~= nil and ("gfas:" .. ctx.override) == Win.areaNow(bags) then
        return false, true
    end
    local canAct = ns.merchantOpen or ns.ahOpen or SignedSealedDelivered.API.IsMailboxOpen()
    local kept = bags.hasActs and canAct and (ctx.protected or (ctx.partProtect or 0) >= (ctx.held or 1))
    return kept, false
end

local function itemLook(bags, r, rec)
    local ctx = Win.actionContext(rec.e, rec)
    r.fail:SetShown(not ctx.protected and ns.failWarn(rec.e) and true or false)
    local isNext = isNextPost(bags, rec)
    r.next:SetShown(isNext)
    r.nextBar:SetShown(isNext)
    local moved = bags.footFilter and BagLogic.footMoved(bags.footFilter, rec.e, ctx)
    local noFit = cannotFit(rec.e)
    local allKept, passed = keptLook(bags, ctx)
    local fade = (moved or noFit) and 0.35 or allKept and 0.5 or 1
    return ctx, allKept, passed, fade
end

local function rowLook(bags, r, rec, isItem)
    local ctx, allKept, passed, fade = false, false, false, 1
    if isItem then
        ctx, allKept, passed, fade = itemLook(bags, r, rec)
    else
        r.fail:SetShown(false)
        r.next:SetShown(false)
        r.nextBar:SetShown(false)
    end
    r.icon:SetAlpha(fade)
    r.name:SetAlpha(fade)
    for _, cl in ipairs(r.cells) do
        cl.main:SetAlpha(fade)
        cl.sub:SetAlpha(fade)
    end
    return ctx, allKept, passed
end

local function actionCell(bags, r, rec, ctx, x, shownCol)
    local n = 0
    for _, b in ipairs(r.acts) do
        local shown = shownCol and not (rec.stack and Win.wholeOnly(b.key))
        if shown then
            n = n + 1
        end
        b:ClearAllPoints()
        b:SetPoint("LEFT", r, "LEFT", x + 4 + (n - 1) * (ACT_SIZE + ACT_GAP), 0)
        b:SetShown(shown)
        b:EnableMouse(not bags.offline)
        if shown and bags.offline then
            Win.restAction(bags, b)
        elseif shown then
            Win.paintAction(bags, b, rec.e, ctx)
        end
    end
end

local function unqueueCell(bags, r, cl, w, x, show)
    cl.main:SetText("")
    cl.sub:SetText("")
    if not show then
        return
    end
    local b = Win.extraButton(bags, r, "unqueueBtn", w - 8, function(it)
        bags.unqueue(it, r.target and r.target.area)
    end)
    b.text:SetText("|cff8cbcffRemove from queue|r")
    b:ClearAllPoints()
    b:SetPoint("LEFT", r, "LEFT", x + 4, 0)
    b:Show()
end

local function fillCell(bags, r, rec, ctx, c, x)
    local col, cl = bags.COLS[c], r.cells[c]
    local w = Win.colShown(bags, col)
    local isItem, open = rec.kind == "item", w ~= 0
    sizeCell(cl, w, open)
    if col[1] == "actions" then
        actionCell(bags, r, rec, ctx, x, isItem and open)
    elseif col[1] == "unqueue" then
        unqueueCell(bags, r, cl, w, x, isItem and open and not rec.stack)
    elseif isItem then
        local main, sub = Win.cell(rec.e, col[1])
        setCell(cl, r, x, main, sub)
    else
        cl.main:SetText("")
        cl.sub:SetText("")
    end
end

local function fillCells(bags, r, rec, width, ctx)
    local x = width
    for c = #bags.COLS, 1, -1 do
        x = x - Win.colShown(bags, bags.COLS[c])
        fillCell(bags, r, rec, ctx, c, x)
    end
    return x
end

local function measureMark(bags, r)
    if bags.markW then
        return
    end
    bags.markProbe = bags.markProbe or Skin.fs(r, 14, "text", "LEFT")
    bags.markProbe:SetText("- ")
    bags.markProbe:Hide()
    local w = math.floor((bags.markProbe:GetStringWidth() or 0) + 0.5)
    if w > 0 then
        bags.markW = w
    end
end

local function itemFold(bags, r, rec, indent)
    local e = rec.e
    if rec.stack or not (e.stacks and #e.stacks > 1) then
        hideIf(r.fold)
        return
    end
    local f = Win.foldFor(bags, r)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", r, "TOPLEFT", indent - 8, 0)
    f:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT", indent + (bags.markW or 8) - 1, 0)
    local open = bags.openStacks and bags.openStacks[BagLogic.stackKey(e)]
    if f.arrow then
        Win.turnArrow(f.arrow, open)
    else
        f.text:SetText(open and "-" or "+")
    end
    f:Show()
end

local function itemIcon(bags, r, e, indent)
    r.icon:ClearAllPoints()
    r.icon:SetPoint("LEFT", r, "LEFT", indent, 0)
    r.icon:Set(e.icon, e.quality, e.count)
    if e.unusable then
        r.icon.tex:SetVertexColor(1, 0.1, 0.1)
    end
    Win.paintCooldown(bags, r, e)
    local at = BagLogic.freeStack(e, function(bag, slot)
        local info = C_Container.GetContainerItemInfo(bag, slot)
        return info and info.isLocked
    end)
    r.icon.held = at.locked
    return at
end

local function mailLineOf(bags, rec, e)
    if not (bags.hasActs and not rec.stack) then
        return nil
    end
    return Logic.queueOf(Win.db(), e.itemID) == "mail"
        and Logic.mailLine(Logic.mailRecipients(Win.db(), e.itemID), Win.mailFree(e))
end

local function mailHit(bags, r, k)
    bags.extras[r] = bags.extras[r] or {}
    local hit = bags.extras[r].mailHit
    if not hit then
        hit = CreateFrame("Button", nil, r)
        hit:SetScript("OnClick", function(self)
            local it = r.rec and r.rec.e
            if it then
                ns.openMailPick(it, self, Logic.mailAlways(Win.db(), it.itemID), Win.mailFree(it))
            end
        end)
        bags.extras[r].mailHit = hit
    end
    hit:ClearAllPoints()
    hit:SetAllPoints(k)
    hit:Show()
end

local function underLine(bags, r, rec, x)
    local e = rec.e
    local under = BagLogic.underLine(e)
    local mailTo = mailLineOf(bags, rec, e)
    if mailTo then
        under = (under and (under .. "  ") or "") .. "|cffc9a0ff" .. mailTo .. "|r"
    end
    r.name:ClearAllPoints()
    r.name:SetPoint(under and "BOTTOMLEFT" or "LEFT", r.icon, "RIGHT", 8, under and 1 or 0)
    r.name:SetPoint(under and "BOTTOMRIGHT" or "RIGHT", r, "LEFT", x - 6, under and 1 or 0)
    if not under then
        return
    end
    local k = Win.keepLine(bags, r)
    k:ClearAllPoints()
    k:SetPoint("TOPLEFT", r.icon, "RIGHT", 8, -1)
    k:SetPoint("RIGHT", r, "LEFT", x - 6, 0)
    k:SetText(under)
    k:Show()
    if mailTo then
        mailHit(bags, r, k)
    end
end

local function nameTag(bags, rec, e, passed)
    local key = BagLogic.stackKey(e)
    local area = Win.areaNow(bags)
    if area == "gfas:auction" and not rec.stack and bags.skipped and bags.skipped[key] then
        return "  |cff8898a8skipped|r"
    end
    if passed then
        return "  |cff8898a8pass|r"
    end
    if area == "gfas:vendor" and bags.repairStale and bags.repairStale[key] then
        return "  |cffffe14dprice over "
            .. (Win.db().opts.repairFreshMins or 15)
            .. " min old: scan the auction house|r"
    end
    return ""
end

local function itemSlot(bags, r, rec, x, at)
    if not r.slot then
        return
    end
    if bags.offline or rec.pick then
        if not InCombatLockdown() then
            r.slot:Hide()
        end
        return
    end
    r.slot:ClearAllPoints()
    r.slot:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
    r.slot:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT", x, 0)
    r.slot:SetID(at.bag)
    r.slot.btn:SetID(at.slot)
    r.slot:Show()
    r.slot.btn:Show()
end

local function fillItem(bags, r, rec, x, look)
    hideIf(r.hdrArrow)
    local e = rec.e
    local indent = 10 + (rec.depth or 0) * 16
    itemFold(bags, r, rec, indent)
    indent = indent + (bags.markW or 8) + (rec.stack and 16 or 0)
    local at = itemIcon(bags, r, e, indent)
    underLine(bags, r, rec, x)
    local label = e.name or (e.link and e.link:match("%[(.-)%]")) or "Loading..."
    local tag = nameTag(bags, rec, e, look.passed)
    r.name:SetText((look.allKept and "|cff8a8a8a" or Win.qualityHex(e.quality)) .. label .. "|r" .. tag)
    Win.paintHeld(r.icon)
    if ns.placeGuard then
        ns.placeGuard(r, x, look.ctx.protected, look.ctx.partProtect)
    end
    rec.pick = bags.hasActs and Win.areaNow(bags) == "gfas:auction" or false
    itemSlot(bags, r, rec, x, at)
end

local function headTitle(bags, r, rec)
    local n = rec.node
    local indent = 10 + (rec.depth or 0) * 16
    local open = not Win.state(bags).collapsed[n.key]
    local markW = bags.markW or 8
    local arrow = Win.euiArrow() and Win.headArrow(r)
    local mark = ""
    r.title:ClearAllPoints()
    if arrow then
        arrow:ClearAllPoints()
        arrow:SetPoint("CENTER", r, "LEFT", indent + markW / 2 - 1, 0)
        Win.turnArrow(arrow, open)
        arrow:Show()
        r.title:SetPoint("LEFT", r, "LEFT", indent + markW, 0)
    else
        mark = open and "- " or "+ "
        r.title:SetPoint("LEFT", r, "LEFT", indent, 0)
    end
    r.title:SetPoint("RIGHT", r, "RIGHT", -10, 0)
    local parent = rec.kind == "parent"
    Skin.font(r.title, parent and 14 or 13, parent and "accent" or "text")
    r.title:SetText(mark .. n.name .. "  |cff8898a8" .. rec.count .. "|r")
end

local function repairButton(bags, r, n)
    local fresh = n.key == "gfas:sec:repair" and bags.repairFresh or {}
    if #fresh == 0 then
        return
    end
    local total = 0
    for _, e in ipairs(fresh) do
        total = total + e.repair
    end
    local b = Win.extraButton(bags, r, "repairBtn", 170, function()
        ns.offerRepairs()
    end)
    b.text:SetText("Repair " .. #fresh .. " for " .. Logic.money(total))
    b:ClearAllPoints()
    b:SetPoint("RIGHT", r, "RIGHT", -10, 0)
    b:Show()
end

local function fillHeading(bags, r, rec)
    headTitle(bags, r, rec)
    repairButton(bags, r, rec.node)
    hideIf(r.fold)
    hideIf(r.slot)
    hideIf(r.guard)
end

function Win.fillRow(bags, r, rec, width)
    r.rec = rec
    if rec.kind == "log" then
        return Win.fillLog(bags, r, rec, width)
    end
    local isItem = rec.kind == "item"
    Win.paintFoldMark(r, {})
    Win.hideExtras(bags, r)
    r.bg:SetShown(isItem)
    r.hdr:SetShown(not isItem)
    r.icon:SetShown(isItem)
    r.name:SetShown(isItem)
    r.title:SetShown(not isItem)
    local ctx, allKept, passed = rowLook(bags, r, rec, isItem)
    local x = fillCells(bags, r, rec, width, ctx)
    measureMark(bags, r)
    if isItem then
        fillItem(bags, r, rec, x, { ctx = ctx, allKept = allKept, passed = passed })
    else
        fillHeading(bags, r, rec)
    end
end
