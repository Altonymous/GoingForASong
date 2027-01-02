local _, ns = ...
local Icons = ns.Icons
local Skin, Dock = ns.Skin, ns.Dock
local Activity = ns.activity
local Shared = ns.ActivityShared
local MIN_W, MIN_H, MAX_W, MAX_H, TOP_H, BAN_H, LISTS, inv, locked, rect, separate, startPreview, finish, paneFor, keyOf =
    Shared.MIN_W,
    Shared.MIN_H,
    Shared.MAX_W,
    Shared.MAX_H,
    Shared.TOP_H,
    Shared.BAN_H,
    Shared.LISTS,
    Shared.inv,
    Shared.locked,
    Shared.rect,
    Shared.separate,
    Shared.startPreview,
    Shared.finish,
    Shared.paneFor,
    Shared.keyOf

local WHERE_LABEL = {
    vendor = "At a vendor",
    auction = "At the auction house",
    mail = "At a mailbox",
    bank = "At a banker",
    guild = "At a guild bank",
}

local function titleDragStart(_, button)
    if locked() then
        return
    end
    local s, f, host = Activity.state(), Activity.frame, inv()
    if s.docked and button ~= "RightButton" then
        Activity.moving = "pair"
        host:StartMoving()
        return
    end
    if s.docked then
        separate()
    end
    Activity.moving = "activity"
    f:StartMoving()
    startPreview()
end

local function titleDragStop()
    local f, host = Activity.frame, inv()
    if Activity.moving == "pair" then
        host:StopMovingOrSizing()
        if ns.bags.savePlace then
            ns.bags.savePlace()
        end
        Activity.moving = nil
        return
    end
    if Activity.moving ~= "activity" then
        return
    end
    f:StopMovingOrSizing()
    finish()
end

local function buildTitle(f)
    local top = Skin.titleBar(f, TOP_H)
    top:SetScript("OnDragStart", titleDragStart)
    top:SetScript("OnDragStop", titleDragStop)
    local rule = Skin.tex(top, "BORDER", "border")
    rule:SetPoint("BOTTOMLEFT")
    rule:SetPoint("BOTTOMRIGHT")
    rule:SetHeight(1)

    Activity.buildHeader(top)
    return top
end

local function buildBody(f)
    local body = CreateFrame("Frame", nil, f)
    Activity.body = body
    Activity.bodyTitle = Skin.fs(body, 16, "text", "LEFT")
    Activity.bodyTitle:SetPoint("TOPLEFT", body, "TOPLEFT", 12, -12)
    Activity.bodyTitle:SetPoint("RIGHT", body, "RIGHT", -12, 0)
    Activity.bodyTitle:SetWordWrap(false)
    Activity.bodyNote = Skin.fs(body, 13, "dim", "LEFT")
    Activity.bodyNote:SetPoint("TOPLEFT", Activity.bodyTitle, "BOTTOMLEFT", 0, -6)
    Activity.bodyNote:SetPoint("RIGHT", body, "RIGHT", -12, 0)
    Activity.bodyNote:SetWordWrap(true)
end

local function buildLists()
    for key, l in pairs(LISTS) do
        local view, section = key:match("^(.-):(.+)$")
        local pane = paneFor(keyOf(view, section))
        l.t = ns.PlaceList.new(pane, l.area, l.cols, l.right)
        l.t.labels, l.t.widths = l.labels, l.widths
        pane.need = l.t.need
        if l.history then
            l.t.source = function()
                return ns.bags.eventHistory(l.history, "")
            end
        end
        if l.away then
            l.queue = Activity.queuePanel(pane, l.away, WHERE_LABEL[view])
        end
    end
    for _, view in ipairs({ "vendor", "auction", "mail" }) do
        Activity.settings = Activity.settings or {}
        Activity.settings[view] = ns.settingsInto(paneFor(view .. ":Settings"), view)
    end
    ns.buy.build(paneFor("auction:Buy"))
    ns.auctions.build(paneFor("auction:Auctions"))
    ns.inbox.build(paneFor("mail:Inbox"))
    ns.send.build(paneFor("mail:Send"))
    ns.mailPage.build(paneFor("mail:History"))
    ns.auctionHistory.build(paneFor("auction:History"))
    ns.vendorHistory.build(paneFor("vendor:History"))
    ns.vendorShop.build(paneFor("vendor:Buy"))
    ns.vendorReturns.build(paneFor("vendor:Buyback"))
end

local function buildBanner(f)
    local ban = CreateFrame("Frame", nil, f)
    ban:SetHeight(BAN_H)
    ban.bg = Skin.tex(ban, "BACKGROUND", "awayBg")
    ban.bg:SetAllPoints()
    ban.tag = Skin.fs(ban, 12, "away", "LEFT")
    ban.tag:SetPoint("LEFT", ban, "LEFT", 10, 0)
    ban.tag:SetText("Away")
    ban.text = Skin.fs(ban, 13, "text", "LEFT")
    ban.text:SetPoint("LEFT", ban.tag, "RIGHT", 10, 0)
    ban.close = Icons.button(ban, "hideAwayBanner")
    ban.close:SetPoint("RIGHT", ban, "RIGHT", -4, 0)
    ban.close:SetScript("OnClick", function()
        ns.db().awayBannerHide = true
        Activity.paintTabs()
    end)
    ban.when = Skin.fs(ban, 12, "dim", "RIGHT")
    ban.when:SetPoint("RIGHT", ban.close, "LEFT", -8, 0)
    ban.when:SetWordWrap(false)
    ban.text:SetPoint("RIGHT", ban.when, "LEFT", -8, 0)
    ban.text:SetWordWrap(false)
    ban:Hide()
    Activity.banner = ban
    local edge = CreateFrame("Frame", nil, f)
    edge:SetAllPoints(f)
    edge:SetFrameLevel((f:GetFrameLevel() or 1) + 15)
    Skin.border(edge, "away")
    edge:Hide()
    Activity.awayEdge = edge
end

local function saveSize(f)
    f:StopMovingOrSizing()
    local s = Activity.state()
    local w, h = f:GetWidth(), f:GetHeight()
    if s.docked and ns.bags.resizeTo then
        local host = inv()
        if Dock.beside(s.side) then
            ns.bags.resizeTo(host:GetWidth(), h)
        else
            ns.bags.resizeTo(w, host:GetHeight())
        end
    end
    local key = Activity.sizeKey(s)
    local minW, minH = Activity.minSize()
    s.sizes = s.sizes or {}
    local old = s.sizes[key] or {}
    s.sizes[key] = {
        w = (s.docked and not Dock.beside(s.side)) and old.w or math.max(minW, math.floor(w + 0.5)),
        h = (s.docked and Dock.beside(s.side)) and old.h or math.max(minH, math.floor(h + 0.5)),
    }
    if not s.docked then
        local r = rect(f)
        if r then
            s.pos = { left = r.left, top = r.top }
        end
    end
    Activity.apply()
end

local function buildSizer(f)
    local sizer = Skin.sizeGrip(f)
    sizer:SetScript("OnMouseDown", function()
        if not locked() then
            f:StartSizing("BOTTOMRIGHT")
        end
    end)
    sizer:SetScript("OnMouseUp", function()
        saveSize(f)
    end)
    sizer:SetScript("OnDoubleClick", function()
        local s = Activity.state()
        if s.sizes then
            s.sizes[Activity.sizeKey(s)] = nil
        end
        Activity.apply()
    end)
end

local function buildPreview(f, host)
    local p = CreateFrame("Frame", nil, host)
    p:SetFrameLevel((f:GetFrameLevel() or 1) + 30)
    Skin.border(p, "accent")
    p.label = Skin.fs(p, 13, "accent", "RIGHT")
    p.label:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -10, 8)
    p.label:SetText("Release to dock")
    p:Hide()
    Activity.preview = p
end

function Activity.build()
    if Activity.frame or not inv() then
        return
    end
    local host = inv()
    local f = CreateFrame("Frame", "GoingForASongActivity", host)
    Activity.frame = f
    f:SetFrameLevel((host:GetFrameLevel() or 1) + 5)
    Skin.window(f, MIN_W, MIN_H, MAX_W, MAX_H)
    f:SetClipsChildren(true)
    f:Hide()
    for _, script in ipairs({ "OnShow", "OnHide" }) do
        f:SetScript(script, function()
            Activity.applyGame("vendor")
        end)
    end
    buildTitle(f)
    buildBody(f)
    buildLists()
    buildBanner(f)
    buildSizer(f)
    buildPreview(f, host)
    Activity.paintTabs()
end
