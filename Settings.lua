local _, ns = ...
local Skin = ns.Skin

local PAD, W, ROW, HEAD = 12, 340, 26, 24
local NUM_W, CHOICE_W = 52, 96

local SECTIONS = ns.SETTINGS

local function opts()
    return ns.db().opts
end
local function store(row)
    return row.account and ns.db() or opts()
end

local function changed()
    if ns.applyMinimap then
        ns.applyMinimap()
    end
    if ns.applyScale then
        ns.applyScale()
    end
    if ns.activity then
        ns.activity.applyGames()
    end
    if ns.bags.frame and ns.bags.frame:IsShown() then
        ns.updateBags()
    end
    if ns.settingsPanel then
        ns.settingsPanel.paint()
    end
    for _, v in ipairs(ns.placeSettings or {}) do
        v.paint()
    end
end

local function tipOn(w, title, tip)
    w:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(title)
        if tip then
            GameTooltip:AddLine(tip, 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    w:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

local function numKey(row, o)
    return type(row.num) == "function" and row.num(o) or row.num
end

local function numMax(row, o)
    return type(row.max) == "function" and row.max(o) or row.max
end

local function textRow(parent, row, y, width)
    local t = Skin.fs(parent, 11, "dim", "LEFT")
    t:SetPoint("TOPLEFT", 8, y - 6)
    t:SetWidth(width - 16)
    t:SetText(row.text)
    return function() end, {}
end

local function buttonRow(parent, row, y)
    local b = Skin.button(parent, row.button, 170, 22, 12)
    b:SetPoint("TOPLEFT", 8, y - 1)
    b:SetScript("OnClick", function()
        row.onClick()
    end)
    tipOn(b, row.button, row.tip)
    return function(_, on)
        b:SetAlpha(on and 1 or 0.4)
        b:EnableMouse(on)
    end, { button = b }
end

local function rowCheck(parent, row, x, y)
    local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    c:SetSize(24, 24)
    c:SetPoint("TOPLEFT", x - 4, y)
    Skin.widget("check", c)
    c:SetScript("OnClick", function(self)
        local on = self:GetChecked() and true or false
        if row.invert then
            on = not on
        end
        store(row)[row.check] = on
        changed()
        if row.onChange then
            row.onChange(on)
        end
    end)
    tipOn(c, row.label, row.tip)
    return c
end

local function rowChoice(parent, row, right, y)
    local cw = row.choice.wide and 110 or CHOICE_W
    local d = Skin.dropdown(parent, cw, row.choice, function(v)
        store(row)[row.choice.key] = v
        changed()
    end)
    d:SetPoint("TOPRIGHT", parent, "TOPRIGHT", right, y - 1)
    tipOn(d, row.label, row.tip)
    return d, right - cw - 6
end

local function rowName(parent, row, right, y)
    local eb = Skin.textBox(parent, 130, 40, 22)
    eb:SetPoint("TOPRIGHT", parent, "TOPRIGHT", right, y - 1)
    local function save(self)
        store(row)[row.name] = (self:GetText() or ""):match("^%s*(.-)%s*$")
        changed()
    end
    eb:SetScript("OnEnterPressed", function(self)
        save(self)
        self:ClearFocus()
    end)
    eb:SetScript("OnEditFocusLost", save)
    tipOn(eb, row.label, row.tip)
    return eb
end

local function rowNum(parent, row, right, y)
    local o = store(row)
    local st = Skin.stepper(parent, NUM_W, row.min or 0, numMax(row, o), function(n)
        local s2 = store(row)
        s2[numKey(row, s2)] = n
        changed()
    end)
    st:SetPoint("TOPRIGHT", parent, "TOPRIGHT", right, y - 1)
    return st
end

local function paintCheck(row, w, s, on)
    local v = s[row.check] and true or false
    if row.invert then
        v = not v
    end
    w.check:SetChecked(v)
    w.check:SetEnabled(on)
end

local function paintNum(row, w, s, on)
    w.num:SetRange(row.min or 0, numMax(row, s))
    if not (w.num.eb.HasFocus and w.num.eb:HasFocus()) then
        w.num:SetValue(s[numKey(row, s)], true)
    end
    w.num:SetOn(on)
end

local function rowPainter(row, w)
    return function(_, on)
        local s = store(row)
        if w.check then
            paintCheck(row, w, s, on)
        end
        if w.choice then
            w.choice:SetValue(s[row.choice.key])
            w.choice:SetOn(on)
        end
        if w.name and not (w.name.HasFocus and w.name:HasFocus()) then
            w.name:SetText(s[row.name] or "")
            w.name:EnableMouse(on)
        end
        if w.num then
            paintNum(row, w, s, on)
        end
        w.label:SetAlpha(on and 1 or 0.4)
    end
end

local function buildRow(parent, row, y, width)
    if row.text then
        return textRow(parent, row, y, width)
    end
    if row.button then
        return buttonRow(parent, row, y)
    end
    local w = {}
    local x = 8
    if row.check then
        w.check = rowCheck(parent, row, x, y)
        x = x + 22
    end
    local l = Skin.fs(parent, 12, "text", "LEFT")
    l:SetPoint("TOPLEFT", x, y - 6)
    l:SetText(row.label)
    w.label = l
    local right = -8
    if row.choice then
        w.choice, right = rowChoice(parent, row, right, y)
    end
    if row.name then
        w.name = rowName(parent, row, right, y)
    end
    if row.num then
        w.num = rowNum(parent, row, right, y)
    end
    local stop = w.num or w.name or w.choice
    l:SetPoint("RIGHT", stop or parent, stop and "LEFT" or "RIGHT", -6, 0)
    l:SetWordWrap(false)
    return rowPainter(row, w), w
end

local function buildSection(p, sec)
    local body = CreateFrame("Frame", nil, p)
    body:SetPoint("LEFT", p, "LEFT", PAD, 0)
    body:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
    local width = W - 2 * PAD
    local painters, y = {}, 0
    sec.widgets = {}
    for _, row in ipairs(sec.rows) do
        if row.box then
            local box = CreateFrame("Frame", nil, body)
            box:SetPoint("TOPLEFT", body, "TOPLEFT", 16, y - 2)
            box:SetPoint("RIGHT", body, "RIGHT", 0, 0)
            box:SetHeight(#row.rows * ROW + 6)
            Skin.border(box)
            local inner = {}
            for i, r in ipairs(row.rows) do
                local paint, w = buildRow(box, r, -4 - (i - 1) * ROW, width - 16)
                inner[i] = paint
                sec.widgets[#sec.widgets + 1] = { row = r, w = w, box = box }
            end
            painters[#painters + 1] = function(o)
                local on = row.box(o) and true or false
                box:SetAlpha(on and 1 or 0.5)
                for _, paint in ipairs(inner) do
                    paint(o, on)
                end
            end
            y = y - #row.rows * ROW - 10
        else
            local paint, w = buildRow(body, row, y, width)
            painters[#painters + 1] = function(o)
                paint(o, true)
            end
            sec.widgets[#sec.widgets + 1] = { row = row, w = w }
            y = y - ROW
        end
    end
    body:SetHeight(-y + 4)
    sec.body, sec.paint = body, function(o)
        for _, f in ipairs(painters) do
            f(o)
        end
    end
    local head = CreateFrame("Button", nil, p)
    head:SetHeight(HEAD)
    head:SetPoint("LEFT", p, "LEFT", PAD, 0)
    head:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
    head.text = Skin.fs(head, 13, "accent", "LEFT")
    head.text:SetPoint("LEFT", 0, 0)
    sec.head = head
end

local function placeSection(p, sec, open, y)
    sec.head:ClearAllPoints()
    sec.head:SetPoint("TOPLEFT", p, "TOPLEFT", PAD, y)
    sec.head:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
    sec.head.text:SetText((open and "v  " or ">  ") .. sec.title)
    y = y - HEAD
    sec.body:ClearAllPoints()
    sec.body:SetPoint("TOPLEFT", p, "TOPLEFT", PAD, y)
    sec.body:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
    sec.body:SetShown(open)
    if open then
        y = y - sec.body:GetHeight() - 4
    end
    return y
end

local function layoutPanel(p)
    local y = -PAD - 30
    for _, sec in ipairs(SECTIONS) do
        sec.head:SetShown(not sec.place)
        if sec.place then
            sec.body:Hide()
        end
    end
    for i, sec in ipairs(SECTIONS) do
        if not sec.place then
            y = placeSection(p, sec, p.open == i, y)
        end
    end
end

local function panel()
    if ns.settingsPanel then
        return ns.settingsPanel
    end
    local bags = ns.bags
    local p = CreateFrame("Frame", "GoingForASongSettingsPanel", bags.frame)
    p:SetWidth(W)
    p:SetPoint("TOPLEFT", bags.frame, "TOPRIGHT", 4, 0)
    p:SetPoint("BOTTOMLEFT", bags.frame, "BOTTOMRIGHT", 4, 0)
    p:SetFrameLevel((bags.frame:GetFrameLevel() or 1) + 30)
    Skin.panel(p)
    Skin.accentLine(p)
    p.title = Skin.fs(p, 15, "text", "LEFT")
    p.title:SetPoint("TOPLEFT", PAD, -PAD)
    p.title:SetText("Settings")
    p.close = Skin.button(p, "Close", 60, 22)
    p.close:SetPoint("TOPRIGHT", -PAD, -PAD + 4)
    p.close:SetScript("OnClick", function()
        p:Hide()
    end)
    p.open = 1
    for i, sec in ipairs(SECTIONS) do
        buildSection(p, sec)
        sec.head:SetScript("OnClick", function()
            p.open = (p.open == i) and 0 or i
            p.layout()
        end)
    end
    function p.layout()
        layoutPanel(p)
    end
    function p.paint()
        local o = opts()
        for _, sec in ipairs(SECTIONS) do
            sec.paint(o)
        end
    end
    p:SetScript("OnShow", function()
        p.layout()
        p.paint()
    end)
    p:Hide()
    ns.settingsPanel = p
    return p
end
ns.settingsPanelBuild = panel

function ns.settingsInto(parent, place)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    holder:SetSize(W, 10)
    local view = { frame = holder, sections = {} }
    local y = -PAD
    for _, sec in ipairs(SECTIONS) do
        if sec.place == place then
            local mine = setmetatable({}, { __index = sec })
            buildSection(holder, mine)
            mine.head:SetPoint("TOPLEFT", holder, "TOPLEFT", PAD, y)
            mine.head.text:SetText(sec.title)
            y = y - HEAD
            mine.body:SetPoint("TOPLEFT", holder, "TOPLEFT", PAD, y)
            y = y - mine.body:GetHeight() - 8
            view.sections[#view.sections + 1] = mine
        end
    end
    function view.paint()
        local o = opts()
        for _, sec in ipairs(view.sections) do
            sec.paint(o)
        end
    end
    holder:SetScript("OnShow", view.paint)
    ns.placeSettings = ns.placeSettings or {}
    ns.placeSettings[#ns.placeSettings + 1] = view
    return view
end

function ns.toggleSettings()
    if not ns.bags.frame then
        return
    end
    local p = panel()
    p:SetShown(not p:IsShown())
end
