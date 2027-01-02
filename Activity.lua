local _, ns = ...
local Shared = {}
ns.ActivityShared = Shared
local Activity = {}
ns.activity = Activity

local W, H, MIN_W, MIN_H, MAX_W, MAX_H = 720, 600, 318, 400, 1400, 1200
local NARROW_W = 318
local TOP_H, SEC_H, BTN, BAN_H, QUEUE_W = 44, 30, 36, 30, 236

Activity.VIEWS = {
    {
        key = "auction",
        name = "Auction House",
        tabs = { "Buy", "Sell", "Auctions" },
        sections = { "Buy", "Sell", "Auctions", "History", "Settings" },
    },
    {
        key = "mail",
        name = "Mailbox",
        tabs = { "Inbox", "Send" },
        sections = { "Inbox", "Send", "History", "Settings" },
    },
    {
        key = "vendor",
        name = "Vendor",
        tabs = { "Sell", "Auto-Sell", "Buyback" },
        sections = { "Sell", "Auto-Sell", "Buyback", "History", "Settings" },
    },
    { key = "bank", name = "Bank" },
    { key = "guild", name = "Guild Bank" },
}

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

local PLACE = { bank = "bank", vendor = "vendor", auction = "auction", mail = "mail" }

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
local ARRIVE =
    { vendor = { "vendor", "Sell" }, auction = { "auction", "Sell" }, mail = { "mail", "Inbox" }, bank = { "bank" } }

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

Shared.W = W
Shared.NARROW_W = NARROW_W
Shared.H = H
Shared.MIN_W = MIN_W
Shared.MIN_H = MIN_H
Shared.MAX_W = MAX_W
Shared.MAX_H = MAX_H
Shared.TOP_H = TOP_H
Shared.SEC_H = SEC_H
Shared.BTN = BTN
Shared.BAN_H = BAN_H
Shared.QUEUE_W = QUEUE_W
Shared.LISTS = LISTS
Shared.PLACE = PLACE
Shared.ARRIVE = ARRIVE
Shared.GAME = GAME
Shared.gameFrame = gameFrame
Shared.visitHidden = visitHidden
Shared.byKey = byKey
Shared.inv = inv
Shared.locked = locked
