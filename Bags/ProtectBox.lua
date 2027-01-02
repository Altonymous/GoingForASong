local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local Logic, Skin = ns.Logic, ns.Skin

function Win.liftBox(bags)
    if bags.liftBox then
        return bags.liftBox
    end
    local f = Skin.dialog(bags.frame)
    f:SetSize(270, 150)
    f.title:SetText("Unprotect")
    f.desc = Skin.fs(f, 11, "dim", "LEFT")
    f.desc:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6)
    f.desc:SetWidth(246)
    local box = CreateFrame("Frame", nil, f)
    box:SetPoint("TOPLEFT", f.desc, "BOTTOMLEFT", 8, -10)
    box:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    box:SetHeight(64)
    Skin.border(box)
    local function choose(where)
        f:Hide()
        if f.onPick then
            f.onPick(where)
        end
    end
    f.here = Skin.button(box, "On this character", 150, 22)
    f.here:SetPoint("TOPLEFT", 10, -8)
    f.here:SetScript("OnClick", function()
        choose("here")
    end)
    f.everywhere = Skin.button(box, "On all characters", 150, 22)
    f.everywhere:SetPoint("TOPLEFT", f.here, "BOTTOMLEFT", 0, -6)
    f.everywhere:SetScript("OnClick", function()
        choose("all")
    end)
    f.cancel = Skin.button(f, "Cancel", 60, 22)
    f.cancel:SetPoint("BOTTOMRIGHT", -10, 10)
    f.cancel:SetScript("OnClick", function()
        f:Hide()
    end)
    f:Hide()
    bags.liftBox = f
    return f
end

function Api.liftProtection(bags, e, anchor, andThen)
    local d = Win.db()
    local function lift(where)
        Logic.setIgnored(d, e.itemID, false)
        if where == "all" then
            Logic.setIgnoreScope(d, e.itemID, "none", d.charName)
        end
        if andThen then
            andThen()
        end
        bags.update()
    end
    local rec = Logic.protection(d, e.itemID)
    if not (rec and rec.mode == "all") then
        return lift("here")
    end
    local f = Win.liftBox(bags)
    f.desc:SetText((e.name or "This item") .. " is protected on all characters. Unprotect it:")
    f.onPick = lift
    f:ClearAllPoints()
    f:SetPoint("RIGHT", anchor or bags.frame, "LEFT", -4, 0)
    f:Show()
end

local function amountRow(f)
    f.desc = Skin.fs(f, 11, "dim", "LEFT")
    f.desc:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6)
    f.desc:SetWidth(286)
    local lbl = Skin.fs(f, 12, "text", "LEFT")
    lbl:SetPoint("TOPLEFT", f.desc, "BOTTOMLEFT", 0, -12)
    lbl:SetText("Protect")
    local function freeLine(n)
        f.info:SetText(math.max(0, (f.total or 0) - n) .. " can be sold, mailed or posted.")
    end
    f.amount = Skin.stepper(f, 40, 1, 1, freeLine)
    f.amount:SetPoint("LEFT", lbl, "RIGHT", 8, 0)
    f.eb = f.amount.eb
    f.of = Skin.fs(f, 12, "dim", "LEFT")
    f.of:SetPoint("LEFT", f.amount, "RIGHT", 8, 0)
    f.info = Skin.fs(f, 11, "dim", "LEFT")
    f.info:SetPoint("TOPLEFT", lbl, "BOTTOMLEFT", 0, -14)
    f.info:SetWidth(286)
end

local function boxLabel(box, text, y)
    local l = Skin.fs(box, 12, "dim", "LEFT")
    l:SetPoint("TOPLEFT", 10, y)
    l:SetText(text)
end

local function boxRadio(box, key, text, y)
    local b = Skin.radio(box, text, 130)
    b:SetPoint("TOPLEFT", 80, y)
    b.key = key
    return b
end

local function boxStepper(f, box, radio, high, word)
    local step = Skin.stepper(box, 30, 1, high, function()
        f.howTouched = true
    end)
    step:SetPoint("LEFT", radio, "RIGHT", 2, 0)
    local w = Skin.fs(box, 12, "text", "LEFT")
    w:SetPoint("LEFT", step, "RIGHT", 6, 0)
    w:SetText(word)
    return step
end

local function wholeBox(f)
    local box = CreateFrame("Frame", nil, f)
    box:SetPoint("TOPLEFT", f.info, "BOTTOMLEFT", 0, -10)
    box:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    box:SetHeight(170)
    Skin.border(box)
    local head = Skin.fs(box, 11, "dim", "LEFT")
    head:SetPoint("TOPLEFT", 10, -8)
    head:SetText("When you protect All")
    boxLabel(box, "Where", -28)
    f.here = boxRadio(box, "here", "This character", -28)
    f.everywhere = boxRadio(box, "all", "All characters", -48)
    f.someRadio = boxRadio(box, "some", "Some characters", -68)
    f.whoBtn = Skin.button(box, "Choose...", 76, 20, 11)
    f.whoBtn:SetPoint("LEFT", f.someRadio, "RIGHT", 4, 0)
    boxLabel(box, "How long", -98)
    f.forever = boxRadio(box, "forever", "Until I unprotect it", -98)
    f.daysRadio = boxRadio(box, "days", "For", -118)
    f.daysRadio:SetWidth(40)
    f.days = boxStepper(f, box, f.daysRadio, 30, "days")
    f.levelsRadio = boxRadio(box, "levels", "Until I gain", -140)
    f.levelsRadio:SetWidth(82)
    f.levels = boxStepper(f, box, f.levelsRadio, 15, "levels")
end

local function chosenNames(f)
    local names = {}
    for _, name in ipairs(f.names) do
        if f.some[name] then
            names[#names + 1] = name
        end
    end
    return names
end

local function paintChoices(f)
    local some = f.where == "some"
    f.whoBtn:SetAlpha(some and 1 or 0.4)
    f.whoBtn:EnableMouse(some)
    local names = chosenNames(f)
    f.whoBtn.text:SetText(some and #names > 0 and (#names == 1 and names[1] or (#names .. " chosen")) or "Choose...")
    f.days:SetOn(f.how == "days")
    f.levels:SetOn(f.how == "levels")
    f.all:SetAlpha((some and #names == 0) and 0.4 or 1)
    if not some then
        f.pick:Hide()
    end
end

local function choiceGroups(f)
    function f.paintChoices()
        paintChoices(f)
    end
    f.whereGroup = Skin.radioGroup({ f.here, f.everywhere, f.someRadio }, function(key)
        f.where = key
        if f.paintChoices then
            f.paintChoices()
        end
    end)
    f.howGroup = Skin.radioGroup({ f.forever, f.daysRadio, f.levelsRadio }, function(key)
        f.how, f.howTouched = key, true
        if f.paintChoices then
            f.paintChoices()
        end
    end)
end

local function pickRow(f, i)
    local b = CreateFrame("CheckButton", nil, f.pick, "UICheckButtonTemplate")
    b:SetSize(20, 20)
    b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 22)
    Skin.widget("check", b)
    b.label = Skin.fs(f.pick, 12, "text", "LEFT")
    b.label:SetPoint("LEFT", b, "RIGHT", 4, 0)
    b:SetScript("OnClick", function(self)
        f.some[self.name] = self:GetChecked() and true or nil
        f.paintChoices()
    end)
    f.pick.rows[i] = b
    return b
end

local function paintPick(f)
    for i, name in ipairs(f.names) do
        local b = f.pick.rows[i] or pickRow(f, i)
        b.name = name
        b.label:SetText(name == f.me and (name .. " (this character)") or name)
        b:SetChecked(f.some[name] == true)
        b:Show()
        b.label:Show()
    end
    for i = #f.names + 1, #f.pick.rows do
        f.pick.rows[i]:Hide()
        f.pick.rows[i].label:Hide()
    end
    f.pick:SetSize(180, 12 + #f.names * 22)
end

local function pickFrame(f)
    f.pick = CreateFrame("Frame", nil, f)
    f.pick:SetFrameStrata("FULLSCREEN_DIALOG")
    f.pick:EnableMouse(true)
    local pbg = Skin.tex(f.pick, "BACKGROUND", "bg")
    pbg:SetAllPoints()
    Skin.border(f.pick)
    f.pick.rows = {}
    f.pick:Hide()
    function f.paintPick()
        paintPick(f)
    end
    f.whoBtn:SetScript("OnClick", function()
        if f.pick:IsShown() then
            return f.pick:Hide()
        end
        f.paintPick()
        f.pick:ClearAllPoints()
        f.pick:SetPoint("TOPLEFT", f.whoBtn, "TOPRIGHT", 4, 0)
        f.pick:Show()
    end)
end

local function protectRule(f)
    if not f.howTouched and f.limited then
        return "keep"
    end
    if f.how == "days" then
        return { days = f.days:GetValue() }
    end
    if f.how == "levels" then
        return { levels = f.levels:GetValue() }
    end
    return nil
end

local function saveProtect(bags, f, n, all)
    local d = Win.db()
    if all and f.where == "some" and not next(f.some) then
        return ns.notice("Choose who to protect it for.")
    end
    f:Hide()
    f.pick:Hide()
    if all then
        Logic.setKeep(d, f.itemID, 0)
        local where = f.where == "some" and f.some or f.where
        Logic.protectWhole(d, f.itemID, where, f.rule(), time(), UnitLevel and UnitLevel("player") or 1)
        return bags.update()
    end
    if d.ignore[f.itemID] == nil then
        Logic.setKeep(d, f.itemID, n)
        return bags.update()
    end
    bags.liftProtection(f.e, f.anchor, function()
        Logic.setKeep(d, f.itemID, n)
    end)
end

local function saveButtons(bags, f)
    local function save(n, all)
        saveProtect(bags, f, n, all)
    end
    f.all = Skin.button(f, "All", 44, 22)
    f.all:SetPoint("LEFT", f.of, "RIGHT", 10, 0)
    f.all:SetScript("OnClick", function()
        save(0, true)
    end)
    f.save = Skin.button(f, "Save", 60, 22)
    f.save:SetPoint("BOTTOMRIGHT", -10, 10)
    f.save:SetScript("OnClick", function()
        save(f.amount:GetValue())
    end)
    f.clear = Skin.button(f, "Unprotect", 76, 22)
    f.clear:SetPoint("RIGHT", f.save, "LEFT", -6, 0)
    f.clear:SetScript("OnClick", function()
        save(0)
    end)
    f.eb:SetScript("OnEnterPressed", function()
        save(f.amount:GetValue())
    end)
    f.eb:SetScript("OnEscapePressed", function()
        f:Hide()
    end)
end

function Win.protectBox(bags)
    if bags.protectBox then
        return bags.protectBox
    end
    local f = Skin.dialog(bags.frame)
    f:SetSize(310, 318)
    f.title:SetText("Protect an amount")
    amountRow(f)
    wholeBox(f)
    choiceGroups(f)
    pickFrame(f)
    function f.rule()
        return protectRule(f)
    end
    saveButtons(bags, f)
    f:Hide()
    bags.protectBox = f
    return f
end

local function loadWhere(f, d, e)
    local where = Logic.protectedWhere(d, e.itemID)
    f.me, f.names, f.some = d.charName, Logic.characterNames(d, d.charName), {}
    if type(where) == "table" then
        for name in pairs(where) do
            f.some[name] = true
        end
        where = "some"
    end
    return where
end

local function howOf(untilAt, untilLevel)
    if untilAt then
        return "days"
    end
    return untilLevel and "levels" or "forever"
end

local function loadHow(f, rec)
    local level = UnitLevel and UnitLevel("player") or 1
    local untilAt, untilLevel = (rec or {}).untilAt, (rec or {}).untilLevel
    f.limited = (untilAt or untilLevel) and true or false
    f.days:SetValue(untilAt and math.ceil(math.max(0, untilAt - time()) / 86400) or 7)
    f.levels:SetValue(untilLevel and (untilLevel - level) or 5)
    return howOf(untilAt, untilLevel)
end

function Api.openProtect(bags, r, anchor)
    local e = r.rec and r.rec.e
    if not e then
        return
    end
    local d = Win.db()
    local f = Win.protectBox(bags)
    f.itemID, f.total, f.e, f.anchor = e.itemID, e.count or 1, e, anchor or r
    f.desc:SetText((e.name or "This item") .. ": protected ones are never sold, mailed or posted.")
    f.of:SetText("of " .. f.total)
    f.amount:SetRange(1, math.max(1, f.total))
    local where = loadWhere(f, d, e)
    f.pick:Hide()
    local how = loadHow(f, Logic.protection(d, e.itemID))
    f.whereGroup.pick(where)
    f.howGroup.pick(how)
    f.howTouched = false
    f.paintChoices()
    f:ClearAllPoints()
    f:SetPoint("RIGHT", anchor or r, anchor and "LEFT" or "RIGHT", -4, 0)
    f:Show()
    f.amount:SetValue(d.keep[e.itemID] or f.total)
    f.eb:SetFocus()
    f.eb:HighlightText()
end

function Win.hideExtras(bags, r)
    for _, b in pairs(bags.extras[r] or {}) do
        b:Hide()
    end
end
