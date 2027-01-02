local _, ns = ...
local Activity = ns.activity
local Shared = ns.ActivityShared
local GAME, gameFrame, visitHidden, rect = Shared.GAME, Shared.gameFrame, Shared.visitHidden, Shared.rect

local Icons = ns.Icons
local TOP_H = Shared.TOP_H

local TABS = {
    { "auction", "openAuctionHouse" },
    { "mail", "openMailbox" },
    { "vendor", "openVendor" },
    { "bank", "openBank" },
    { "guild", "openGuildBank" },
}
local TAB, GAP, EDGE_GAP = ns.BagShared.ITEM_ICON, 4, 6
local HORDE_GUILD = "Interface\\AddOns\\GoingForASong\\Media\\Places\\guild_h.png"

function Activity.laneWidth()
    return EDGE_GAP + TAB + EDGE_GAP
end

local function laneSide(s)
    return s.docked and s.side == "left" and "left" or "right"
end

local function laneFits(host, side)
    local ratio = (host:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    if side == "left" then
        local left = host:GetLeft()
        return not left or (left - EDGE_GAP - TAB) * ratio >= -1
    end
    local right, screen = host:GetRight(), UIParent:GetRight()
    return not (right and screen) or (right + EDGE_GAP + TAB) * ratio <= screen + 1
end

function Activity.tabLane(s)
    local host = Shared.inv()
    local side = laneSide(s)
    return side, not host or laneFits(host, side)
end

function Activity.laneGap(s)
    local side, outside = Activity.tabLane(s)
    return (outside and side == s.side) and Activity.laneWidth() or 0
end

function Activity.placeTabs()
    local col, host = Activity.tabs, Shared.inv()
    if not (col and host) then
        return
    end
    local side, outside = Activity.tabLane(Activity.state())
    col.side, col.tucked = side, not outside
    col:ClearAllPoints()
    local y = -(TOP_H + 4)
    local toRight = (side == "right") == outside
    local corner = toRight and "TOPLEFT" or "TOPRIGHT"
    local hostCorner = side == "right" and "TOPRIGHT" or "TOPLEFT"
    col:SetPoint(corner, host, hostCorner, toRight and EDGE_GAP or -EDGE_GAP, y)
    local tipSide = (side == "left") == outside and "left" or "right"
    for _, b in ipairs(col.buttons or {}) do
        b.tipSide = tipSide
    end
end

function Activity.paintPlaceTabs(open)
    local col = Activity.tabs
    local view = Activity.state().view
    col.lit = nil
    for _, b in ipairs(col.buttons) do
        local on = open and b.place == view
        b.lit:SetShown(on)
        if on then
            col.lit = b.place
        end
    end
end

local function tabArt(key)
    if key == "openGuildBank" and UnitFactionGroup and UnitFactionGroup("player") == "Horde" then
        return HORDE_GUILD
    end
    return Icons.LIST[key][1]
end

local function placeTab(col, i, t)
    local b = CreateFrame("Button", nil, col)
    b:SetSize(TAB, TAB)
    b:SetPoint("TOPLEFT", col, "TOPLEFT", 0, -(i - 1) * (TAB + GAP))
    b.glyph = b:CreateTexture(nil, "ARTWORK")
    b.glyph:SetAllPoints()
    b.glyph:SetTexture(tabArt(t[2]))
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.12)
    Icons.tip(b, t[2])
    b.tipSide = "right"
    b.lit = Shared.selectedMark(b)
    b.place = t[1]
    b:SetScript("OnClick", function(self)
        Activity.openFromTab(self.place)
    end)
    return b
end

function Activity.buildTabs()
    local host = Shared.inv()
    if Activity.tabs or not host then
        return
    end
    local col = CreateFrame("Frame", "GoingForASongPlaceTabs", host)
    col:SetSize(TAB, #TABS * (TAB + GAP) - GAP)
    col:SetFrameLevel((host:GetFrameLevel() or 1) + 10)
    col.buttons = {}
    for i, t in ipairs(TABS) do
        col.buttons[i] = placeTab(col, i, t)
    end
    col:Hide()
    Activity.tabs = col
end

function Activity.openFromTab(place)
    if visitHidden() then
        Activity.gameVisit = nil
        Activity.applyGame(ns.where())
    else
        Activity.autoOpened = nil
    end
    Activity.show(place)
end

function Activity.resetLayout()
    local s = Activity.state()
    s.docked, s.side, s.pos, s.size, s.sizes = true, nil, nil, nil, nil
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
