local _, ns = ...
local BagLogic, Skin = ns.BagLogic, ns.Skin
local bags = ns.bags

local STEP, GIVE_UP = 0.05, 2

local dialog, job

local function info(bag, slot)
    return C_Container.GetContainerItemInfo(bag, slot)
end

local function openStacks(e)
    bags.openStacks = bags.openStacks or {}
    bags.openStacks[BagLogic.stackKey(e)] = true
end

local function stopJob()
    job = nil
end

local stepJob
local function later()
    local this = job
    C_Timer.After(STEP, function()
        if job == this then
            stepJob()
        end
    end)
end

local function waiting(i)
    if i.isLocked or (job.pending and i.stackCount ~= job.pending) then
        if GetTime() - job.issuedAt > GIVE_UP then
            ClearCursor()
            stopJob()
        else
            later()
        end
        return true
    end
    job.pending = nil
end

local function jobItem()
    local i = info(job.bag, job.slot)
    if i and i.itemID == job.itemID then
        return i
    end
end

local function bestSource(need)
    local src, n
    for _, st in ipairs(job.sources) do
        local s = info(st.bag, st.slot)
        if s and s.itemID == job.itemID and not s.isLocked then
            local c = s.stackCount
            if not src or (c >= need and (n < need or c < n)) or (n < need and c > n) then
                src, n = st, c
            end
        end
    end
    return src, n
end

local function stepGather()
    local i = jobItem()
    if not i then
        return stopJob()
    end
    if waiting(i) then
        return
    end
    local need = job.size - i.stackCount
    if need <= 0 then
        return stopJob()
    end
    local src, n = bestSource(need)
    if not src then
        return stopJob()
    end
    ClearCursor()
    if n > need then
        C_Container.SplitContainerItem(src.bag, src.slot, need)
    else
        C_Container.PickupContainerItem(src.bag, src.slot)
    end
    C_Container.PickupContainerItem(job.bag, job.slot)
    job.pending = i.stackCount + math.min(n, need)
    job.issuedAt = GetTime()
    later()
end

local function freeTarget()
    for _, t in ipairs(job.targets) do
        local key = t.bag * 1000 + t.slot
        if not job.used[key] and not info(t.bag, t.slot) then
            job.used[key] = true
            return t
        end
    end
end

local function splitInto(i, t)
    ClearCursor()
    C_Container.SplitContainerItem(job.bag, job.slot, job.size)
    C_Container.PickupContainerItem(t.bag, t.slot)
    if job.once then
        return stopJob()
    end
    job.pending = i.stackCount - job.size
    job.issuedAt = GetTime()
    return later()
end

stepJob = function()
    if not job then
        return
    end
    if not (bags.frame and bags.frame:IsShown()) then
        return stopJob()
    end
    if job.sources then
        return stepGather()
    end
    local i = jobItem()
    if not i then
        return stopJob()
    end
    if waiting(i) then
        return
    end
    if i.stackCount <= job.size then
        return stopJob()
    end
    local t = freeTarget()
    if t then
        return splitInto(i, t)
    end
    if next(job.used) == nil and UIErrorsFrame then
        UIErrorsFrame:AddMessage(ERR_INV_FULL or "Inventory is full.", 1, 0.1, 0.1)
    end
    stopJob()
end

local function startJob(st, itemID, size, once)
    local family = C_Item.GetItemFamily and C_Item.GetItemFamily(itemID) or 0
    job = {
        bag = st.bag,
        slot = st.slot,
        itemID = itemID,
        size = size,
        once = once,
        used = {},
        issuedAt = GetTime(),
        targets = BagLogic.splitTargets(st.bag, family, ns.bagSpace(), ns.isReagent(itemID)),
    }
    stepJob()
end

local function rowStacks(e)
    local out = {}
    for _, st in ipairs(e.stacks or { e }) do
        local i = info(st.bag, st.slot)
        if i and i.itemID == e.itemID then
            out[#out + 1] = { bag = st.bag, slot = st.slot, count = i.stackCount, locked = i.isLocked }
        end
    end
    return out
end

local function doSplit(auto)
    local d = dialog
    local e, n = d.entry, d:current()
    d:Hide()
    if not e then
        return
    end
    local plan = BagLogic.splitPlan(rowStacks(e), n, auto)
    if not plan then
        return
    end
    if plan.mode == "split" then
        openStacks(e)
        startJob(plan.from, e.itemID, n, plan.once)
    elseif plan.mode == "apart" then
        openStacks(e)
        ns.updateBags()
    else
        openStacks(e)
        job = {
            bag = plan.piece.bag,
            slot = plan.piece.slot,
            itemID = e.itemID,
            size = n,
            sources = plan.sources,
            issuedAt = GetTime(),
        }
        stepJob()
    end
end

local function button(parent, label, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(88, 24)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(0.15, 0.15, 0.15, 1)
    Skin.border(b)
    b.text = Skin.fs(b, 12, "text", "CENTER")
    b.text:SetPoint("CENTER")
    b.text:SetText(label)
    b:SetScript("OnClick", onClick)
    b:HookScript("OnEnter", function(self)
        self.bg:SetColorTexture(0.2, 0.2, 0.2, 1)
    end)
    b:HookScript("OnLeave", function(self)
        self.bg:SetColorTexture(0.15, 0.15, 0.15, 1)
    end)
    return b
end

local function buildClose(d)
    local close = CreateFrame("Button", nil, d)
    close:SetSize(14, 14)
    close:SetPoint("TOPRIGHT", -8, -8)
    close.label = Skin.fs(close, 14, "dim", "CENTER")
    close.label:SetAllPoints()
    close.label:SetText("\195\151")
    close:SetScript("OnClick", function()
        d:Hide()
    end)
end

local function buildAmount(d)
    local eb = CreateFrame("EditBox", nil, d)
    eb:SetSize(56, 22)
    eb:SetPoint("TOP", -8, -32)
    eb:SetAutoFocus(false)
    eb:SetNumeric(true)
    eb:SetMaxLetters(5)
    eb:SetJustifyH("CENTER")
    Skin.font(eb, 12)
    eb.bg = eb:CreateTexture(nil, "BACKGROUND")
    eb.bg:SetAllPoints()
    eb.bg:SetColorTexture(0.1, 0.1, 0.1, 1)
    Skin.border(eb)
    d.eb = eb
    d.of = Skin.fs(d, 11, "dim", "LEFT")
    local up = Skin.steps(eb, function(step)
        d:set(d:current() + step)
    end)
    d.of:SetPoint("LEFT", up, "RIGHT", 6, 0)

    function d:current()
        local n = tonumber(eb:GetText()) or 1
        return math.max(1, math.min(n, self.max or 1))
    end
    function d:set(n)
        eb:SetText(tostring(math.max(1, math.min(n, self.max or 1))))
        eb:HighlightText()
    end
    eb:SetScript("OnEnterPressed", function()
        doSplit(IsAltKeyDown())
    end)
    eb:SetScript("OnEscapePressed", function()
        d:Hide()
    end)
    eb:SetScript("OnTextChanged", function(self, byUser)
        if byUser and (tonumber(self:GetText()) or 0) > (d.max or 1) then
            d:set(d.max)
        end
    end)
    d:SetScript("OnMouseWheel", function(self, delta)
        self:set(self:current() + delta)
    end)
end

local function buildButtons(d)
    d.split = button(d, "Split", function()
        doSplit(false)
    end)
    d.split:SetPoint("BOTTOMLEFT", 10, 10)
    d.auto = button(d, "Auto Split", function()
        doSplit(true)
    end)
    d.auto:SetPoint("BOTTOMRIGHT", -10, 10)
    d.auto:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Auto Split")
        GameTooltip:AddLine(
            "Splits this stack into empty slots again and again until the amount or less is left. Alt+Enter does the same.",
            1,
            1,
            1,
            true
        )
        GameTooltip:Show()
    end)
    d.auto:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

local function build()
    if dialog then
        return dialog
    end
    local d = CreateFrame("Frame", nil, UIParent)
    d:SetSize(206, 94)
    d:SetFrameStrata("DIALOG")
    d:SetClampedToScreen(true)
    d:EnableMouse(true)
    d:EnableMouseWheel(true)
    d.bg = d:CreateTexture(nil, "BACKGROUND")
    d.bg:SetAllPoints()
    d.bg:SetColorTexture(0.067, 0.067, 0.067, 0.95)
    Skin.border(d)
    d.title = Skin.fs(d, 13, "text", "CENTER")
    d.title:SetPoint("TOP", 0, -10)
    d.title:SetText("Split Stack")
    buildClose(d)
    buildAmount(d)
    buildButtons(d)
    d:Hide()
    dialog = d
    bags.splitBox = d
    return d
end

local function gamePopup(owner)
    local ssf = StackSplitFrame
    if not ssf or not ssf:IsShown() or ssf.owner ~= owner then
        return nil
    end
    if ssf.down and next(ssf.down) then
        return nil
    end
    return ssf.maxStack or 0
end

function ns.takeSplit(btn, row)
    local most = gamePopup(btn)
    local e = row.rec and row.rec.e
    if not most or not e then
        return
    end
    StackSplitFrame:Hide()
    stopJob()
    local total = 0
    for _, st in ipairs(rowStacks(e)) do
        if not st.locked then
            total = total + st.count
        end
    end
    if total < 2 then
        return
    end
    local full = C_Item.GetItemMaxStackSizeByID and C_Item.GetItemMaxStackSizeByID(e.itemID) or most
    local d = build()
    d.entry, d.max = e, BagLogic.splitMax(total, full)
    d.of:SetText("of " .. d.max)
    d:ClearAllPoints()
    d:SetPoint("BOTTOMLEFT", btn, "TOPLEFT", 0, 4)
    d:Show()
    d:set(1)
    d.eb:SetFocus()
end

function ns.endSplits()
    if dialog then
        dialog:Hide()
    end
    stopJob()
end
