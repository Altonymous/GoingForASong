local _, ns = ...
local GR = GoingRate.API
local Activity = ns.activity
local Shared = ns.ActivityShared
local TOP_H, SEC_H, BAN_H, QUEUE_W, LISTS, PLACE, byKey, hosts, panes, keyOf =
    Shared.TOP_H,
    Shared.SEC_H,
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
    ["vendor:Sell"] = "Shows here at a vendor: Repair, Recommended for Vendor and Other Sellable Items.",
    ["vendor:Buyback"] = "Shows here at a vendor: what you sold this visit, to buy back.",
    ["auction:Sell"] = "Nothing queued for auction.\nClick an item in Inventory, or its auction button, to load it here.",
    ["mail:Inbox"] = "Shows here at a mailbox, with Inbox picked in Inventory's sidebar.",
    ["mail:Send"] = "Shows here at a mailbox, with Mail picked in Inventory's sidebar.",
}

local AWAY_BANNER = {
    ["auction:Sell"] = "Queued to post: happens when you visit an auctioneer.",
    ["auction:Buy"] = "Prices to look up: buying happens at an auctioneer.",
    ["auction:Auctions"] = "Your auctions as last read: cancelling happens at an auctioneer.",
    ["mail:Send"] = "Queued to mail: happens when you visit a mailbox.",
    ["mail:Inbox"] = "Your mail as last seen: collecting happens at a mailbox.",
    ["vendor:Sell"] = "Queued to sell: happens when you visit a vendor.",
    ["vendor:Buyback"] = "Buying back happens at a vendor, for what you sold on that visit.",
    bank = "Queued for the bank: moves when you open the bank.",
    guild = "Your guild bank as last seen: taking happens at a guild vault.",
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
    for _, b in ipairs(Activity.tabs) do
        b.active:SetShown(b.key == s.view)
    end
    local secs = view.sections
    local pick = secs and (s.sections[view.key] or secs[1])
    for i, b in ipairs(Activity.secTabs) do
        local name = secs and secs[i]
        b.name = name or false
        b:SetShown(name ~= nil)
        if name then
            b.text:SetText(name)
            b.name = name
            b:SetWidth(math.max(70, (b.text:GetStringWidth() or 40) + 24))
            b.active:SetShown(name == pick)
        end
    end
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

local function paintBanner(f, view, secs, pick, viewAway)
    fadeAtOnly(view, viewAway)
    local banner = viewAway and (AWAY_BANNER[keyOf(view.key, pick)] or (not pick and AWAY_BANNER[view.key]))
    local top = TOP_H + (secs and SEC_H or 0)
    Activity.banner:ClearAllPoints()
    Activity.banner:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -(top + 1))
    Activity.banner:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -(top + 1))
    Activity.banner:SetShown(banner and true or false)
    Activity.awayEdge:SetShown(banner and true or false)
    Activity.gameButton:SetShown(not viewAway and PLACE[view.key] ~= nil)
    if banner then
        Activity.banner.text:SetText(banner)
        Activity.banner.when:SetText(bannerWhen(view, pick))
        top = top + BAN_H
    end
    return top
end

local function paintBody(f, view, secs, pick, viewAway, top)
    Activity.secRow:SetShown(secs ~= nil)
    Activity.paintScan()
    Activity.body:ClearAllPoints()
    Activity.body:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -(top + 1))
    Activity.body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
    Activity.bodyTitle:SetText(view.name .. (pick and (": " .. pick) or ""))
    local key = keyOf(view.key, pick)
    Activity.bodyNote:SetText(
        key == "auction:Sell"
                and viewAway
                and "Queue items in Inventory's Auction view; they are posted here when you visit an auctioneer."
            or WAITING[key]
            or ""
    )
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
    if key == "auction:Buy" or key == "auction:Auctions" or pick == "Settings" then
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

local function paintPick(key, filled)
    local B = ns.bags
    local picking = key == "auction:Sell"
        and not filled
        and B
        and B.frame
        and not (B.frame:IsShown() and B.state().area == "gfas:auction")
    Activity.pickButton:SetShown(picking and true or false)
    if picking then
        Activity.pickButton.text:SetText(
            B.frame:IsShown() and "Show Inventory's Auction view" or "Open Inventory: Auction view"
        )
    end
end

function Activity.paintTabs()
    local s = Activity.state()
    local view = byKey[s.view]
    local secs, pick = paintViewTabs(s, view)
    local f = Activity.frame
    local viewAway = awayFrom(view.key)
    local top = paintBanner(f, view, secs, pick, viewAway)
    local key = paintBody(f, view, secs, pick, viewAway, top)
    Activity.painting = true
    if f:IsShown() then
        openAway(key)
    end
    local filled = paintPanes(key, pick)
    Activity.painting = nil
    Activity.bodyTitle:SetShown(not filled)
    Activity.bodyNote:SetShown(not filled)
    paintPick(key, filled)
end

function Activity.paintScan()
    local b = Activity.scanButton
    if not b then
        return
    end
    local show = Activity.state().view == "auction" and ns.where() == "auction" and GR.StartScan ~= nil
    b:SetShown(show)
    if not show then
        b.why = nil
        return
    end
    local st = GR.GetScanState and GR.GetScanState()
    if st then
        local pct = (st.totalCount or 0) > 0 and (" " .. math.floor(st.doneCount / st.totalCount * 100) .. "%") or "..."
        b.text:SetText((st.kind == "full" and "Full scan" or "Scanning") .. pct)
    else
        b.text:SetText("Full scan")
    end
    b:SetEnabled(st == nil)
    b:SetAlpha(st == nil and 1 or 0.6)
end

if GR.ProvidesScanButton then
    GR.ProvidesScanButton()
end
GR.AddListener(function()
    if Activity.scanButton and Activity.scanButton:IsShown() then
        Activity.paintScan()
    end
end)
