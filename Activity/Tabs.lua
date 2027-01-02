local _, ns = ...
local GR = GoingRate.API
local Skin = ns.Skin
local Activity = ns.activity
local Shared = ns.ActivityShared
local TOP_H, BAN_H, QUEUE_W, LISTS, PLACE, byKey, hosts, panes, keyOf =
    Shared.TOP_H,
    Shared.BAN_H,
    Shared.QUEUE_W,
    Shared.LISTS,
    Shared.PLACE,
    Shared.byKey,
    Shared.hosts,
    Shared.panes,
    Shared.keyOf

local WAITING = {
    bank = "Your bank opens here, at a banker or as last seen.",
    guild = "Your guild bank opens here, at the guild vault or as last seen.",
    ["vendor:Buyback"] = "Shows here at a vendor: what you sold this visit, to buy back.",
    ["mail:Inbox"] = "Shows here at a mailbox, with Inbox picked in Inventory's sidebar.",
    ["mail:Send"] = "Shows here at a mailbox, with Mail picked in Inventory's sidebar.",
}

local AWAY_BANNER = {
    ["auction:Sell"] = "Queued to post: happens when you visit an auctioneer.",
    ["auction:Buy"] = "Prices to look up: buying happens at an auctioneer.",
    ["auction:Auctions"] = "Your auctions as last read: cancelling happens at an auctioneer.",
    ["mail:Send"] = "Queued to mail: happens when you visit a mailbox.",
    ["mail:Inbox"] = "Your mail as last seen: collecting happens at a mailbox.",
    ["vendor:Buy"] = "Pinned items and the vendor's goods: buying happens at a vendor.",
    ["vendor:Buyback"] = "Buying back happens at a vendor, for what you sold on that visit.",
    bank = "Queued for the bank: moves when you open the bank.",
    guild = "Your guild bank as last seen: taking happens at a guild vault.",
}

local HEADLINE = {
    ["auction:Sell"] = {
        "Nothing Queued For Auction",
        "Click an item in Inventory, or its auction button, to load it here.",
    },
}

local PANELS = {
    ["auction:Buy"] = true,
    ["auction:Auctions"] = true,
    ["mail:Inbox"] = true,
    ["mail:Send"] = true,
    ["mail:History"] = true,
    ["auction:History"] = true,
    ["vendor:History"] = true,
    ["vendor:Buy"] = true,
    ["vendor:Buyback"] = true,
}
local AT_ONLY = { ["vendor:Buyback"] = true }
local function awayFrom(view)
    if view == "guild" then
        return not ns.guildOpen
    end
    return ns.where() ~= PLACE[view]
end

local function openAway(key)
    if key == "bank" and ns.bank.frame and not ns.bank.frame:IsShown() and ns.where() ~= "bank" then
        ns.bank.toggle()
    elseif
        key == "guild"
        and ns.guild.frame
        and not ns.guild.frame:IsShown()
        and not ns.guildOpen
        and IsInGuild
        and IsInGuild()
    then
        ns.guild.toggle()
    end
end

local function paintViewTabs(s, view)
    local secs = view.sections
    local pick = secs and (s.sections[view.key] or view.tabs[1])
    Activity.paintHeader(s, view, pick)
    return secs, pick
end

local function bannerWhen(view, pick)
    return keyOf(view.key, pick) == "mail:Inbox" and Activity.inboxSeen()
        or ns.visitText and ns.visitText(nil, view.key)
        or ""
end

local function fadeAtOnly(view, viewAway)
    for _, b in ipairs(Activity.secTabs) do
        b:SetAlpha(viewAway and b.name and AT_ONLY[view.key .. ":" .. b.name] and 0.45 or 1)
    end
end

local function paintBanner(f, view, pick, viewAway)
    fadeAtOnly(view, viewAway)
    local banner = viewAway and (AWAY_BANNER[keyOf(view.key, pick)] or (not pick and AWAY_BANNER[view.key]))
    local top = TOP_H
    Activity.banner:ClearAllPoints()
    Activity.banner:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -(top + 1))
    Activity.banner:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -(top + 1))
    local hidden = banner and ns.db().awayBannerHide and true or false
    Activity.showAwayTag(hidden)
    Activity.awayEdge:SetShown(banner and true or false)
    if hidden then
        banner = nil
    end
    Activity.banner:SetShown(banner and true or false)
    Activity.gameButton:SetShown(not viewAway and PLACE[view.key] ~= nil)
    if banner then
        Activity.banner.text:SetText(banner)
        Activity.banner.when:SetText(bannerWhen(view, pick))
        top = top + BAN_H
    end
    return top
end

local function paintBody(f, view, secs, pick, top)
    Activity.secRow:SetShown(secs ~= nil)
    Activity.apply()
    Activity.paintScan()
    Activity.body:ClearAllPoints()
    Activity.body:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -(top + 1))
    Activity.body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
    local key = keyOf(view.key, pick)
    local head = HEADLINE[key]
    local c = Skin.style[head and "accent" or "text"]
    Activity.bodyTitle:SetTextColor(c[1], c[2], c[3])
    Activity.bodyTitle.headline = head and true or false
    Activity.bodyTitle:SetText(head and head[1] or (view.name .. (pick and (": " .. pick) or "")))
    Activity.bodyNote:SetText(head and head[2] or WAITING[key] or "")
    return key
end

local function paintList(l, here)
    local away = l.at and here ~= l.at and l.away or nil
    l.t.away = away and true or nil
    l.t.cols = away and away.cols or l.cols
    ns.PlaceList.setRight(l.t, away and QUEUE_W or l.right)
    l.t.frame:SetShown(not l.at or here == l.at or away ~= nil)
    if l.queue then
        l.queue:SetShown(away ~= nil)
    end
end

local function paintLists(key)
    local filled = false
    local here = ns.where()
    for k, l in pairs(LISTS) do
        if l.t then
            paintList(l, here)
            if k == key and l.t.frame:IsShown() then
                filled = true
            end
        end
    end
    return filled
end

local function paintPanes(key, pick)
    local filled = paintLists(key)
    if PANELS[key] or pick == "Settings" then
        filled = true
    end
    if key == "auction:Buy" then
        ns.buy.paintPanel()
    end
    for k, p in pairs(panes) do
        p:SetShown(k == key)
    end
    for _, h in pairs(hosts) do
        if h.key == key and h.seated and h.frame:IsShown() then
            filled = true
        end
    end
    return filled
end

function Activity.paintTabs()
    local s = Activity.state()
    local view = byKey[s.view]
    local secs, pick = paintViewTabs(s, view)
    local f = Activity.frame
    local viewAway = awayFrom(view.key)
    local top = paintBanner(f, view, pick, viewAway)
    local key = paintBody(f, view, secs, pick, top)
    Activity.painting = true
    if f:IsShown() then
        openAway(key)
    end
    local filled = paintPanes(key, pick)
    Activity.painting = nil
    Activity.bodyTitle:SetShown(not filled)
    Activity.bodyNote:SetShown(not filled)
end

function Activity.paintScan()
    local b = Activity.scanButton
    if not b then
        return
    end
    local show = Activity.state().view == "auction" and ns.where() == "auction" and GR.StartScan ~= nil
    b:SetShown(show)
    if not show then
        b.why = false
        return
    end
    local st = GR.GetScanState and GR.GetScanState()
    local pct = st and (st.totalCount or 0) > 0 and (math.floor(st.doneCount / st.totalCount * 100) .. "%") or ""
    b.progress:SetText(st and pct or "")
    b:SetEnabled(st == nil)
    b:SetAlpha(st == nil and 1 or 0.45)
end

if GR.ProvidesScanButton then
    GR.ProvidesScanButton()
end
GR.AddListener(function()
    if Activity.scanButton and Activity.scanButton:IsShown() then
        Activity.paintScan()
    end
end)
