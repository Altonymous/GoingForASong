local _, ns = ...
local Skin = {}
ns.Skin = Skin

local BLIZZARD = {
    bg = { 0.08, 0.065, 0.05, 1 },
    border = { 0.35, 0.29, 0.16, 1 },
    accent = { 1, 0.82, 0, 1 },
    text = { 0.94, 0.9, 0.8, 1 },
    dim = { 0.6, 0.55, 0.45, 1 },
    rowA = { 0.11, 0.09, 0.07, 1 },
    rowB = { 0.09, 0.075, 0.055, 1 },
    hover = { 0.2, 0.16, 0.1, 1 },
    header = { 0.16, 0.12, 0.07, 1 },
    setrow = { 0.07, 0.2, 0.1, 1 },
    tabOn = { 0.2, 0.15, 0.08, 1 },
    tabOff = { 0.1, 0.08, 0.06, 1 },
    field = { 0.04, 0.03, 0.02, 1 },
    away = { 0.35, 0.6, 0.95, 1 },
    awayBg = { 0.06, 0.1, 0.16, 1 },
    font = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",
    fontFlag = "",
}

local style = {}
for k, v in pairs(BLIZZARD) do
    style[k] = v
end
Skin.style = style
ns.skinName = "blizzard"

local painted, texts, widgets = {}, {}, {}

local function setColor(tex, role)
    local c = style[role] or style.bg
    tex:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
end

function Skin.tex(parent, layer, role)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    painted[#painted + 1] = { t, role }
    setColor(t, role)
    return t
end

function Skin.fs(parent, size, role, justify)
    local f = parent:CreateFontString(nil, "OVERLAY")
    f:SetFont(style.font, size, style.fontFlag)
    local c = style[role or "text"]
    f:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    if justify then
        f:SetJustifyH(justify)
    end
    texts[#texts + 1] = { f, size, role or "text" }
    return f
end

function Skin.font(fs, size, role, keepColor)
    if not fs then
        return
    end
    fs:SetFont(style.font, size, style.fontFlag)
    local c = style[role or "text"]
    if not keepColor then
        fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    end
    texts[#texts + 1] = { fs, size, role or "text", keepColor }
end

function Skin.button(parent, label, w, h, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.bg = Skin.tex(b, "BACKGROUND", "header")
    b.bg:SetAllPoints()
    b.text = Skin.fs(b, size or 12, "text", "CENTER")
    b.text:SetPoint("CENTER")
    b.text:SetText(label)
    Skin.border(b)
    return b
end

function Skin.editBox(parent, w, letters, h, rightInset)
    local eb = CreateFrame("EditBox", nil, parent)
    eb:SetSize(w, h or 22)
    eb:SetAutoFocus(false)
    eb:SetNumeric(true)
    eb:SetMaxLetters(letters)
    eb:SetJustifyH("RIGHT")
    eb:SetTextInsets(6, rightInset or 8, 0, 0)
    Skin.font(eb, 14)
    eb.bg = Skin.tex(eb, "BACKGROUND", "field")
    eb.bg:SetAllPoints()
    Skin.border(eb)
    eb:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    eb:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
    end)
    return eb
end

function Skin.textBox(parent, w, letters, h)
    local eb = Skin.editBox(parent, w, letters, h)
    eb:SetNumeric(false)
    eb:SetJustifyH("LEFT")
    return eb
end

function Skin.steps(eb, step)
    local parent = eb:GetParent()
    local h = eb:GetHeight()
    local up = Skin.button(parent, "+", 16, h / 2, 9)
    up:SetPoint("TOPLEFT", eb, "TOPRIGHT", 0, 0)
    local down = Skin.button(parent, "-", 16, h / 2, 9)
    down:SetPoint("BOTTOMLEFT", eb, "BOTTOMRIGHT", 0, 0)
    up:SetScript("OnClick", function()
        step(1)
    end)
    down:SetScript("OnClick", function()
        step(-1)
    end)
    for _, w in ipairs({ eb, up, down }) do
        w:EnableMouseWheel(true)
        w:SetScript("OnMouseWheel", function(_, delta)
            step(delta > 0 and 1 or -1)
        end)
    end
    eb.up, eb.down = up, down
    return up, down
end

function Skin.stepper(parent, w, lo, hi, onChange)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w + 16, 22)
    f.lo, f.hi = lo, hi
    f.eb = Skin.editBox(f, w, #tostring(hi), 22)
    f.eb:SetPoint("LEFT")
    function f.GetValue()
        return math.max(f.lo, math.min(f.hi, tonumber(f.eb:GetText()) or f.lo))
    end
    function f.SetValue(_, n, quiet)
        n = math.max(f.lo, math.min(f.hi, math.floor(tonumber(n) or f.lo)))
        f.eb:SetText(tostring(n))
        if onChange and not quiet then
            onChange(n)
        end
    end
    function f.SetRange(_, a, b)
        f.lo, f.hi = a, b
        f.eb:SetMaxLetters(#tostring(b))
    end
    function f.SetOn(_, on)
        f.on = on
        f:SetAlpha(on and 1 or 0.4)
        for _, w2 in ipairs({ f.eb, f.up, f.down }) do
            w2:EnableMouse(on)
        end
        if not on then
            f.eb:ClearFocus()
        end
    end
    local function step(d)
        if f.on ~= false then
            f:SetValue(f.GetValue() + d)
        end
    end
    f.up, f.down = Skin.steps(f.eb, step)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta)
        step(delta > 0 and 1 or -1)
    end)
    f.eb:SetScript("OnTextChanged", function(self, byUser)
        if byUser and onChange then
            onChange(f.GetValue())
        end
    end)
    f.eb:SetScript("OnEditFocusLost", function()
        f:SetValue(f.GetValue())
    end)
    return f
end

local EUI_ARROW = "Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-arrow-left.png"
local TURN = { left = 0, right = math.pi, down = math.pi / 2, up = -math.pi / 2 }
local GLYPH = { left = "<", right = ">", down = "v", up = "^" }
function Skin.arrow(parent, size)
    local a = {}
    if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("EllesmereUI") then
        a.tex = parent:CreateTexture(nil, "OVERLAY")
        a.tex:SetSize(size, size)
        a.tex:SetTexture(EUI_ARROW)
        a.tex:SetAlpha(0.4)
        a.region = a.tex
    else
        a.fs = Skin.fs(parent, 13, "dim", "CENTER")
        a.fs:SetSize(size + 8, size + 8)
        a.region = a.fs
    end
    function a.Point(dir)
        a.dir = dir
        if a.tex then
            a.tex:SetRotation(TURN[dir])
        else
            a.fs:SetText(GLYPH[dir])
        end
    end
    function a.Lit(on)
        if a.tex then
            a.tex:SetAlpha(on and 0.9 or 0.4)
        end
    end
    return a
end

function Skin.dropdown(parent, w, choices, onPick)
    local ITEM = 20
    local b = Skin.button(parent, "", w, 22, 11)
    b.text:ClearAllPoints()
    b.text:SetPoint("LEFT", 6, 0)
    b.text:SetPoint("RIGHT", -16, 0)
    b.text:SetJustifyH("LEFT")
    b.arrow = Skin.fs(b, 10, "dim", "RIGHT")
    b.arrow:SetPoint("RIGHT", -6, 0)
    b.arrow:SetText("v")
    local menu = CreateFrame("Frame", nil, b)
    menu:SetFrameStrata("DIALOG")
    menu:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -1)
    menu:SetSize(w, #choices * ITEM + 2)
    menu:EnableMouse(true)
    local bg = Skin.tex(menu, "BACKGROUND", "bg")
    bg:SetAllPoints()
    Skin.border(menu)
    b.menu, b.items, b.choices = menu, {}, choices
    for i, c in ipairs(choices) do
        local it = CreateFrame("Button", nil, menu)
        it:SetSize(w - 2, ITEM)
        it:SetPoint("TOPLEFT", 1, -1 - (i - 1) * ITEM)
        it.hl = Skin.tex(it, "BACKGROUND", "hover")
        it.hl:SetAllPoints()
        it.hl:Hide()
        it.text = Skin.fs(it, 11, "text", "LEFT")
        it.text:SetPoint("LEFT", 6, 0)
        it.text:SetText(c[2])
        it:SetScript("OnEnter", function()
            it.hl:Show()
        end)
        it:SetScript("OnLeave", function()
            it.hl:Hide()
        end)
        it:SetScript("OnClick", function()
            menu:Hide()
            b:SetValue(c[1])
            if onPick then
                onPick(c[1])
            end
        end)
        b.items[i] = it
    end
    menu:Hide()
    b:SetScript("OnClick", function()
        menu:SetShown(not menu:IsShown())
    end)
    b:SetScript("OnHide", function()
        menu:Hide()
    end)
    function b.SetValue(_, v)
        b.value = v
        local label = choices[1] and choices[1][2] or ""
        for _, c in ipairs(choices) do
            if c[1] == v then
                label = c[2]
            end
        end
        b.text:SetText(label)
    end
    function b.GetValue()
        return b.value
    end
    function b.SetOn(_, on)
        b:SetEnabled(on)
        if not on then
            menu:Hide()
        end
    end
    return b
end

function Skin.radio(parent, label, w)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w or 150, 18)
    b.ring = Skin.tex(b, "BORDER", "border")
    b.ring:SetSize(12, 12)
    b.ring:SetPoint("LEFT", 0, 0)
    b.dot = Skin.tex(b, "ARTWORK", "text")
    b.dot:SetSize(6, 6)
    b.dot:SetPoint("CENTER", b.ring, "CENTER")
    b.text = Skin.fs(b, 12, "text", "LEFT")
    b.text:SetPoint("LEFT", b.ring, "RIGHT", 6, 0)
    b.text:SetText(label)
    function b.SetChecked(_, on)
        b.checked = on and true or false
        b.dot:SetShown(on and true or false)
    end
    function b.GetChecked()
        return b.checked
    end
    b:SetChecked(false)
    return b
end

function Skin.radioGroup(buttons, onPick)
    local g = { buttons = buttons }
    function g.pick(key)
        g.value = key
        for _, b in ipairs(buttons) do
            b:SetChecked(b.key == key)
        end
        if onPick then
            onPick(key)
        end
    end
    for _, b in ipairs(buttons) do
        b:SetScript("OnClick", function()
            g.pick(b.key)
        end)
    end
    return g
end

function Skin.border(frame, role)
    role = role or "border"
    local function line(a, b, w, h)
        local t = Skin.tex(frame, "BORDER", role)
        t:SetPoint(a, frame, a, 0, 0)
        t:SetPoint(b, frame, b, 0, 0)
        if w then
            t:SetWidth(w)
        end
        if h then
            t:SetHeight(h)
        end
    end
    line("TOPLEFT", "TOPRIGHT", nil, 1)
    line("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
    line("TOPLEFT", "BOTTOMLEFT", 1, nil)
    line("TOPRIGHT", "BOTTOMRIGHT", 1, nil)
end

function Skin.tip(owner, text, sub)
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(text)
    if sub then
        GameTooltip:AddLine(sub, 1, 1, 1, true)
    end
    GameTooltip:Show()
end

function Skin.framedIcon(b)
    b.edge = b:CreateTexture(nil, "BORDER")
    b.edge:SetAllPoints()
    b.edge:SetColorTexture(0.25, 0.25, 0.25, 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return b
end

function Skin.bagSlot(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(30, 30)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    Skin.framedIcon(b)
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.count:SetPoint("BOTTOMRIGHT", -2, 2)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.15)
    return b
end

function Skin.slotBar(f)
    local bar = CreateFrame("Frame", nil, f)
    bar:SetHeight(42)
    bar:SetFrameLevel((f:GetFrameLevel() or 1) + 30)
    bar.bg = Skin.tex(bar, "BACKGROUND", "bg")
    bar.bg:SetAllPoints()
    Skin.border(bar)
    return bar
end

function Skin.footButton(parent, label, height)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(height)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(1, 1, 1, 0.06)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.1)
    b.text = Skin.fs(b, 12, "text", "CENTER")
    b.text:SetPoint("CENTER")
    b.text:SetText(label)
    b:SetWidth(b.text:GetStringWidth() + 20)
    return b
end

function Skin.panel(f)
    f:EnableMouse(true)
    local bg = Skin.tex(f, "BACKGROUND", "bg")
    bg:SetAllPoints()
    Skin.border(f)
    return bg
end

function Skin.accentLine(p)
    local line = Skin.tex(p, "BORDER", "accent")
    line:SetPoint("TOPLEFT")
    line:SetPoint("TOPRIGHT")
    line:SetHeight(2)
    line:SetAlpha(0.6)
    return line
end

function Skin.dialog(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetFrameStrata("DIALOG")
    Skin.panel(f)
    f.title = Skin.fs(f, 13, "text", "LEFT")
    f.title:SetPoint("TOPLEFT", 12, -10)
    return f
end

function Skin.window(f, minW, minH, maxW, maxH)
    f:SetMovable(true)
    f:SetResizable(true)
    f:SetClampedToScreen(true)
    if f.SetResizeBounds then
        f:SetResizeBounds(minW, minH, maxW, maxH)
    elseif f.SetMinResize then
        f:SetMinResize(minW, minH)
    end
    f.bg = Skin.panel(f)
end

function Skin.titleBar(f, height)
    local top = CreateFrame("Frame", nil, f)
    top:SetPoint("TOPLEFT", 1, -1)
    top:SetPoint("TOPRIGHT", -1, -1)
    top:SetHeight(height)
    top:EnableMouse(true)
    top:RegisterForDrag("LeftButton", "RightButton")
    return top
end

function Skin.sizeGrip(f)
    local sizer = CreateFrame("Button", nil, f)
    sizer:SetSize(16, 16)
    sizer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
    sizer:SetFrameLevel((f:GetFrameLevel() or 1) + 20)
    sizer:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    sizer:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    return sizer
end

function Skin.repaint()
    for _, p in ipairs(painted) do
        setColor(p[1], p[2])
    end
    for _, t in ipairs(texts) do
        t[1]:SetFont(style.font, t[2], style.fontFlag)
        local c = style[t[3]]
        if not t[4] then
            t[1]:SetTextColor(c[1], c[2], c[3], c[4] or 1)
        end
    end
end

local function skinWidget(kind, w)
    if ns.skinName == "ellesmere" and ns.euiS then
        local S = ns.euiS
        if kind == "button" and S.Button then
            S.Button(w)
        elseif kind == "check" and S.Checkbox then
            S.Checkbox(w)
        elseif kind == "edit" and S.EditBox then
            S.EditBox(w)
        end
    elseif ns.skinName == "elvui" and ns.elvS then
        local S = ns.elvS
        if kind == "button" and S.HandleButton then
            S:HandleButton(w)
        elseif kind == "check" and S.HandleCheckBox then
            S:HandleCheckBox(w)
        elseif kind == "edit" and S.HandleEditBox then
            S:HandleEditBox(w)
        end
    end
end

function Skin.widget(kind, w)
    widgets[#widgets + 1] = { kind, w }
    skinWidget(kind, w)
end

local function copy(c, fallback)
    if type(c) ~= "table" then
        return fallback
    end
    return { c[1] or fallback[1], c[2] or fallback[2], c[3] or fallback[3], c[4] or fallback[4] or 1 }
end

local function useEllesmere(S)
    local ok, r, g, b, a = pcall(S.GetPanelColor)
    local panel = ok and { r, g, b, a } or BLIZZARD.bg
    local ar, ag, ab = 0.047, 0.824, 0.616
    if S.GetAccentColor then
        ar, ag, ab = S.GetAccentColor()
    end
    style.bg = { panel[1] or 0.05, panel[2] or 0.05, panel[3] or 0.05, 1 }
    style.border = { 0.16, 0.18, 0.2, 1 }
    style.accent = { ar, ag, ab, 1 }
    style.text = { 0.88, 0.9, 0.93, 1 }
    style.dim = { 0.55, 0.6, 0.66, 1 }
    style.rowA, style.rowB = { 0.06, 0.07, 0.08, 1 }, { 0.05, 0.055, 0.065, 1 }
    style.hover = { 0.1, 0.12, 0.14, 1 }
    style.header = { 0.09, 0.1, 0.12, 1 }
    style.setrow = { 0.05, 0.15, 0.12, 1 }
    style.tabOn, style.tabOff = { 0.08, 0.1, 0.12, 1 }, { 0.05, 0.06, 0.07, 1 }
    style.field = { 0.02, 0.02, 0.02, 1 }
    if S.GetFont then
        local path, flag = S.GetFont()
        if path then
            style.font, style.fontFlag = path, flag or ""
        end
    end
    ns.skinName = "ellesmere"
end

local function useElvUI()
    local ok, E = pcall(function()
        return unpack(_G.ElvUI)
    end)
    if not (ok and E and E.GetModule) then
        return false
    end
    local S = E:GetModule("Skins")
    local priv = E.private and E.private.skins and E.private.skins.blizzard
    if not (S and priv and priv.enable) then
        return false
    end
    local media = E.media or {}
    style.bg = copy(media.backdropfadecolor, { 0.06, 0.06, 0.06, 1 })
    style.bg[4] = 1
    style.border = copy(media.bordercolor, { 0.1, 0.1, 0.1, 1 })
    style.accent = copy(media.rgbvaluecolor, { 0.4, 0.6, 0.9, 1 })
    style.text = { 0.9, 0.9, 0.9, 1 }
    style.dim = { 0.6, 0.6, 0.6, 1 }
    style.rowA, style.rowB = { 0.1, 0.1, 0.1, 0.9 }, { 0.08, 0.08, 0.08, 0.9 }
    style.hover = { 0.16, 0.16, 0.16, 1 }
    style.header = { 0.12, 0.12, 0.12, 1 }
    style.setrow = { 0.07, 0.18, 0.1, 1 }
    style.tabOn, style.tabOff = { 0.14, 0.14, 0.14, 1 }, { 0.08, 0.08, 0.08, 1 }
    style.field = { 0.04, 0.04, 0.04, 1 }
    if media.normFont then
        style.font, style.fontFlag = media.normFont, ""
    end
    ns.elvS = S
    ns.skinName = "elvui"
    return true
end

function Skin.detect()
    for k, v in pairs(BLIZZARD) do
        style[k] = v
    end
    ns.skinName = "blizzard"
    if ns.euiS then
        useEllesmere(ns.euiS)
    elseif _G.ElvUI then
        useElvUI()
    end
    Skin.repaint()
    for _, w in ipairs(widgets) do
        skinWidget(w[1], w[2])
    end
end

if _G.EllesmereUI and _G.EllesmereUI.RegisterSkin then
    _G.EllesmereUI.RegisterSkin("GoingForASong", function(S)
        ns.euiS = S
        Skin.detect()
    end)
end
