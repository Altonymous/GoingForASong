local _, ns = ...
local Win = ns.BagWin
local Skin = ns.Skin
local S = ns.BagShared
local EUI_ARROW, SIDE_W = S.EUI_ARROW, S.SIDE_W

local TOP_H, FOOT_H = S.TOP_H, S.FOOT_H

local function chevronLook(bags, chev)
    chev.arrow = false
    if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("EllesmereUI") then
        chev:SetSize(12, 12)
        chev.arrow = chev:CreateTexture(nil, "OVERLAY")
        chev.arrow:SetAllPoints()
        chev.arrow:SetTexture("Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-arrow-left.png")
        chev.arrow:SetAlpha(0.4)
    else
        chev:SetSize(20, 20)
        bags.chevron = Skin.fs(chev, 13, "dim", "CENTER")
        bags.chevron:SetAllPoints()
    end
end

local function railChevron(bags, side)
    local chev = CreateFrame("Button", nil, side)
    bags.chevronButton = chev
    chevronLook(bags, chev)
    chev:SetScript("OnEnter", function(self)
        if self.arrow then
            self.arrow:SetAlpha(0.9)
        end
        self.tipSide = "right"
        Skin.tip(
            self,
            bags.isRail() and "Show This Column" or "Hide This Column",
            "Narrows the sidebar to icons, or widens it back to names."
        )
    end)
    chev:SetScript("OnLeave", function(self)
        if self.arrow then
            self.arrow:SetAlpha(0.4)
        end
        GameTooltip:Hide()
    end)
    chev:SetScript("OnClick", function()
        local s = Win.state(bags)
        s.rail = not s.rail or nil
        bags.update()
    end)
end

local function hintFade(h, up)
    h.fade = h:CreateTexture(nil, "BACKGROUND")
    h.fade:SetAllPoints()
    h.fade:SetColorTexture(1, 1, 1, 1)
    local dark, clear = { 0.06, 0.06, 0.07, 0.95 }, { 0.06, 0.06, 0.07, 0 }
    if h.fade.SetGradient and CreateColor then
        local a, b = CreateColor(unpack(up and clear or dark)), CreateColor(unpack(up and dark or clear))
        h.fade:SetGradient("VERTICAL", a, b)
    else
        h.fade:SetColorTexture(unpack(dark))
    end
end

local function hintMark(h, up)
    h.arrow, h.text = false, false
    if Win.euiArrow() then
        h.arrow = h:CreateTexture(nil, "OVERLAY")
        h.arrow:SetSize(10, 10)
        h.arrow:SetPoint("CENTER")
        h.arrow:SetTexture(EUI_ARROW)
        h.arrow:SetRotation(up and -math.pi / 2 or math.pi / 2)
        h.arrow:SetAlpha(0.6)
    else
        h.text = Skin.fs(h, 12, "dim", "CENTER")
        h.text:SetAllPoints()
        h.text:SetText(up and "^" or "v")
    end
end

local function scrollHint(bags, side, up)
    local h = CreateFrame("Button", nil, side)
    h:SetHeight(18)
    h:SetFrameLevel((side:GetFrameLevel() or 1) + 10)
    if up then
        h:SetPoint("TOPLEFT", side, "TOPLEFT", 0, -28)
        h:SetPoint("TOPRIGHT", side, "TOPRIGHT", -1, -28)
    else
        h:SetPoint("BOTTOMLEFT", side, "BOTTOMLEFT", 0, 0)
        h:SetPoint("BOTTOMRIGHT", side, "BOTTOMRIGHT", -1, 0)
    end
    hintFade(h, up)
    hintMark(h, up)
    h:SetScript("OnClick", function()
        bags.scrollSide(up and -3 or 3)
    end)
    h:SetScript("OnMouseWheel", function(_, delta)
        bags.scrollSide(-delta)
    end)
    h:Hide()
    return h
end

function Win.sidePanel(bags, f)
    local side = CreateFrame("Frame", nil, f)
    side:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -(TOP_H + 1))
    side:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, FOOT_H + 1)
    side:SetWidth(SIDE_W)
    side:EnableMouseWheel(true)
    side:SetScript("OnMouseWheel", function(_, delta)
        bags.scrollSide(-delta)
    end)
    local sideEdge = Skin.tex(side, "BORDER", "border")
    sideEdge:SetPoint("TOPRIGHT")
    sideEdge:SetPoint("BOTTOMRIGHT")
    sideEdge:SetWidth(1)
    bags.side = side
    bags.sideTitle = Skin.fs(side, 12, "dim", "LEFT")
    bags.sideTitle:SetPoint("TOPLEFT", side, "TOPLEFT", 10, -8)
    bags.sideTitle:SetText("Views")
    railChevron(bags, side)
    bags.sideUp, bags.sideDown = scrollHint(bags, side, true), scrollHint(bags, side, false)
    return side
end
