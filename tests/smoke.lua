-- Loads every addon file against stubbed WoW globals and walks the UI.
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL " .. msg) end end

local frames, events = {}, {}
local Frame = {}
Frame.__index = function(t, k)
    local m = rawget(Frame, k)
    if m then return m end
    return function() end
end
function Frame.SetSize(self, w, h) self.w, self.h = w, h end
function Frame.SetWidth(self, w) self.w = w end
function Frame.SetHeight(self, h) self.h = h end
function Frame.GetWidth(self) return rawget(self, "w") or 100 end
function Frame.GetHeight(self) return rawget(self, "h") or 400 end
function Frame.GetStringWidth(self) return 5 * #(rawget(self, "text") or "") end
function Frame.GetStringHeight(self) return 14 end
function Frame.SetText(self, t) self.text = t end
function Frame.GetText(self) return rawget(self, "text") or "" end
function Frame.SetChecked(self, c) self.checked = c end
function Frame.GetChecked(self) return rawget(self, "checked") end
function Frame.Show(self) self.shown = true; if rawget(self, "scripts").OnShow then self.scripts.OnShow(self) end end
function Frame.Hide(self) self.shown = false; if rawget(self, "scripts").OnHide then self.scripts.OnHide(self) end end
function Frame.SetShown(self, s) if s then self:Show() else self:Hide() end end
function Frame.IsShown(self) return rawget(self, "shown") and true or false end
function Frame.SetScript(self, name, fn) self.scripts[name] = fn end
function Frame.HookScript(self, name, fn)
    local old = self.scripts[name]
    self.scripts[name] = old and function(...) old(...); fn(...) end or fn
end
function Frame.RegisterEvent(self, e) events[e] = events[e] or {}; table.insert(events[e], self) end
function Frame.CreateTexture(self) return Frame.new() end
function Frame.CreateFontString(self) return Frame.new() end
function Frame.GetParent(self) return self.parent end
function Frame.SetEnabled(self, e) self.enabled = e end
function Frame.IsMouseOver() return false end
function Frame.new(parent)
    local f = setmetatable({ scripts = {}, parent = parent }, Frame)
    frames[#frames + 1] = f
    return f
end
function Frame.SetParent(self, p) self.parent = p end

function CreateFrame(kind, name, parent, template)
    local f = Frame.new(parent)
    f.kind, f.template = kind, template
    if name then _G[name] = f end
    return f
end
UIParent = Frame.new()
MerchantFrame = Frame.new(); MerchantFrame.h = 447
local tipLines = {}
GameTooltip = setmetatable({}, { __index = function() return function() end end })
function GameTooltip:AddLine(t) tipLines[#tipLines + 1] = t end
function GameTooltip:SetBagItem() end

STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
ITEM_QUALITY_COLORS = {}
for q = 0, 5 do ITEM_QUALITY_COLORS[q] = { r = 1, g = 1, b = 1 } end
NUM_BAG_SLOTS = 4
tinsert = table.insert
UISpecialFrames = {}
SlashCmdList = {}
function geterrorhandler() return function(e) error(e) end end
date = os.date
time = os.time

local tickers = {}
C_Timer = {
    After = function(_, fn) fn() end,
    NewTicker = function(_, fn)
        local t = { cancelled = false, fn = fn }
        function t:Cancel() self.cancelled = true end
        tickers[#tickers + 1] = t
        return t
    end,
}
local function flush()
    while #tickers > 0 do
        local t = table.remove(tickers, 1)
        for _ = 1, 200 do if t.cancelled then break end t.fn() end
    end
end

-- bags: [bag][slot] = info + item data
local bagItems = {
    [0] = {
        { itemID = 1, name = "Linen Cloth", quality = 1, count = 20, price = 13, ah = 15, bound = false },
        { itemID = 2, name = "Light Leather Bracers", quality = 2, count = 1, price = 84, bound = true, set = "Feral" },
        { itemID = 3, name = "Ruined Pelt", quality = 0, count = 5, price = 3 },
        { itemID = 4, name = "Silk Robe", quality = 2, count = 1, price = 5000, ah = 5500 },
        { itemID = 5, name = "Smoldering Rune", quality = 3, count = 1, price = 12000, ah = 180000, boe = true },
    },
}
local used = {}
C_Container = {
    GetContainerNumSlots = function(bag) return bag == 0 and 5 or 0 end,
    GetContainerItemInfo = function(bag, slot)
        local it = bagItems[bag] and bagItems[bag][slot]
        if not it or used[it.itemID] then return nil end
        return { itemID = it.itemID, stackCount = it.count, iconFileID = 100 + it.itemID, isBound = it.bound,
            hyperlink = "item:" .. it.itemID, quality = it.quality, isLocked = false }
    end,
    GetContainerItemEquipmentSetInfo = function(bag, slot)
        local it = bagItems[bag][slot]
        return it.set and true or false, it.set
    end,
    UseContainerItem = function(bag, slot) used[bagItems[bag][slot].itemID] = true end,
}
local byId = {}
for _, it in ipairs(bagItems[0]) do byId[it.itemID] = it end
C_Item = {
    GetItemInfo = function(x)
        local id = tonumber(tostring(x):match("%d+"))
        local it = byId[id]
        if not it then return nil end
        return it.name, "|cffffffff|Hitem:" .. id .. "|h[" .. it.name .. "]|h|r", it.quality, 1, 1, "T", "S", 20, "", 100 + id, it.price, 0, 0, it.boe and 2 or 0
    end,
}
Auctionator = { API = { v1 = {
    GetAuctionPriceByItemID = function(_, id) return byId[id] and byId[id].ah end,
    GetAuctionAgeByItemID = function(_, id) return 1 end,
    RegisterForDBUpdate = function(_, fn) _G.scanFire = fn end,
} } }
_G.EUI_CategoryManager = {
    ClassifyItem = function(self, link, id) return id <= 2 and 1 or 2 end,
    GetCategories = function() return { { name = "Armor" }, { name = "Miscellaneous" } } end,
}
ForeverMailDB = { profile = { receivedHistory = {
    { subject = "Auction successful: Linen Cloth" }, { subject = "Auction expired: Silk Robe" },
} } }

buybackList = {}
function hooksecurefunc(name, fn) _G["__hook_" .. name] = fn end
function BuybackItem() end
GetNumBuybackItems = function() return #buybackList end
GetBuybackItemLink = function(i) return "|Hitem:" .. buybackList[i].id .. "|h[x]|h" end
GetBuybackItemInfo = function(i) return "x", 1, 0, buybackList[i].qty end

local ns = {}
for _, f in ipairs({ "Logic.lua", "Core.lua", "Skin.lua", "UI.lua", "Options.lua" }) do
    local chunk, err = loadfile(f)
    assert(chunk, err)
    chunk("GoingForASong", ns)
end

local function fire(event, arg)
    for _, fr in ipairs(events[event] or {}) do
        if fr.scripts.OnEvent then fr.scripts.OnEvent(fr, event, arg) end
    end
    flush()
end

fire("ADDON_LOADED", "GoingForASong")
check(SaibaSelloutDB and SaibaSelloutDB.opts.grayOn == true, "defaults filled, gray selling on")
fire("PLAYER_LOGIN")
if scanFire then scanFire() end
check(SaibaSelloutDB.lastScan ~= nil, "scan hook records the time")

-- open a vendor: gray auto-sell runs (Ruined Pelt) and the window builds
fire("MERCHANT_SHOW")
check(ns.merchantOpen, "merchant open")
check(used[3] == true, "gray item sold on open")
check(#SaibaSelloutDB.sold >= 1 and SaibaSelloutDB.sold[1].how == "Gray", "gray sale recorded in history")
check(ns.ui.frame and ns.ui.frame:IsShown(), "window shown")

local ui = ns.ui
-- each primary tab and option sub-tab renders without error
SaibaSelloutDB.opts.queueOn = false
ui.setTab("queue"); ns.updateUI()
check(ui.tab == "queue" and ui.queueOffPanel:IsShown(), "queue tab stays and shows the turn-on panel when the rule is off")
SaibaSelloutDB.opts.queueOn = true
for _, tab in ipairs({ "sell", "queue", "sold", "options" }) do
    ui.setTab(tab); ns.updateUI()
end
for _, sub in ipairs({ "selling", "ignored", "queueopt", "warnings", "display" }) do
    ui.setTab("options", true); ui.setSub(sub)
end
ui.setTab("sell")

-- queue: Silk Robe and Linen Cloth qualify at 20%, Smoldering Rune does not
local q = ns.queue()
local names = {}
for _, e in ipairs(q) do names[e.name] = true end
check(names["Silk Robe"], "robe queued"); check(names["Linen Cloth"], "linen queued"); check(not names["Smoldering Rune"], "rune kept for AH")

-- clicks: right hides, middle auto-sells, gear set refuses auto-sell
local function rowFor(name)
    for _, r in ipairs(ui.rows) do
        local rec = rawget(r, "rec")
        if type(rec) == "table" and rec.e and rec.e.name == name then return r end
    end
end
ui.setTab("sell"); ns.updateUI()
local rune = rowFor("Smoldering Rune")
check(rune ~= nil, "rune row exists")
ui.onRowClick(rune, "RightButton")
check(SaibaSelloutDB.ignore[5] == true, "right-click ignores")
local bracers = rowFor("Light Leather Bracers")
ui.onRowClick(bracers, "MiddleButton")
check(SaibaSelloutDB.auto[2] == nil, "gear set not added to auto-sell")
local linen = rowFor("Linen Cloth")
ui.onRowClick(linen, "MiddleButton")
check(SaibaSelloutDB.auto[1] == true, "middle-click adds to auto-sell")

-- confirmation: bracers are set and bound, so a left-click opens the window and sells only after Sell
local before = #SaibaSelloutDB.sold
ui.onRowClick(bracers, "LeftButton")
check(ui.modal and ui.modal:IsShown(), "confirmation opens for a gear set item")
check(#SaibaSelloutDB.sold == before, "nothing sold before confirming")
ui.modal.noAsk:SetChecked(true)
ui.modal.ok.scripts.OnClick(); flush()
check(#SaibaSelloutDB.sold == before + 1, "sold after confirming")
check(SaibaSelloutDB.noAsk[2] and SaibaSelloutDB.noAsk[2].bound, "do not ask again saved")

-- auto-sell on the next visit sells Linen Cloth, never the gear set item
fire("MERCHANT_CLOSED"); used[1] = nil
fire("MERCHANT_SHOW")
check(used[1] == true, "auto-sell list sold on open")

-- sell all with flagged items opens the many-item window
fire("MERCHANT_CLOSED"); used = {}
SaibaSelloutDB.ignore = {}; SaibaSelloutDB.auto = {}
SaibaSelloutDB.opts.grayOn = false; SaibaSelloutDB.opts.warnQuality = 2
fire("MERCHANT_SHOW")
ui.setTab("queue"); ns.updateUI()
ns.sellQueue(); flush()
check(ui.modal:IsShown(), "sell all asks about flagged items")
ui.modal.rows[1].check:SetChecked(true)
ui.modal.ok.scripts.OnClick(); flush()

-- sold tab groups this session
ui.setTab("sold"); ns.updateUI()
check(ui.rows[1].rec and ui.rows[1].rec.kind == "header" and ui.rows[1].rec.title == "This session", "sold tab starts with this session")

-- custom mouse buttons: left hides, right sells
SaibaSelloutDB.opts.clickLeft, SaibaSelloutDB.opts.clickRight = "ignore", "sell"
SaibaSelloutDB.opts.warnQuality = 0; SaibaSelloutDB.opts.warnValueOn = false; SaibaSelloutDB.opts.warnBound = false
ui.setTab("sell"); ns.updateUI()
local robe = rowFor("Silk Robe")
if robe then
    ui.onRowClick(robe, "LeftButton")
    check(SaibaSelloutDB.ignore[4] == true, "left-click set to hide ignores the item")
end
local linen2 = rowFor("Linen Cloth")
if linen2 then
    local sold = #SaibaSelloutDB.sold
    ui.onRowClick(linen2, "RightButton")
    check(#SaibaSelloutDB.sold == sold + 1, "right-click set to sell sells the item")
end
SaibaSelloutDB.opts.clickMiddle = "none"
check(ns.Logic.clickAction(SaibaSelloutDB.opts, "MiddleButton") == "none", "middle-click can do nothing")

-- buying an item back marks its sale in the history
local sale = SaibaSelloutDB.sold[#SaibaSelloutDB.sold]
buybackList = { { id = sale.itemID, qty = sale.count } }
fire("MERCHANT_UPDATE")
__hook_BuybackItem(1)
check(sale.back ~= nil, "buyback marks the sale")

-- window size option rescales the window
SaibaSelloutDB.opts.windowScale = 0.75
ns.updateUI()
check(ui.appliedScale == 0.75, "window scale applied live")
SaibaSelloutDB.opts.windowScale = 1
ns.updateUI()

-- debug slash command and skin names
SlashCmdList.SELLOUT("debug")
check(ns.skinName == "blizzard", "plain look without a skin addon")

-- EllesmereUI facade arrives later and restyles
ns.euiS = { GetPanelColor = function() return 0.05, 0.05, 0.05, 0.95 end, GetAccentColor = function() return 0.8, 0.1, 0.1 end,
    GetFont = function() return "Fonts\\ARIALN.TTF", "" end, Button = function() end, Checkbox = function() end, EditBox = function() end }
ns.Skin.detect()
check(ns.skinName == "ellesmere", "EllesmereUI look applied")
check(ns.Skin.style.accent[1] == 0.8, "accent colour taken from EllesmereUI")

print(fails == 0 and "ok" or (fails .. " failures"))
os.exit(fails == 0 and 0 or 1)
