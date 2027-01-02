local _, ns = ...
local Skin = ns.Skin
local Activity = ns.activity
local Shared = ns.ActivityShared
local TOP_H, BTN, ARRIVE, GAME, gameFrame, visitHidden, inv, rect, hosts, seat, anyShown =
    Shared.TOP_H,
    Shared.BTN,
    Shared.ARRIVE,
    Shared.GAME,
    Shared.gameFrame,
    Shared.visitHidden,
    Shared.inv,
    Shared.rect,
    Shared.hosts,
    Shared.seat,
    Shared.anyShown

local ICON = "Interface\\AddOns\\GoingForASong\\Media\\icon.png"

local function adoptWindows()
    for _, w in ipairs({ { ns.bank, "bank" }, { ns.guild, "guild" } }) do
        local win, view = w[1], w[2]
        if win and win.build and win.hostIn then
            win.build()
            Activity.adopt(win.frame, view, nil, win)
        end
    end
end

local function seatAll()
    for _, h in pairs(hosts) do
        seat(h)
    end
end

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

function Activity.sync()
    local on = inv() ~= nil
    if on and not Activity.applied and ns.bags and ns.bags.applyLayout then
        Activity.applied = true
        ns.bags.applyLayout()
    end
    if not on then
        if Activity.button then
            Activity.button:Hide()
        end
        if Activity.frame then
            Activity.frame:Hide()
        end
        return
    end
    Activity.buildButton()
    Activity.build()
    adoptWindows()
    seatAll()
    local s = Activity.state()
    Activity.placeButton()
    local open = s.open and not visitHidden()
    Activity.button.active:SetShown(open and true or false)
    if open then
        Activity.apply()
        Activity.frame:Show()
        Activity.paintTabs()
    else
        Activity.frame:Hide()
    end
end

local function arrive(was, here)
    if was == "auction" then
        ns.bags.leaveAuctionView()
    end
    if here == "auction" then
        ns.bags.showAuctionView()
    end
    if here and ns.noteVisit and here ~= "bank" then
        ns.noteVisit(here)
    end
end

local function openFor(s, go)
    if go then
        s.view = go[1]
        if go[2] then
            s.sections[go[1]] = go[2]
        end
        if not s.open then
            s.open, Activity.autoOpened = true, true
        end
    elseif Activity.autoOpened and not anyShown() then
        s.open, Activity.autoOpened = false, nil
    end
end

function Activity.onUpdate()
    if not Activity.frame then
        return
    end
    local here = ns.where()
    if Activity.gameVisit and Activity.gameVisit ~= here then
        Activity.gameVisit = nil
    end
    if here == Activity.lastPlace then
        return
    end
    local was = Activity.lastPlace
    Activity.lastPlace = here
    if here then
        Activity.applyGame(here)
    end
    local s = Activity.state()
    local go = here and ARRIVE[here]
    arrive(was, here)
    openFor(s, go)
    Activity.sync()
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
