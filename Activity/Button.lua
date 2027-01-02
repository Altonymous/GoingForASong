local _, ns = ...
local Activity = ns.activity
local Shared = ns.ActivityShared
local GAME, gameFrame, visitHidden, rect = Shared.GAME, Shared.gameFrame, Shared.visitHidden, Shared.rect

local Icons = ns.Icons
local TOP_H = Shared.TOP_H

local TABS = {
    { "bank", "openBank" },
    { "guild", "openGuildBank" },
    { "mail", "openMailbox" },
    { "auction", "openAuctionHouse" },
    { "vendor", "openVendor" },
}
local GAP = 4

function Activity.placeTabs()
    local col, host = Activity.tabs, Shared.inv()
    if not (col and host) then
        return
    end
    col:ClearAllPoints()
    local right, screen = host:GetRight(), UIParent:GetRight()
    local ratio = (host:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local fits = not (right and screen) or (right + Icons.SIZE + 2) * ratio <= screen + 1
    if fits then
        col:SetPoint("TOPLEFT", host, "TOPRIGHT", 1, -(TOP_H + 4))
    else
        col:SetPoint("TOPRIGHT", host, "TOPRIGHT", -4, -(TOP_H + 4))
    end
end

function Activity.buildTabs()
    local host = Shared.inv()
    if Activity.tabs or not host then
        return
    end
    local col = CreateFrame("Frame", "GoingForASongPlaceTabs", host)
    col:SetSize(Icons.SIZE, #TABS * (Icons.SIZE + GAP) - GAP)
    col:SetFrameLevel((host:GetFrameLevel() or 1) + 10)
    col.buttons = {}
    for i, t in ipairs(TABS) do
        local b = Icons.button(col, t[2])
        b.place = t[1]
        b:SetPoint("TOPLEFT", col, "TOPLEFT", 0, -(i - 1) * (Icons.SIZE + GAP))
        b:SetScript("OnClick", function(self)
            Activity.openFromTab(self.place)
        end)
        col.buttons[i] = b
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
