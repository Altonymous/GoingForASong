local _, ns = ...
local Skin = ns.Skin

local function style()
    return Skin.style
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

local DROPDOWN_ITEM = 20

local function dropdownItem(b, menu, w, i, c, onPick)
    local it = CreateFrame("Button", nil, menu)
    it:SetSize(w - 2, DROPDOWN_ITEM)
    it:SetPoint("TOPLEFT", 1, -1 - (i - 1) * DROPDOWN_ITEM)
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
    return it
end

function Skin.dropdown(parent, w, choices, onPick)
    local b = Skin.button(parent, "", w, 22, 11)
    b.text:ClearAllPoints()
    b.text:SetPoint("LEFT", 6, 0)
    b.text:SetPoint("RIGHT", -16, 0)
    b.text:SetJustifyH("LEFT")
    b.arrow = Skin.arrow(b, 12)
    b.arrow.region:SetPoint("RIGHT", -6, 0)
    b.arrow.Point("down")
    local menu = CreateFrame("Frame", nil, UIParent)
    menu:SetFrameStrata("DIALOG")
    menu:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -1)
    menu:SetSize(w, #choices * DROPDOWN_ITEM + 2)
    menu:EnableMouse(true)
    local bg = Skin.tex(menu, "BACKGROUND", "bg")
    bg:SetAllPoints()
    Skin.border(menu)
    b.menu, b.items, b.choices = menu, {}, choices
    for i, c in ipairs(choices) do
        b.items[i] = dropdownItem(b, menu, w, i, c, onPick)
    end
    menu:Hide()
    menu:SetScript("OnShow", function()
        menu:SetScale((b:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1))
        b.arrow.Point("up")
    end)
    menu:SetScript("OnHide", function()
        b.arrow.Point("down")
    end)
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

local EUI_CLOSE = "Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-close.png"
local HIT = Skin.HEADER.CLOSE

local function euiLoaded()
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("EllesmereUI") or false
end

function Skin.tip(owner, header, description, extra)
    GameTooltip:SetOwner(owner, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    local side = owner.tipSide or "below"
    if side == "right" then
        GameTooltip:SetPoint("TOPLEFT", owner, "TOPRIGHT", 4, 0)
    elseif side == "left" then
        GameTooltip:SetPoint("TOPRIGHT", owner, "TOPLEFT", -4, 0)
    elseif side == "above" then
        GameTooltip:SetPoint("BOTTOMRIGHT", owner, "TOPRIGHT", 0, 4)
    else
        GameTooltip:SetPoint("TOPRIGHT", owner, "BOTTOMRIGHT", 0, -4)
    end
    local a = style().accent
    GameTooltip:AddLine(header, a[1], a[2], a[3])
    if description and description ~= "" then
        GameTooltip:AddLine(description, 1, 1, 1, true)
    end
    for _, l in ipairs(extra or {}) do
        GameTooltip:AddLine(l[1], l[2], l[3], l[4], true)
    end
    GameTooltip:Show()
end

function Skin.tipOn(owner, header, description)
    owner:SetScript("OnEnter", function(self)
        Skin.tip(self, self.tipTitle or header, self.tipText or description)
    end)
    owner:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

function Skin.closeButton(parent, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(HIT, HIT)
    b.eui = euiLoaded()
    if b.eui then
        b.icon = b:CreateTexture(nil, "OVERLAY")
        b.icon:SetSize(16, 16)
        b.icon:SetPoint("CENTER")
        b.icon:SetTexture(EUI_CLOSE)
        b.icon:SetAlpha(0.7)
        b.glyph = b.icon
    else
        b.label = Skin.fs(b, 22, "dim", "CENTER")
        b.label:SetAllPoints()
        b.label:SetText("\195\151")
    end
    b.tipTitle, b.tipText = "Close", "Closes this window."
    b:SetScript("OnEnter", function(self)
        if self.eui then
            self.icon:SetAlpha(0.9)
        end
        Skin.tip(self, self.tipTitle, self.tipText)
    end)
    b:SetScript("OnLeave", function(self)
        if self.eui then
            self.icon:SetAlpha(0.7)
        end
        GameTooltip:Hide()
    end)
    if onClick then
        b:SetScript("OnClick", onClick)
    end
    return b
end

local EDGES = {
    { "TOPLEFT", "TOPRIGHT", nil, 1 },
    { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
    { "TOPLEFT", "BOTTOMLEFT", 1, nil },
    { "TOPRIGHT", "BOTTOMRIGHT", 1, nil },
}

local function searchEdges(box)
    local edge = CreateFrame("Frame", nil, box)
    edge:SetAllPoints()
    for _, side in ipairs(EDGES) do
        local t = edge:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(0.25, 0.25, 0.25, 1)
        t:SetPoint(side[1])
        t:SetPoint(side[2])
        if side[3] then
            t:SetWidth(side[3])
        else
            t:SetHeight(side[4])
        end
    end
end

local function clearButton(box)
    local clear = CreateFrame("Button", nil, box)
    if euiLoaded() then
        clear:SetSize(22, 22)
        clear:SetPoint("RIGHT", box, "RIGHT", -2, 0)
        clear.icon = Skin.fs(clear, 14, "text", "CENTER")
        clear.icon:SetPoint("CENTER", 0, 1)
        clear.icon:SetText("x")
        clear.icon:SetTextColor(0.8, 0.8, 0.8)
    else
        clear:SetSize(16, 16)
        clear:SetPoint("RIGHT", box, "RIGHT", -6, 0)
        clear.icon = clear:CreateTexture(nil, "ARTWORK")
        clear.icon:SetAllPoints()
        clear.icon:SetTexture("Interface\\FriendsFrame\\ClearBroadcastIcon")
    end
    clear.icon:SetAlpha(0.6)
    clear:SetScript("OnEnter", function(self)
        self.icon:SetAlpha(1)
    end)
    clear:SetScript("OnLeave", function(self)
        self.icon:SetAlpha(0.6)
    end)
    clear:Hide()
    return clear
end

local function paintSearch(box)
    local empty = (box:GetText() or "") == ""
    box.hint:SetShown(empty and not box:HasFocus())
    box.clear:SetShown(box:HasFocus() or not empty)
end

local function searchScripts(box)
    box.clear:SetScript("OnClick", function()
        box:SetText("")
        box:ClearFocus()
        paintSearch(box)
        if box.onChange then
            box.onChange(box, true)
        end
    end)
    box:SetScript("OnEditFocusGained", paintSearch)
    box:SetScript("OnEditFocusLost", paintSearch)
    box:SetScript("OnTextChanged", function(self, byUser)
        paintSearch(self)
        if self.onChange then
            self.onChange(self, byUser)
        end
    end)
    box:SetScript("OnEscapePressed", function(self)
        if self.escapeClears == true then
            self.clear:GetScript("OnClick")(self.clear)
        else
            self:ClearFocus()
        end
    end)
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if self.onEnter then
            self.onEnter(self)
        end
    end)
end

function Skin.searchBox(parent, width, hint, height)
    local h = height or 24
    local size = h >= 30 and 14 or 12
    local box = CreateFrame("EditBox", nil, parent)
    box:SetSize(width, h)
    box:SetAutoFocus(false)
    box.bg = box:CreateTexture(nil, "BACKGROUND")
    box.bg:SetAllPoints()
    box.bg:SetColorTexture(0.02, 0.02, 0.02, 1)
    searchEdges(box)
    box.hint = Skin.fs(box, size, "dim", "LEFT")
    box.hint:SetPoint("LEFT", box, "LEFT", 8, 0)
    box.hint:SetText(hint)
    box.hint:SetTextColor(0.4, 0.4, 0.4)
    box.clear = clearButton(box)
    box:SetTextInsets(8, 26, 0, 0)
    Skin.font(box, size, "text")
    searchScripts(box)
    return box
end

function Skin.emptyState(parent, headline, line)
    local f = CreateFrame("Frame", nil, parent)
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -12)
    f:SetPoint("RIGHT", parent, "RIGHT", -12, 0)
    f:SetHeight(44)
    f.head = Skin.fs(f, 16, "accent", "LEFT")
    f.head:SetPoint("TOPLEFT")
    f.head:SetPoint("RIGHT")
    f.head.headline = true
    f.line = Skin.fs(f, 13, "dim", "LEFT")
    f.line:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 0, -6)
    f.line:SetPoint("RIGHT")
    f.line:SetWordWrap(true)
    function f.Set(text, sub)
        f.head:SetText(text or "")
        f.line:SetText(sub or "")
    end
    f.Set(headline, line)
    f:Hide()
    return f
end
