local _, ns = ...
local Skin = {}
ns.Skin = Skin

local BLIZZARD = {
    bg = { 0.08, 0.065, 0.05, 0.97 }, border = { 0.35, 0.29, 0.16, 1 }, accent = { 1, 0.82, 0, 1 },
    text = { 0.94, 0.9, 0.8, 1 }, dim = { 0.6, 0.55, 0.45, 1 },
    rowA = { 0.11, 0.09, 0.07, 1 }, rowB = { 0.09, 0.075, 0.055, 1 }, hover = { 0.2, 0.16, 0.1, 1 },
    header = { 0.16, 0.12, 0.07, 1 }, setrow = { 0.07, 0.2, 0.1, 1 },
    tabOn = { 0.2, 0.15, 0.08, 1 }, tabOff = { 0.1, 0.08, 0.06, 1 }, field = { 0.04, 0.03, 0.02, 1 },
    font = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", fontFlag = "",
}

local style = {}
for k, v in pairs(BLIZZARD) do style[k] = v end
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
    if justify then f:SetJustifyH(justify) end
    texts[#texts + 1] = { f, size, role or "text" }
    return f
end

-- Blizzard-template widgets bring their own font; this puts them in the same one as the rest of the window.
function Skin.font(fs, size, role, keepColor)
    if not fs then return end
    fs:SetFont(style.font, size, style.fontFlag)
    local c = style[role or "text"]
    if not keepColor then fs:SetTextColor(c[1], c[2], c[3], c[4] or 1) end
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
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    return eb
end

function Skin.textBox(parent, w, letters, h)
    local eb = Skin.editBox(parent, w, letters, h)
    eb:SetNumeric(false)
    eb:SetJustifyH("LEFT")
    return eb
end

function Skin.border(frame, role)
    role = role or "border"
    local function line(a, b, w, h)
        local t = Skin.tex(frame, "BORDER", role)
        t:SetPoint(a, frame, a, 0, 0)
        t:SetPoint(b, frame, b, 0, 0)
        if w then t:SetWidth(w) end
        if h then t:SetHeight(h) end
    end
    line("TOPLEFT", "TOPRIGHT", nil, 1)
    line("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
    line("TOPLEFT", "BOTTOMLEFT", 1, nil)
    line("TOPRIGHT", "BOTTOMRIGHT", 1, nil)
end

function Skin.repaint()
    for _, p in ipairs(painted) do setColor(p[1], p[2]) end
    for _, t in ipairs(texts) do
        t[1]:SetFont(style.font, t[2], style.fontFlag)
        local c = style[t[3]]
        if not t[4] then t[1]:SetTextColor(c[1], c[2], c[3], c[4] or 1) end
    end
end

local function skinWidget(kind, w)
    if ns.skinName == "ellesmere" and ns.euiS then
        local S = ns.euiS
        if kind == "button" and S.Button then S.Button(w)
        elseif kind == "check" and S.Checkbox then S.Checkbox(w)
        elseif kind == "edit" and S.EditBox then S.EditBox(w) end
    elseif ns.skinName == "elvui" and ns.elvS then
        local S = ns.elvS
        if kind == "button" and S.HandleButton then S:HandleButton(w)
        elseif kind == "check" and S.HandleCheckBox then S:HandleCheckBox(w)
        elseif kind == "edit" and S.HandleEditBox then S:HandleEditBox(w) end
    end
end

-- Blizzard-template widgets are registered so a skin that arrives later still reaches them.
function Skin.widget(kind, w)
    widgets[#widgets + 1] = { kind, w }
    skinWidget(kind, w)
end

local function copy(c, fallback)
    if type(c) ~= "table" then return fallback end
    return { c[1] or fallback[1], c[2] or fallback[2], c[3] or fallback[3], c[4] or fallback[4] or 1 }
end

local function useEllesmere(S)
    local ok, r, g, b, a = pcall(S.GetPanelColor)
    local panel = ok and { r, g, b, a } or BLIZZARD.bg
    local ar, ag, ab = 0.047, 0.824, 0.616
    if S.GetAccentColor then ar, ag, ab = S.GetAccentColor() end
    style.bg = { panel[1] or 0.05, panel[2] or 0.05, panel[3] or 0.05, math.max(panel[4] or 0.95, 0.9) }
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
        if path then style.font, style.fontFlag = path, flag or "" end
    end
    ns.skinName = "ellesmere"
end

local function useElvUI()
    local ok, E = pcall(function() return unpack(_G.ElvUI) end)
    if not (ok and E and E.GetModule) then return false end
    local S = E:GetModule("Skins")
    local priv = E.private and E.private.skins and E.private.skins.blizzard
    if not (S and priv and priv.enable) then return false end
    local media = E.media or {}
    style.bg = copy(media.backdropfadecolor, { 0.06, 0.06, 0.06, 0.8 })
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
    if media.normFont then style.font, style.fontFlag = media.normFont, "" end
    ns.elvS = S
    ns.skinName = "elvui"
    return true
end

function Skin.detect()
    for k, v in pairs(BLIZZARD) do style[k] = v end
    ns.skinName = "blizzard"
    if ns.euiS then
        useEllesmere(ns.euiS)
    elseif _G.ElvUI then
        useElvUI()
    end
    Skin.repaint()
    for _, w in ipairs(widgets) do skinWidget(w[1], w[2]) end
end

if _G.EllesmereUI and _G.EllesmereUI.RegisterSkin then
    _G.EllesmereUI.RegisterSkin("GoingForASong", function(S)
        ns.euiS = S
        Skin.detect()
    end)
end
