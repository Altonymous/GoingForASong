local _, ns = ...
local Skin = ns.Skin

-- The one call-to-action for panels attached to a window's right edge: a square button with the
-- addon's icon just outside the window, and the panel beside it with the same icon, its title and a close.
local SidePanel = {}
ns.SidePanel = SidePanel

local ICON = "Interface\\AddOns\\GoingForASong\\Media\\icon.png"
local BTN, ICON_SIZE, GAP, TOP, HEAD, SLIDE = 36, 24, 2, -40, 30, 0.15

SidePanel.BUTTON, SidePanel.HEAD = BTN, HEAD

local function outline(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints()
    Skin.border(f, "accent")
    f:Hide()
    return f
end

-- o: host, width, title, tip, buttonName, panelName, onToggle(open)
function SidePanel.new(o)
    local sp = { open = false, width = o.width }
    local b = CreateFrame("Button", o.buttonName, o.host)
    b:SetSize(BTN, BTN)
    b:SetPoint("TOPLEFT", o.host, "TOPRIGHT", GAP, TOP)
    b.bg = Skin.tex(b, "BACKGROUND", "header")
    b.bg:SetAllPoints()
    b.active = Skin.tex(b, "BORDER", "tabOn")
    b.active:SetAllPoints()
    b.active:Hide()
    Skin.border(b)
    b.glow = outline(b)
    b.icon = b:CreateTexture(nil, "OVERLAY")
    b.icon:SetSize(ICON_SIZE, ICON_SIZE)
    b.icon:SetPoint("CENTER")
    b.icon:SetTexture(ICON)
    b:SetScript("OnClick", function() o.onToggle(not sp.open) end)
    b:SetScript("OnEnter", function(self)
        self.glow:Show()
        -- up and to the right, so it never covers the window it belongs to
        GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
        GameTooltip:AddLine(o.title, 1, 1, 1)
        GameTooltip:AddLine(o.tip, 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        self.glow:SetShown(sp.open)
        GameTooltip:Hide()
    end)
    b:Hide()

    local p = CreateFrame("Frame", o.panelName, o.host)
    p:SetWidth(1)
    -- also puts back a panel another view borrowed
    function sp.anchor()
        p:ClearAllPoints()
        p:SetPoint("TOPLEFT", o.host, "TOPRIGHT", 2 * GAP + BTN, 0)
        p:SetPoint("BOTTOMLEFT", o.host, "BOTTOMRIGHT", 2 * GAP + BTN, 0)
    end
    sp.anchor()
    p:SetClipsChildren(true)
    p:EnableMouse(true)
    p:Hide()
    local bg = Skin.tex(p, "BACKGROUND", "bg")
    bg:SetAllPoints()
    Skin.border(p)
    p.headIcon = p:CreateTexture(nil, "OVERLAY")
    p.headIcon:SetSize(18, 18)
    p.headIcon:SetPoint("TOPLEFT", 8, -(HEAD - 18) / 2)
    p.headIcon:SetTexture(ICON)
    p.title = Skin.fs(p, 13, "text", "LEFT")
    p.title:SetPoint("LEFT", p.headIcon, "RIGHT", 6, 0)
    p.title:SetText(o.title)
    p.close = Skin.button(p, "–", 22, 20, 14)
    p.close:SetPoint("TOPLEFT", p, "TOPLEFT", o.width - 8 - 22, -(HEAD - 20) / 2)
    p.close:SetScript("OnClick", function() o.onToggle(false) end)
    local rule = Skin.tex(p, "BORDER", "border")
    rule:SetPoint("TOPLEFT", 1, -HEAD)
    rule:SetPoint("TOPRIGHT", -1, -HEAD)
    rule:SetHeight(1)

    sp.button, sp.panel = b, p

    local function slide(open)
        p.target = open and o.width or 1
        if open then p:Show() end
        p:SetScript("OnUpdate", function(self, elapsed)
            local w = self:GetWidth()
            local step = (o.width / SLIDE) * elapsed
            w = open and math.min(self.target, w + step) or math.max(1, w - step)
            self:SetWidth(w)
            if w == self.target then
                self:SetScript("OnUpdate", nil)
                if not open then self:Hide() end
            end
        end)
    end

    -- Draws the button and slides the panel to match open; the owner keeps the open state.
    function sp.sync(open)
        sp.open = open and true or false
        b:Show()
        b.active:SetShown(sp.open)
        b.glow:SetShown(sp.open or b:IsMouseOver())
        if sp.open then
            if not p:IsShown() or p.target ~= o.width then slide(true) end
        elseif p:IsShown() and p.target ~= 1 then
            slide(false)
        end
    end

    function sp.hide()
        b:Hide()
        p:SetScript("OnUpdate", nil)
        p:SetWidth(1)
        p:Hide()
    end

    return sp
end
