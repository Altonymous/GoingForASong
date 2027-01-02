local _, ns = ...
local Skin = ns.Skin
local Activity = ns.activity
local Shared = ns.ActivityShared
local GAME, gameFrame, visitHidden, rect = Shared.GAME, Shared.gameFrame, Shared.visitHidden, Shared.rect

local ICON = "Interface\\AddOns\\GoingForASong\\Media\\icon.png"
local ICON_SIZE = 30

function Activity.buildButton()
    local bags = ns.bags
    local top, close = bags and bags.search and bags.search:GetParent(), bags and bags.closeButton
    if Activity.button or not (top and close) then
        return
    end
    local b = CreateFrame("Button", "GoingForASongActivityButton", top)
    b:SetSize(ICON_SIZE, ICON_SIZE)
    b:SetPoint("RIGHT", close, "LEFT", -10, 0)
    Skin.framedIcon(b)
    b.active = b:CreateTexture(nil, "OVERLAY")
    b.active:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    b.active:SetBlendMode("ADD")
    b.active:SetAllPoints()
    b.active:Hide()
    b.icon:SetTexture(ICON)
    b.icon:SetTexCoord(0, 1, 0, 1)
    b:SetScript("OnClick", function()
        Activity.toggle()
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:AddLine("Activity", 1, 1, 1)
        GameTooltip:AddLine("Your bank, vendor, auctions and mail, where you are or as last seen.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    bags.search:ClearAllPoints()
    bags.search:SetPoint("RIGHT", b, "LEFT", -14, 0)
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
