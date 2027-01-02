local _, ns = ...
local Skin = ns.Skin
local Activity = ns.activity
local Shared = ns.ActivityShared
local TOP_H, BTN, GAME, gameFrame, visitHidden, inv, rect =
    Shared.TOP_H, Shared.BTN, Shared.GAME, Shared.gameFrame, Shared.visitHidden, Shared.inv, Shared.rect

local ICON = "Interface\\AddOns\\GoingForASong\\Media\\icon.png"

function Activity.placeButton()
    local b, host = Activity.button, inv()
    if not (b and host) then
        return
    end
    local s = Activity.state()
    if s.open and s.docked and (s.side or "right") == "right" and Activity.frame then
        host = Activity.frame
    end
    b:ClearAllPoints()
    local right, screen = host:GetRight(), UIParent:GetRight()
    local ratio = (host:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local fits = not (right and screen) or right * ratio + (BTN + 2) * ratio <= screen + 1
    if fits then
        b:SetPoint("TOPLEFT", host, "TOPRIGHT", 1, -(TOP_H + 4))
    else
        b:SetPoint("TOPRIGHT", host, "TOPRIGHT", -4, -(TOP_H + 4))
    end
    b:Show()
end

function Activity.buildButton()
    local host = inv()
    if Activity.button or not host then
        return
    end
    local b = CreateFrame("Button", "GoingForASongActivityButton", host)
    b:SetSize(BTN, BTN)
    b:SetFrameLevel((host:GetFrameLevel() or 1) + 10)
    b.bg = Skin.tex(b, "BACKGROUND", "header")
    b.bg:SetAllPoints()
    b.active = Skin.tex(b, "BORDER", "tabOn")
    b.active:SetAllPoints()
    b.active:Hide()
    Skin.border(b)
    b.icon = b:CreateTexture(nil, "OVERLAY")
    b.icon:SetSize(24, 24)
    b.icon:SetPoint("CENTER")
    b.icon:SetTexture(ICON)
    b:SetScript("OnClick", function()
        Activity.toggle()
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
        GameTooltip:AddLine("Activity", 1, 1, 1)
        GameTooltip:AddLine("Your bank, vendor, auctions and mail, where you are or as last seen.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    b:Hide()
    Activity.button = b
end

function Activity.resetLayout()
    local s = Activity.state()
    s.docked, s.side, s.pos, s.size = true, nil, nil, nil
    if Activity.frame and Activity.frame:IsShown() then
        Activity.apply()
    end
end

function Activity.show(view, section)
    local s = Activity.state()
    s.view, s.open = view, true
    if section then
        s.sections[view] = section
    end
    Activity.sync()
end

function Activity.toggle()
    local s = Activity.state()
    if visitHidden() then
        local here = ns.where()
        Activity.gameVisit = nil
        Activity.applyGame(here)
        s.open = true
        return Activity.sync()
    end
    s.open, Activity.autoOpened = not s.open, nil
    Activity.sync()
end

function Activity.debug()
    local s = Activity.state()
    local f = Activity.frame
    local r = f and rect(f)
    local parts = {
        "open=" .. tostring(s.open and true or false),
        "docked=" .. tostring(s.docked),
        "side=" .. tostring(s.side),
        "view=" .. tostring(s.view),
        "section=" .. tostring(s.sections[s.view]),
        "shown=" .. tostring(f and f:IsShown() or false),
        "inventoryView=" .. tostring(ns.bags and ns.bags.state and ns.bags.state().area or "all"),
    }
    if r then
        parts[#parts + 1] = ("at=%d,%d size=%dx%d"):format(r.left, r.top, r.width, r.height)
    end
    print("|cff66ccffGoing for a Song:|r activity " .. table.concat(parts, ", "))
end

for place in pairs(GAME) do
    gameFrame(place)
end
