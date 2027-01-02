local _, ns = ...
local Activity = ns.activity
local Shared = ns.ActivityShared
local ARRIVE, inv, visitHidden, anyShown, adoptWindows, seatAll =
    Shared.ARRIVE, Shared.inv, Shared.visitHidden, Shared.anyShown, Shared.adoptWindows, Shared.seatAll

function Activity.sync()
    local on = inv() ~= nil
    if on and not Activity.applied and ns.bags and ns.bags.applyLayout then
        Activity.applied = true
        ns.bags.applyLayout()
    end
    if not on then
        if Activity.tabs then
            Activity.tabs:Hide()
        end
        if Activity.frame then
            Activity.frame:Hide()
        end
        return
    end
    Activity.buildTabs()
    Activity.build()
    adoptWindows()
    seatAll()
    local s = Activity.state()
    local open = s.open and not visitHidden()
    Activity.placeTabs()
    Activity.tabs:Show()
    Activity.paintPlaceTabs(open)
    if open then
        Activity.apply()
        Activity.frame:Show()
        Activity.paintTabs()
    else
        Activity.frame:Hide()
    end
    Activity.applyGame("vendor")
end

local function arrive(was, here)
    if was == "auction" then
        ns.bags.leaveAuctionView()
    end
    if here == "auction" then
        ns.bags.showAuctionView()
        if ns.buy.top then
            ns.buy.box:SetText("")
            ns.buy.showStart()
        end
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
