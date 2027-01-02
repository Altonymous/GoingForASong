local _, ns = ...
local Skin, Dock, Logic = ns.Skin, ns.Dock, ns.Logic
local GR = GoingRate.API

-- The Activity panel: one panel with a tab per view, docked beside Inventory or separated.
local Activity = {}
ns.activity = Activity

local W, H, MIN_W, MIN_H, MAX_W, MAX_H = 800, 600, 720, 400, 1400, 1200
local TOP_H, SEC_H, BTN, BAN_H, QUEUE_W = 44, 30, 36, 30, 236
local ICON = "Interface\\AddOns\\GoingForASong\\Media\\icon.png"

Activity.VIEWS = {
    { key = "bank", name = "Bank" },
    { key = "guild", name = "Guild Bank" },
    { key = "vendor", name = "Vendor", sections = { "Sell", "Auto-Sell", "Buyback", "History", "Settings" } },
    { key = "auction", name = "Auction", sections = { "Buy", "Sell", "Auctions", "History", "Settings" } },
    { key = "mail", name = "Mailbox", sections = { "Inbox", "Send", "History", "Settings" } },
}
-- where a view moved in as it is today shows, when it is not showing
local WAITING = {
    bank = "Your bank opens here, at a banker or as last seen.",
    guild = "Your guild bank opens here, at the guild vault or as last seen.",
    ["vendor:Sell"] = "Shows here at a vendor: Repair, Recommended for Vendor and Other Sellable Items.",
    ["vendor:Buyback"] = "Shows here at a vendor: what you sold this visit, to buy back.",
    ["auction:Sell"] = "Pick an item in Inventory's Auction view to post it here.",
    ["mail:Inbox"] = "Shows here at a mailbox, with Inbox picked in Inventory's sidebar.",
    ["mail:Send"] = "Shows here at a mailbox, with Mail picked in Inventory's sidebar.",
}

-- each place's list, drawn with Inventory's rows; right is the room its side panel takes. Away, a list with an away
-- entry is that place's queue, with Remove from queue, beside a Queue panel whose action waits for the place.
local LISTS = {
    ["vendor:Sell"] = {
        area = "gfas:vendor",
        at = "vendor",
        cols = { count = true, vendor = true, profit = true, actions = true },
        away = {
            cols = { count = true, vendor = true, unqueue = true },
            action = "Sell queued",
            note = "Queue from Inventory or remove here. Repair works at a vendor. Auto-Sell can be changed anywhere.",
        },
    },
    ["vendor:Auto-Sell"] = { area = "gfas:autosell", cols = { count = true, vendor = true } },
    ["mail:Inbox"] = {
        area = "gfas:inbox",
        at = "mail",
        cols = { count = true, vendor = true, ah = true, profit = true },
        right = 296,
        labels = { count = "Count", vendor = "How", ah = "Seen", profit = "Gold" },
        widths = { count = 44, vendor = 110, ah = 92, profit = 84 },
        away = {
            cols = {},
            title = "Inbox",
            action = "Open All",
            action2 = "Take Matching",
            note = "Your mail as last seen, kept across logins. Open All and Take Matching work at a mailbox.",
        },
    },
    ["mail:Send"] = {
        area = "gfas:mail",
        at = "mail",
        cols = { count = true, vendor = true },
        right = 296,
        away = {
            cols = { count = true, unqueue = true },
            action = "Send",
            note = "Queue from Inventory or remove here. Postage and money show at a mailbox.",
        },
    },
}
-- every away view says what it is, the same at every place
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
local PLACE = { bank = "bank", vendor = "vendor", auction = "auction", mail = "mail" }
local WHERE_LABEL = {
    vendor = "At a vendor",
    auction = "At the auction house",
    mail = "At a mailbox",
    bank = "At a banker",
    guild = "At a guild vault",
}
local AT_ONLY = { ["vendor:Buyback"] = true }
local function awayFrom(view)
    if view == "guild" then
        return not ns.guildOpen
    end
    return ns.where() ~= PLACE[view]
end
-- each place's History tab: the same events as the History window, narrowed to that place
for view, place in pairs({ vendor = "vendor", auction = "auction", mail = "mail" }) do
    LISTS[view .. ":History"] = {
        area = "gfas:history:" .. place,
        cols = { count = true, vendor = true, ah = true, profit = true },
        history = place,
        labels = { count = "Count", vendor = "How", ah = "When", profit = "Gold" },
        widths = { count = 64, vendor = 200, ah = 110 },
    }
end
Activity.LISTS = LISTS
-- arriving at a place opens the panel on that place's view
local ARRIVE =
    { vendor = { "vendor", "Sell" }, auction = { "auction", "Sell" }, mail = { "mail", "Inbox" }, bank = { "bank" } }

-- The game's own windows are only made invisible: the game counts the place as open while its frame is shown,
-- and hiding it would run its OnHide, which ends the visit.
local GAME = {
    mail = { frame = "MailFrame", opt = "hideGameMail" },
    auction = { frame = "AuctionHouseFrame", opt = "hideGameAuction" },
}
Activity.GAME = GAME

function Activity.gameHidden(place)
    local g = GAME[place]
    if not g or Activity.gameVisit == place then
        return false
    end
    local o = (ns.db and ns.db() or {}).opts or {}
    return o[g.opt] ~= false
end

-- the auction house's frame only exists once the game loads it at the first visit
local function gameFrame(place)
    local g = GAME[place]
    local f = g and _G[g.frame]
    if not (f and f.SetAlpha) then
        return nil
    end
    if not g.hooked and f.HookScript then
        g.hooked = true
        f:HookScript("OnShow", function()
            C_Timer.After(0, function()
                Activity.applyGame(place)
            end)
        end)
        f:HookScript("OnHide", function()
            f:SetAlpha(1)
            f:SetScale(1)
            if Activity.gameVisit == place then
                Activity.gameVisit = nil
            end
        end)
    end
    return f
end

function Activity.applyGame(place)
    local f = gameFrame(place)
    if not f then
        return
    end
    local hide = Activity.gameHidden(place) and f:IsShown()
    f:SetAlpha(hide and 0 or 1)
    f:SetScale(hide and 0.001 or 1)
end

function Activity.applyGames()
    for place in pairs(GAME) do
        Activity.applyGame(place)
    end
end

local function visitHidden()
    local here = ns.where()
    return here ~= nil and Activity.gameVisit == here
end
Activity.visitHidden = visitHidden

-- for the rest of this visit the game's window is used and this panel stays out of its way
function Activity.showGame()
    local here = ns.where()
    if not here then
        return
    end
    Activity.gameVisit = here
    Activity.applyGame(here)
    Activity.sync()
end

local byKey = {}
for _, v in ipairs(Activity.VIEWS) do
    byKey[v.key] = v
end

local function db()
    return ns.db()
end

function Activity.state()
    local d = db()
    d.activity = d.activity or {}
    local s = d.activity
    if s.docked == nil then
        s.docked = true
    end
    s.sections = s.sections or {}
    if not byKey[s.view or ""] then
        s.view = "bank"
    end
    return s
end

local function inv()
    return ns.bags and ns.bags.frame
end
local function locked()
    return ns.bags and ns.bags.state and ns.bags.state().locked
end

local function rect(f)
    local l, t = f:GetLeft(), f:GetTop()
    if not (l and t) then
        return nil
    end
    return { left = l, top = t, width = f:GetWidth(), height = f:GetHeight() }
end

-- the screen in the windows' own scale, as their rects are
local function screen(f)
    local ratio = (UIParent:GetEffectiveScale() or 1) / (f:GetEffectiveScale() or 1)
    return UIParent:GetWidth() * ratio, UIParent:GetHeight() * ratio
end

local function sizeOf(s)
    return s.size and s.size.w or W, s.size and s.size.h or H
end

function Activity.apply()
    local f, host = Activity.frame, inv()
    if not (f and host) then
        return
    end
    local s = Activity.state()
    -- compact beside a compact Inventory, so both fit a 1365 x 768 screen docked
    if not s.size and ns.bags.compactOpen then
        s.size = { w = 720, h = 560 }
    end
    local w, h = sizeOf(s)
    f:SetSize(w, h)
    if s.docked and not s.side then
        local r = rect(host)
        local sw, sh = screen(f)
        if not r then
            return
        end
        s.side = Dock.firstSide(r, w, h, sw, sh)
        if not s.side then
            -- neither side fits: separated at the left of the screen, level with Inventory
            s.docked = false
            s.pos = { left = 40, top = r and r.top or (sh - 110) }
        end
    end
    f:ClearAllPoints()
    if s.docked then
        -- the shared edges come from Inventory, so only the panel's own depth is set
        if Dock.beside(s.side) then
            f:SetWidth(w)
        else
            f:SetHeight(h)
        end
        for _, a in ipairs(Dock.anchors[s.side]) do
            f:SetPoint(a[1], host, a[2], 0, 0)
        end
    else
        local pos = s.pos or { left = 40, top = select(2, screen(f)) - 110 }
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.left, pos.top)
    end
end

local function moveTo(f, r)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", r.left, r.top)
end

local function separate()
    local s, f = Activity.state(), Activity.frame
    local r = rect(f)
    s.docked = false
    if r then
        s.pos = { left = r.left, top = r.top }
    end
    moveTo(f, s.pos or { left = 40, top = 600 })
    Activity.placeButton()
end

-- While a separated panel moves: the side it would join, drawn as an outline where it would sit.
local function snapTarget()
    local f, host = Activity.frame, inv()
    local moving, fixed = Activity.moving == "inventory" and host or f, Activity.moving == "inventory" and f or host
    local m, x = rect(moving), rect(fixed)
    if not (m and x) then
        return nil
    end
    local _, sh = screen(f)
    local side = Dock.snapSide(m, x, Dock.SNAP, sh)
    return side, side and Dock.place(side, x, m.width, m.height)
end

local function previewTick()
    local side, at = snapTarget()
    local p = Activity.preview
    if not side then
        p:Hide()
        return
    end
    p:ClearAllPoints()
    p:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at.left, at.top)
    p:SetSize(at.width, at.height)
    p:Show()
end

local function startPreview()
    Activity.frame:SetScript("OnUpdate", previewTick)
end

local function finish()
    local f, host, s = Activity.frame, inv(), Activity.state()
    f:SetScript("OnUpdate", nil)
    Activity.preview:Hide()
    local side, at = snapTarget()
    if side and Activity.moving == "inventory" then
        -- Inventory joins the Activity panel, so the panel keeps its place and Inventory lines up to it
        if ns.bags.moveTo then
            ns.bags.moveTo(at.left, at.top)
        end
        s.docked, s.side = true, Dock.opposite[side]
    elseif side then
        s.docked, s.side = true, side
    else
        local r = rect(f)
        if r then
            s.pos = { left = r.left, top = r.top }
        end
    end
    Activity.moving = nil
    Activity.apply()
    Activity.placeButton()
end

-- Activity's title: a left-drag moves both while docked, a right-drag pulls the panel away.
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

-- Inventory's title, called from the bag window: returns false when Inventory should not move.
function Activity.invDragStart(button)
    if not (Activity.frame and Activity.frame:IsShown()) then
        return button ~= "RightButton"
    end
    local s = Activity.state()
    if s.docked and button ~= "RightButton" then
        return true
    end
    if s.docked then
        separate()
    end
    Activity.moving = "inventory"
    startPreview()
    return true
end

function Activity.invDragStop()
    if Activity.moving == "inventory" then
        finish()
    end
end

-- Today's windows and side panels, moved in as they are: each sits in its tab's pane while the new design is on,
-- and goes back to where it was when it is off. Showing one (at a place) opens the panel on its tab.
local hosts, panes = {}, {}

local function paneFor(key)
    if panes[key] then
        return panes[key]
    end
    local p = CreateFrame("Frame", nil, Activity.body)
    p:SetAllPoints(Activity.body)
    p:Hide()
    panes[key] = p
    return p
end

local function keyOf(view, section)
    return section and (view .. ":" .. section) or view
end

local function currentKey()
    local s = Activity.state()
    local view = byKey[s.view]
    return keyOf(view.key, view.sections and (s.sections[view.key] or view.sections[1]))
end

local function seat(h)
    if h.seated then
        return
    end
    h.seated = true
    local pane = paneFor(h.key)
    if h.win then
        return h.win.hostIn(pane)
    end
    local f = h.frame
    f:SetParent(pane)
    f:ClearAllPoints()
    -- beside a list, the panel sits at the tab's right edge, where the list leaves it room
    local edge = LISTS[h.key] and "RIGHT" or "LEFT"
    local x = edge == "RIGHT" and -8 or 8
    f:SetPoint("TOP" .. edge, pane, "TOP" .. edge, x, -8)
    f:SetPoint("BOTTOM" .. edge, pane, "BOTTOM" .. edge, x, 8)
end

local function anyShown()
    -- a bank window opened away, as last seen, is no reason to keep the panel open
    for _, h in pairs(hosts) do
        if h.seated and h.frame:IsShown() and not (h.win and h.win.offline) then
            return true
        end
    end
    return false
end

local function shownChanged(h)
    local now = h.frame:IsShown()
    if now == h.last then
        return
    end
    h.last = now
    if not h.seated or Activity.painting then
        return
    end
    local s = Activity.state()
    if now then
        -- at a place the arrival has already picked its view; the guild vault is the one place that has none
        if not ARRIVE[ns.where() or ""] then
            s.view = h.view
            if h.section then
                s.sections[h.view] = h.section
            end
        end
        if not s.open then
            s.open, Activity.autoOpened = true, true
        end
        Activity.sync()
    elseif Activity.autoOpened and not anyShown() then
        s.open, Activity.autoOpened = false, nil
        Activity.sync()
    end
end

-- a whole window (win) fills its tab and seats itself; a side panel keeps its own width at its tab's left edge
function Activity.adopt(frame, view, section, win)
    if not frame or hosts[frame] then
        return
    end
    local h =
        { frame = frame, view = view, section = section, key = keyOf(view, section), win = win, last = frame:IsShown() }
    hosts[frame] = h
    for _, method in ipairs({ "Show", "Hide", "SetShown" }) do
        local original = frame[method]
        frame[method] = function(self, ...)
            original(self, ...)
            shownChanged(h)
        end
    end
    if Activity.frame then
        seat(h)
    end
end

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

-- away, the bank and guild bank tabs open the window as last seen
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

-- The Queue panel beside an away list: the place's action, drawn greyed with where it works, never hidden.
function Activity.queuePanel(pane, spec, where)
    local p = CreateFrame("Frame", nil, pane)
    p:SetPoint("TOPRIGHT", pane, "TOPRIGHT", -8, -8)
    p:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -8, 8)
    p:SetWidth(QUEUE_W - 16)
    p.bg = Skin.tex(p, "BACKGROUND", "bg")
    p.bg:SetAllPoints()
    Skin.border(p)
    p.title = Skin.fs(p, 14, "text", "LEFT")
    p.title:SetPoint("TOPLEFT", p, "TOPLEFT", 10, -10)
    p.title:SetText(spec.title or "Queue")
    local last = p.title
    for i, label in ipairs({ spec.action, spec.action2 }) do
        local b = Skin.button(p, label, QUEUE_W - 36, 30, 13)
        b:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, i == 1 and -10 or -6)
        b:SetAlpha(0.45)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
            GameTooltip:AddLine(label, 1, 1, 1)
            GameTooltip:AddLine(where .. ".", 0.8, 0.8, 0.8)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        if i == 1 then
            p.action = b
        end
        last = b
    end
    p.note = Skin.fs(p, 12, "dim", "LEFT")
    p.note:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -10)
    p.note:SetPoint("RIGHT", p, "RIGHT", -10, 0)
    p.note:SetText(spec.note)
    p:Hide()
    return p
end

-- the inbox is dated by when it was last read, which a mailbox visit that never opened it would not show
function Activity.inboxSeen()
    local api = SignedSealedDelivered and SignedSealedDelivered.API
    if not api then
        return ""
    end
    local _, takenAt = api.GetInbox()
    if not takenAt then
        return "never seen on this character"
    end
    return "as last seen " .. Logic.ago(time() - takenAt)
end

function Activity.paintTabs()
    local s = Activity.state()
    local view = byKey[s.view]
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
    local f = Activity.frame
    local viewAway = awayFrom(view.key)
    for _, b in ipairs(Activity.secTabs) do
        b:SetAlpha(viewAway and b.name and AT_ONLY[view.key .. ":" .. b.name] and 0.45 or 1)
    end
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
        Activity.banner.when:SetText(
            keyOf(view.key, pick) == "mail:Inbox" and Activity.inboxSeen()
                or ns.visitText and ns.visitText(nil, view.key)
                or ""
        )
        top = top + BAN_H
    end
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
    Activity.painting = true
    if f:IsShown() then
        openAway(key)
    end
    local filled = false
    local here = ns.where()
    for k, l in pairs(LISTS) do
        if l.t then
            local away = l.at and here ~= l.at and l.away or nil
            l.t.away = away and true or nil
            l.t.cols = away and away.cols or l.cols
            ns.PlaceList.setRight(l.t, away and QUEUE_W or l.right)
            l.t.frame:SetShown(not l.at or here == l.at or away ~= nil)
            if l.queue then
                l.queue:SetShown(away ~= nil)
            end
            if k == key and l.t.frame:IsShown() then
                filled = true
            end
        end
    end
    -- Buy and Auctions draw themselves, at the auction house or away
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
    Activity.painting = nil
    Activity.bodyTitle:SetShown(not filled)
    Activity.bodyNote:SetShown(not filled)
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

local function tab(parent, label, onClick)
    local b = Skin.button(parent, label, 100, 30, 13)
    b.active = Skin.tex(b, "BORDER", "tabOn")
    b.active:SetAllPoints()
    b.active:Hide()
    b:SetWidth(math.max(80, (b.text:GetStringWidth() or 50) + 28))
    b:SetScript("OnClick", onClick)
    return b
end

function Activity.build()
    if Activity.frame or not inv() then
        return
    end
    local host = inv()
    local f = CreateFrame("Frame", "GoingForASongActivity", host)
    Activity.frame = f
    f:SetFrameLevel((host:GetFrameLevel() or 1) + 5)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetResizable(true)
    f:SetClampedToScreen(true)
    if f.SetResizeBounds then
        f:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H)
    elseif f.SetMinResize then
        f:SetMinResize(MIN_W, MIN_H)
    end
    f.bg = Skin.tex(f, "BACKGROUND", "bg")
    f.bg:SetAllPoints()
    Skin.border(f)
    f:Hide()

    local top = CreateFrame("Frame", nil, f)
    top:SetPoint("TOPLEFT", 1, -1)
    top:SetPoint("TOPRIGHT", -1, -1)
    top:SetHeight(TOP_H)
    top:EnableMouse(true)
    top:RegisterForDrag("LeftButton", "RightButton")
    top:SetScript("OnDragStart", titleDragStart)
    top:SetScript("OnDragStop", titleDragStop)
    local rule = Skin.tex(top, "BORDER", "border")
    rule:SetPoint("BOTTOMLEFT")
    rule:SetPoint("BOTTOMRIGHT")
    rule:SetHeight(1)

    Activity.tabs = {}
    local prev
    for _, v in ipairs(Activity.VIEWS) do
        local b = tab(top, v.name, function()
            Activity.state().view = v.key
            Activity.paintTabs()
        end)
        b.key = v.key
        if prev then
            b:SetPoint("LEFT", prev, "RIGHT", 4, 0)
        else
            b:SetPoint("LEFT", top, "LEFT", 8, 0)
        end
        prev = b
        Activity.tabs[#Activity.tabs + 1] = b
    end

    local game = Skin.button(top, "Show the game's window", 170, 26, 12)
    game:SetPoint("RIGHT", top, "RIGHT", -8, 0)
    game:SetScript("OnClick", function()
        Activity.showGame()
    end)
    game:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
        GameTooltip:AddLine("Show the game's window", 1, 1, 1)
        GameTooltip:AddLine(
            "Uses the game's own window here and hides this panel until you leave. The Activity tab brings it back.",
            0.8,
            0.8,
            0.8,
            true
        )
        GameTooltip:Show()
    end)
    game:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    Activity.gameButton = game

    local sec = CreateFrame("Frame", nil, f)
    sec:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, 0)
    sec:SetPoint("TOPRIGHT", top, "BOTTOMRIGHT", 0, 0)
    sec:SetHeight(SEC_H)
    Activity.secRow = sec
    Activity.secTabs = {}
    prev = nil
    for i = 1, 5 do
        local b = tab(sec, "", function(self)
            local s = Activity.state()
            s.sections[s.view] = self.name
            Activity.paintTabs()
        end)
        b:SetHeight(24)
        b.name = false
        if prev then
            b:SetPoint("LEFT", prev, "RIGHT", 4, 0)
        else
            b:SetPoint("LEFT", sec, "LEFT", 8, 0)
        end
        prev = b
        Activity.secTabs[i] = b
    end

    -- in the tab row, not in Buy's pane, so it stays put whatever Buy becomes
    local scan = Skin.button(sec, "Full scan", 130, 24, 12)
    scan:SetPoint("RIGHT", sec, "RIGHT", -8, 0)
    scan:SetScript("OnClick", function(self)
        local ok, why = GR.StartScan("full")
        self.why = not ok and why or nil
        Activity.paintScan()
        self:GetScript(self.why and self:IsMouseOver() and "OnEnter" or "OnLeave")(self)
    end)
    scan:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
        GameTooltip:AddLine("Full scan", 1, 1, 1)
        GameTooltip:AddLine(
            "Reads every auction on the auction house at once, for prices. The game allows one every 15 minutes.",
            0.8,
            0.8,
            0.8,
            true
        )
        local at = GR.GetLastScan and GR.GetLastScan().fullAt
        GameTooltip:AddLine(
            at and ("Last full scan: " .. date("%b ", at) .. tonumber(date("%d", at)) .. date(", %H:%M", at))
                or "Last full scan: none yet",
            0.8,
            0.8,
            0.8
        )
        if self.why then
            GameTooltip:AddLine("Not started: " .. self.why .. ".", 1, 0.4, 0.4, true)
        end
        GameTooltip:Show()
    end)
    scan:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    scan:Hide()
    Activity.scanButton = scan

    local body = CreateFrame("Frame", nil, f)
    Activity.body = body
    Activity.bodyTitle = Skin.fs(body, 16, "text", "LEFT")
    Activity.bodyTitle:SetPoint("TOPLEFT", body, "TOPLEFT", 12, -12)
    Activity.bodyNote = Skin.fs(body, 13, "dim", "LEFT")
    Activity.bodyNote:SetPoint("TOPLEFT", Activity.bodyTitle, "BOTTOMLEFT", 0, -6)
    Activity.bodyNote:SetPoint("RIGHT", body, "RIGHT", -12, 0)
    -- Sell has no list of its own: Inventory's Auction view is where an item is picked
    local open = Skin.button(body, "Open Inventory: Auction view", 220, 26, 12)
    open:SetPoint("TOPLEFT", Activity.bodyNote, "BOTTOMLEFT", 0, -10)
    open:SetScript("OnClick", function()
        local B = ns.bags
        B.setShown(true)
        if B.state().area ~= "gfas:auction" then
            B.state().area = "gfas:auction"
            B.offset = 0
        end
        B.update()
    end)
    open:Hide()
    Activity.pickButton = open
    for key, l in pairs(LISTS) do
        local view, section = key:match("^(.-):(.+)$")
        local pane = paneFor(keyOf(view, section))
        l.t = ns.PlaceList.new(pane, l.area, l.cols, l.right)
        l.t.labels, l.t.widths = l.labels, l.widths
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

    local ban = CreateFrame("Frame", nil, f)
    ban:SetHeight(BAN_H)
    ban.bg = Skin.tex(ban, "BACKGROUND", "awayBg")
    ban.bg:SetAllPoints()
    ban.tag = Skin.fs(ban, 12, "away", "LEFT")
    ban.tag:SetPoint("LEFT", ban, "LEFT", 10, 0)
    ban.tag:SetText("Away")
    ban.text = Skin.fs(ban, 13, "text", "LEFT")
    ban.text:SetPoint("LEFT", ban.tag, "RIGHT", 10, 0)
    ban.when = Skin.fs(ban, 12, "dim", "RIGHT")
    ban.when:SetPoint("RIGHT", ban, "RIGHT", -10, 0)
    ban:Hide()
    Activity.banner = ban
    local edge = CreateFrame("Frame", nil, f)
    edge:SetAllPoints(f)
    edge:SetFrameLevel((f:GetFrameLevel() or 1) + 15)
    Skin.border(edge, "away")
    edge:Hide()
    Activity.awayEdge = edge

    local sizer = CreateFrame("Button", nil, f)
    sizer:SetSize(16, 16)
    sizer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
    sizer:SetFrameLevel((f:GetFrameLevel() or 1) + 20)
    sizer:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    sizer:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    sizer:SetScript("OnMouseDown", function()
        if not locked() then
            f:StartSizing("BOTTOMRIGHT")
        end
    end)
    sizer:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        local s = Activity.state()
        local w, h = f:GetWidth(), f:GetHeight()
        -- docked, the shared edge is the pair's: stretching it resizes Inventory along with the panel
        if s.docked and ns.bags.resizeTo then
            local host = inv()
            if Dock.beside(s.side) then
                ns.bags.resizeTo(host:GetWidth(), h)
            else
                ns.bags.resizeTo(w, host:GetHeight())
            end
        end
        local old = s.size or {}
        s.size = {
            w = (s.docked and not Dock.beside(s.side)) and (old.w or W) or w,
            h = (s.docked and Dock.beside(s.side)) and (old.h or H) or h,
        }
        if not s.docked then
            local r = rect(f)
            if r then
                s.pos = { left = r.left, top = r.top }
            end
        end
        Activity.apply()
    end)
    sizer:SetScript("OnDoubleClick", function()
        Activity.state().size = nil
        Activity.apply()
    end)

    local p = CreateFrame("Frame", nil, host)
    p:SetFrameLevel((f:GetFrameLevel() or 1) + 30)
    Skin.border(p, "accent")
    p.label = Skin.fs(p, 13, "accent", "RIGHT")
    p.label:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -10, 8)
    p.label:SetText("Release to dock")
    p:Hide()
    Activity.preview = p

    Activity.paintTabs()
end

-- The Activity button, a tab on the outside of Inventory's right edge; it moves inside only when the screen ends there.
function Activity.placeButton()
    local b, host = Activity.button, inv()
    if not (b and host) then
        return
    end
    local s = Activity.state()
    -- docked on the right, the open panel covers the tab's place, so the tab rides on the panel's outer edge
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

-- Inventory redraws on every arrival and leaving, so this is where the panel follows you to a place and back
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
    if was == "auction" then
        ns.bags.leaveAuctionView()
    end
    if here == "auction" then
        ns.bags.showAuctionView()
    end
    if here and ns.noteVisit and here ~= "bank" then
        ns.noteVisit(here)
    end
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
    Activity.sync()
end

-- the cog's Reset window layout: docked beside Inventory again, where it first opens, at its first size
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
