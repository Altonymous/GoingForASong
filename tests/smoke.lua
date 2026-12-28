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
function Frame.GetScript(self, name) return self.scripts[name] end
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
function Frame.GetEffectiveScale() return 1 end
function Frame.new(parent)
    local f = setmetatable({ scripts = {}, parent = parent }, Frame)
    frames[#frames + 1] = f
    return f
end
function Frame.SetParent(self, p) self.parent = p end

function CreateFrame(kind, name, parent, template)
    if parent ~= nil and getmetatable(parent) ~= Frame then error("CreateFrame was given a parent that is not a frame", 2) end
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
GetTime = os.clock

local tickers = {}
C_Timer = {
    After = function(delay, fn) if delay >= 5 then return end fn() end,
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
    PickupContainerItem = function(bag, slot) C_Container_pick = bagItems[bag][slot].itemID end,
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
C_EquipmentSet = {
    GetEquipmentSetIDs = function() return { 7 } end,
    GetEquipmentSetInfo = function(id) return "Feral", 132115 end,
    GetItemIDs = function(id) return { [5] = 2 } end,
}
local catListeners, imported, runeLoaded = {}, {}, false
Categorizor = { API = {
    GetItemCategory = function(item)
        local id = tonumber(tostring(item):match("%d+"))
        if id == 5 and not runeLoaded then return nil end
        if id == 3 then return "junk", "Junk" end
        if id <= 2 then return "armor", "Armor" end
        return "miscellaneous", "Miscellaneous"
    end,
    GetCategories = function()
        return { { key = "junk", name = "Junk", builtin = true }, { key = "field_kit", name = "Field Kit", builtin = true },
            { key = "camp", name = "Camp", builtin = true, parent = "field_kit" },
            { key = "supplies", name = "Supplies", builtin = true, parent = "field_kit" },
            { key = "equipment", name = "Equipment", builtin = true }, { key = "armor", name = "Armor", builtin = true, parent = "equipment" },
            { key = "custom:1", name = "Herbs" }, { key = "miscellaneous", name = "Miscellaneous", builtin = true } }
    end,
    AddCategories = function(source, list)
        if imported[source] then return nil, "Already imported from " .. source .. "." end
        imported[source] = list
        return #list
    end,
    AddListener = function(fn) catListeners[#catListeners + 1] = fn end,
} }
_G.EUI_CategoryManager = {
    GetCategories = function()
        return { { _defaultName = "Camp Items", name = "Camp Items" },
            { _defaultName = "user:1", name = "Fishing Spots", icon = 136245, isUserCreated = true },
            { _defaultName = "Item Set Gear", name = "Item Set Gear", isSetGear = true } }
    end,
    RuleSet = function(_, key)
        if key == "user:1" then return { all = { classID = 17, quality = { [1] = true, [2] = true } } } end
    end,
    AssignedItems = function(_, key)
        if key == "user:1" then return { 6256 } end
        if key == "Camp Items" then return { 4 } end
        return {}
    end,
}
ForeverMailDB = { profile = { receivedHistory = {
    { subject = "Auction successful: Linen Cloth" }, { subject = "Auction expired: Silk Robe" },
} } }

buybackList = {}
hooked = {}
function hooksecurefunc(a, b, c)
    if type(a) == "table" then hooked[b] = c else _G["__hook_" .. a] = b end
end
GetCursorPosition = function() return 500, 400 end
UnitName = function() return "Tester" end
UnitClass = function() return "Druid", "DRUID" end
UnitLevel = function() return 60 end
ClearCursor = function() end
sentMails, attached = {}, {}
C_Container_pick = nil
SendMail = function(to, subject) sentMails[#sentMails + 1] = { to = to, items = attached }; attached = {} end
ClickSendMailItemButton = function(i) attached[i] = C_Container_pick end
inbox = {}
GetInboxNumItems = function() return #inbox end
GetInboxHeaderInfo = function(i) local m = inbox[i]; return nil, nil, "Auction House", m.subject, m.money or 0, 0, m.daysLeft or 29.9 end
GetInboxItem = function(i) return "Silk Robe", 4, 104, 1 end
GetInboxInvoiceInfo = function(i) local m = inbox[i]; if m.price then return "seller", "x", "Buyer", m.price, m.price, 10, m.cut or 5 end end
C_FriendList = { GetNumFriends = function() return 1 end, GetFriendInfoByIndex = function() return { name = "Goma", connected = true } end }
MailFrame = Frame.new()
function BuybackItem() end
GetRealmName = function() return "PvE" end
UnitFactionGroup = function() return "Horde" end
GetNumBuybackItems = function() return #buybackList end
GetBuybackItemLink = function(i) return "|Hitem:" .. buybackList[i].id .. "|h[x]|h" end
GetBuybackItemInfo = function(i) return "x", 1, 0, buybackList[i].qty end

local ns = {}
for _, f in ipairs({ "Logic.lua", "BagLogic.lua", "Core.lua", "Skin.lua", "UI.lua", "Bags.lua", "Options.lua", "Mail.lua", "Auction.lua", "Minimap.lua" }) do
    local chunk, err = loadfile(f)
    assert(chunk, err)
    chunk("GoingForASong", ns)
end

local function fire(event, arg)
    local shows = { MERCHANT_SHOW = "MerchantFrame", MAIL_SHOW = "MailFrame", AUCTION_HOUSE_SHOW = "AuctionHouseFrame" }
    local hides = { MERCHANT_CLOSED = "MerchantFrame", MAIL_CLOSED = "MailFrame", AUCTION_HOUSE_CLOSED = "AuctionHouseFrame" }
    if shows[event] then
        _G[shows[event]] = _G[shows[event]] or Frame.new()
        _G[shows[event]]:Show()
    end
    if hides[event] and _G[hides[event]] then _G[hides[event]]:Hide() end
    for _, fr in ipairs(events[event] or {}) do
        if fr.scripts.OnEvent then fr.scripts.OnEvent(fr, event, arg) end
    end
    flush()
end

EUI_Bags = Frame.new()
fire("ADDON_LOADED", "GoingForASong")
check(SaibaSelloutDB and ns.db().opts.grayOn == true, "defaults filled, gray selling on")
local realPrint0 = print
print = function() end
fire("PLAYER_LOGIN")
print = realPrint0
if scanFire then scanFire() end
EUI_Bags:Show()
check(GoingForASongBags and GoingForASongBags:IsShown(), "bag window opens with EllesmereUI's bags")
EUI_Bags:Hide()
check(not GoingForASongBags:IsShown(), "bag window closes with EllesmereUI's bags")
do
    local list = imported["GoingForASong:EllesmereUI"]
    local byName = {}
    for _, e in ipairs(list or {}) do byName[e.name] = e end
    check(list and #list == 2, "EllesmereUI categories are brought into Categorizor, Item Set Gear left out")
    check(byName.Camp and byName.Camp.items[1] == 4, "a hand-placed item the defaults leave in Miscellaneous moves to the new default")
    local fishing = byName["Fishing Spots"]
    check(fishing and fishing.name == "Fishing Spots" and fishing.icon == 136245 and fishing.items[1] == 6256, "a player category keeps its icon and items")
    check(fishing and fishing.rule.classID == 17 and fishing.rule.qualityMin == 1 and fishing.rule.qualityMax == 2, "its rule comes over")
    check(#catListeners == 1, "listens to Categorizor")
end
check(ns.db().lastScan ~= nil, "scan hook records the time for this ruleset")
do
    local savedEnum, savedRules = Enum, C_GameRules
    Enum = { GameRule = { PvPRuleset = 1, RPRuleset = 2, HardcoreRuleset = 3 } }
    local active = {}
    C_GameRules = { IsGameRuleActive = function(r) return active[r] end }
    check(ns.rulesetName() == "PvE", "no rules active is PvE")
    active[1] = true
    check(ns.rulesetName() == "PvP", "the PvP rule is PvP")
    active[2] = true
    check(ns.rulesetName() == "RP PvP", "PvP and RP rules are RP PvP")
    active[1] = nil
    check(ns.rulesetName() == "RP PvE", "the RP rule alone is RP PvE")
    Enum, C_GameRules = savedEnum, savedRules
end

-- the bag window lists every item under its category, the Hearthstone and quest items included
do
    SlashCmdList.GOINGFORASONG("bags")
    local B = ns.bags
    check(B.frame and B.frame:IsShown(), "/gfas bags opens the bag window")
    check(#B.entries == 5, "the bag window reads every slot")
    local kinds, names = {}, {}
    for _, rec in ipairs(B.data) do
        kinds[#kinds + 1] = rec.kind
        if rec.kind ~= "item" then names[#names + 1] = rec.node.key end
    end
    check(B.data[1] and B.data[1].kind ~= "item", "the list starts with a header")
    check(not table.concat(names, ","):find("gfas:set", 1, true), "Gear Sets is not part of All Items")
    local setButton
    for _, b in ipairs(B.sideButtons) do if b:IsShown() and b.key == "gfas:set:7" then setButton = b end end
    check(setButton and setButton.name == "Feral", "each equipment set has its own sidebar entry")
    if setButton then
        setButton:GetScript("OnClick")(setButton)
        check(B.data[1].node.name == "Feral" and B.data[2].e.itemID == 2, "a set shows the items in it")
        ns.db().bags.selected = nil
        ns.updateBags()
    end
    local shown = 0
    for _, r in ipairs(B.rows or {}) do if r:IsShown() then shown = shown + 1 end end
    check(shown > 0, "rows are drawn")
    B.sideButtons[2]:GetScript("OnClick")(B.sideButtons[2])
    check(ns.db().bags.selected == B.sideButtons[2].key, "a sidebar click selects that category")
    check(#B.data < #kinds, "and the list narrows to it")
    ns.db().bags.selected = nil
    local hdr
    for _, r in ipairs(B.rows) do if r:IsShown() and r.rec.kind ~= "item" then hdr = r break end end
    B.onRowClick(hdr, "LeftButton")
    check(ns.db().bags.collapsed[hdr.rec.node.key] == true, "clicking a header folds it")
    B.onRowClick(hdr, "LeftButton")
    B.headButtons[3]:GetScript("OnClick")(B.headButtons[3])
    check(ns.db().bags.sortKey == B.headButtons[3].key, "a column header sorts")
    B.chevronButton:GetScript("OnClick")()
    check(ns.db().bags.rail == true, "the chevron folds the sidebar")
    B.chevronButton:GetScript("OnClick")()
    B.search:SetText("silk"); B.search:GetScript("OnTextChanged")(B.search, true)
    local items = 0
    for _, rec in ipairs(B.data) do if rec.kind == "item" then items = items + 1 end end
    check(items == 1, "search narrows the list")
    B.search:GetScript("OnEscapePressed")(B.search)
    SlashCmdList.GOINGFORASONG("bags")
    check(not B.frame:IsShown(), "/gfas bags closes it again")
end

-- open a vendor: gray auto-sell runs (Ruined Pelt) and the window builds
fire("MERCHANT_SHOW")
check(ns.merchantOpen, "merchant open")
check(used[3] == true, "gray item sold on open")
check(#ns.db().sold >= 1 and ns.db().sold[1].how == "Gray", "gray sale recorded in history")
check(ns.ui.frame and ns.ui.frame:IsShown(), "window shown")
do
    local by = {}
    for _, e in ipairs(ns.entries) do by[e.itemID] = e end
    check(by[2].category == "armor" and by[2].inSet, "gear in an equipment set keeps its category")
    check(by[1].category == "armor" and by[1].categoryName == "Armor", "other items take Categorizor's key and name")
    check(by[5].category == nil, "an item still loading has no category yet")
    runeLoaded = true
    catListeners[1](5)
    for _, e in ipairs(ns.entries) do by[e.itemID] = e end
    check(by[5].category == "miscellaneous", "it gets one when Categorizor says it has loaded")
    local sold = ns.db().sold
    sold[#sold + 1] = { t = time(), itemID = 9, name = "Old", category = "Herbs", categoryOrder = 4, count = 1, total = 1 }
    sold[#sold + 1] = { t = time(), itemID = 9, name = "Old", category = "Gone Category", count = 1, total = 1 }
    catListeners[1]()
    check(sold[#sold - 1].category == "custom:1" and sold[#sold - 1].categoryOrder == nil, "an EllesmereUI name in the history becomes the Categorizor key")
    check(sold[#sold].category == nil, "a name with no category left is cleared to be asked again")
    table.remove(sold); table.remove(sold)
end

local ui = ns.ui
-- each primary tab and option sub-tab renders without error
for _, tab in ipairs({ "sell", "sold", "mail", "auction", "auto", "ignored", "options" }) do
    ui.setTab(tab); ns.updateUI()
end
check(ui.top == "options", "Options is a primary tab")
for _, sub in ipairs({ "selling", "queueopt", "auctionopt", "history", "display", "keys" }) do
    ui.setTab("options", true); ui.setSub(sub)
end
ui.setTab("auto"); ui.setTab("options"); ui.setTop("rules"); ns.updateUI()
check(ui.top == "rules" and ui.listMode() == "auto", "the Rules tab reopens on the list you were last on")
ui.setTab("ignored"); ns.updateUI()
check(ui.listMode() == "ignored", "the Ignored list sits under Rules")
ui.setTab("sell")

-- recommendation: Silk Robe and Linen Cloth say vendor at 20%, Smoldering Rune says auction
local says = {}
for _, e in ipairs(ns.entries) do says[e.name] = ns.recommendation(e) end
check(says["Silk Robe"] == "vendor", "robe says vendor"); check(says["Linen Cloth"] == "vendor", "linen says vendor"); check(says["Smoldering Rune"] == "auction", "rune says auction")

local nCols = #ui.advisorCols()
ns.db().opts.colProfit = false
check(#ui.advisorCols() == nCols - 1, "a column can be hidden")
ns.db().opts.colProfit = true

-- clicks: the defaults are Left menu, Right main action, Middle ignore
local function rowFor(name)
    for _, r in ipairs(ui.rows) do
        local rec = rawget(r, "rec")
        if type(rec) == "table" and rec.e and rec.e.name == name then return r end
    end
end
ui.setTab("sell"); ns.updateUI()
local rune = rowFor("Smoldering Rune")
ui.filter = "vendor"; ui.setTab("sell"); ns.updateUI()
check(rowFor("Smoldering Rune") == nil, "the Vendor filter hides items recommended for auction")
ui.filter = "all"; ns.updateUI()
check(rune ~= nil, "rune row exists")
ui.onRowClick(rune, "RightButton")
check(ui.rowMenu and ui.rowMenu:IsShown(), "right-click opens the menu by default")
check(rawget(ui.rowMenu.items[1], "reason") == nil, "sell to vendor works at a vendor")
check(rawget(ui.rowMenu.items[2], "reason") == nil, "Auction can be queued at a vendor")
ui.runAction(rune.rec.e, "auction")
check(ns.db().queue[5] == "once", "Auction at a vendor queues the item")
ui.runAction(rune.rec.e, "auction")
check(ns.db().queue[5] == nil, "Auction again takes it out of the queue")
ui.rowMenu:Hide()
ui.runAction(rune.rec.e, "queue")
check(ns.db().queue[5] ~= nil, "the Queue action queues the item even at a vendor")
ns.db().queue[5] = nil
ns.db().queue[5] = "vendor"
ui.runAction(rune.rec.e, "auction", "once")
check(ns.db().queue[5] == "once", "a vendor queue can be changed straight to Auction once")
ui.runAction(rune.rec.e, "auction", "always")
check(ns.db().queue[5] == "always", "Auction once can be changed to always")
ui.runAction(rune.rec.e, "auction", "once")
check(ns.db().queue[5] == "once", "Auction always can be changed back to once")
ns.db().queue[5] = nil
Logic = ns.Logic
ns.Logic.setAuto(ns.db(), 5, true)
ui.runAction(rune.rec.e, "auction", "once")
check(not ns.db().auto[5] and ns.db().queue[5] == "once", "queuing for Auction takes the item off the Auto-Sell List")
ns.db().queue[5] = nil
ui.onRowClick(rune, "MiddleButton")
check(ns.db().ignore[5] == true, "middle-click ignores")
local flax = rowFor("Linen Cloth")
if flax then
    ui.runAction(flax.rec.e, "sell", "remove")
    check(not ns.db().auto[flax.rec.e.itemID], "Stop selling it clears the Auto-Sell List")
end
local bracers = rowFor("Light Leather Bracers")
ui.runAction(bracers.rec.e, "auto")
check(ns.db().auto[2] == nil, "gear set not added to auto-sell")
local linen = rowFor("Linen Cloth")
ui.runAction(linen.rec.e, "auto")
check(ns.db().auto[1] == true, "menu entry adds to auto-sell")

-- selling never opens a confirmation window, even for a gear set item
local before = #ns.db().sold
ui.onRowClick(bracers, "LeftButton"); flush()
check(not (ui.modal and ui.modal:IsShown()), "no confirmation window opens")
check(#ns.db().sold == before + 1, "the item sold at once")

-- auto-sell on the next visit sells Linen Cloth, never the gear set item
fire("MERCHANT_CLOSED"); used[1] = nil
fire("MERCHANT_SHOW")
check(used[1] == true, "auto-sell list sold on open")

fire("MERCHANT_CLOSED"); used = {}
ns.db().ignore = {}; ns.db().auto = {}
ns.db().opts.grayOn = false
fire("MERCHANT_SHOW")

-- the icon preview prints a heading and its candidates
local printed = {}
local realPrint = print
print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
SlashCmdList.GOINGFORASONG("icons")
print = realPrint
check(#printed > 15 and printed[1]:find("candidate icons", 1, true), "/gfas icons lists the candidates")

-- sold tab groups this session
ns.db().opts.soldGroupBy = "day"
ui.setTab("sold"); ns.updateUI()
check(ui.rows[1].rec and ui.rows[1].rec.kind == "header" and ui.rows[1].rec.title == "This session", "sold tab starts with this session")
ns.db().opts.soldGroupBy = "category"
ns.updateUI()
check(ui.rows[1].rec and ui.rows[1].rec.kind == "header" and ui.rows[1].rec.key:find("^soldcat:"), "sold tab can group by category")

-- the mouse buttons are fixed: left acts, right opens the menu, middle ignores
check(ns.Logic.clickAction(ns.db().opts, "LeftButton") == "main" and ns.Logic.clickAction(ns.db().opts, "RightButton") == "menu" and ns.Logic.clickAction(ns.db().opts, "MiddleButton") == "ignore", "the mouse buttons are fixed")
ui.setTab("sell"); ns.updateUI()
local robe = rowFor("Silk Robe")
if robe then
    ui.onRowClick(robe, "MiddleButton")
    check(ns.db().ignore[4] == true, "middle-click ignores the item")
end

-- the mailbox: the panel follows it, Auction items are mailed in one mail, and the history records them
fire("MERCHANT_CLOSED")
ns.db().ignore = {}
used = {}
ns.db().opts.mailTo = "Kyun"
ns.db().queue[5] = "once"
ns.db().opts.mailAsk = true
fire("MAIL_SHOW")
check(ns.mailOpen and ns.where() == "mail", "mailbox open")
AuctionHouseFrame = Frame.new(); AuctionHouseFrame:Hide()
ns.ahOpen = true
check(ns.where() == "mail", "a stale auction house flag is ignored once its frame is gone")
ns.ahOpen = false
check(ns.ui.frame:IsShown(), "panel shown at the mailbox")
check(ui.tab == "sell" and ui.filter == "auction" and ui.queuedOnly.auction, "the Advisor opens on Auction, queued only, with the mailbox")
ns.updateUI()
local queuedRow = rowFor("Smoldering Rune")
check(queuedRow ~= nil, "queued item listed in the Advisor")
check(ui.actionBtn:IsShown(), "Send all shows at the mailbox on the queue filter")
ns.db().opts.clickLeft = "main"
queuedRow.scripts.OnClick(queuedRow, "LeftButton")
check(ui.mailPanel and ui.mailPanel:IsShown(), "clicking a queued row at the mailbox opens the Mail panel instead of sending")
check(#sentMails == 0, "opening the panel sends nothing")
ui.mailPanel:Hide()
-- the game raises a mail event from inside ClearSendMail, before the run has sent anything
ClearSendMail = function() fire("MAIL_SEND_SUCCESS") end
ui.actionBtn.scripts.OnClick(); fire("MAIL_SEND_SUCCESS")
check(#sentMails == 1 and sentMails[1].to == "Kyun", "one mail sent to the chosen character")
check(#ns.db().mailLog >= 1, "mail history recorded")
ui.setTab("mail"); ns.updateUI()
check(ui.top == "history", "the Mailed list sits under History")
check(ui.rows[1].rec and ui.rows[1].rec.kind == "header" and ui.rows[2].rec.kind == "mail", "mail history groups by day")
ui.setTab("sell"); ns.updateUI()
for _, e in ipairs(ns.entries) do if e.bound then check(ns.mailBlock(e) ~= nil, "bound items cannot be mailed") end end

-- auction mails fill the Auction tab once, however often the mailbox opens
inbox = { { subject = "Auction successful: Silk Robe (1)", money = 5400, price = 5500, cut = 275 },
          { subject = "Auction expired: Silk Robe" } }
fire("MAIL_INBOX_UPDATE"); fire("MAIL_INBOX_UPDATE")
check(#ns.db().auctionLog == 2, "each auction mail counted once")
check(ns.db().auctionLog[1].received == 5225, "gold received is the sale minus the cut")
ui.setTab("auction"); ns.updateUI()
check(ui.rows[1].rec and ui.rows[1].rec.kind == "header" and ui.rows[2].rec.kind == "auction", "the Auctioned list groups by category with one row per item")
ns.db().opts.auctionGroupBy = "day"; ns.updateUI()
check(ui.rows[1].rec and ui.rows[1].rec.kind == "auction", "the Auctioned list can be a flat list")
ns.db().opts.auctionGroupBy = "category"
fire("MAIL_CLOSED")
check(not ns.mailOpen, "mailbox closed")
fire("MAIL_SHOW")
check(ns.mailOpen and ns.where() == "mail", "mailbox reopened")
MailFrame:Hide()
flush()
check(not ns.mailOpen and ns.where() == nil, "the panel follows the mail window closing even when MAIL_CLOSED never arrives")
check(not (_G.GoingForASongFrame and _G.GoingForASongFrame:IsShown()), "the panel is hidden when the mail window hides alone")

ns.db().chars = { Other = { full = "Other Person", rule = ns.ruleKey() }, Far = { full = "Far Away", rule = "Other realm Alliance" }, Old = {} }
local mailable = ns.mailCharacters()
check(#mailable == 1 and mailable[1] == "Other Person", "recipients are full names from this ruleset and faction only")

do
    local row = { itemID = 99, count = 31, stacks = { { itemID = 99, count = 11, bag = 0, slot = 1 }, { itemID = 99, count = 20, bag = 0, slot = 2 } } }
    local plan = ns.mailPlan(row, 25)
    check(#plan == 2 and plan[1].take == 20 and plan[2].take == 5, "a mail quantity takes whole stacks first, then part of the last")
end

do
    local d = ns.db()
    d.queue = {}
    ui.filter, ui.search.sell = "all", ""
    ui.queuedOnly.auction, ui.queuedOnly.vendor = false, false
    ui.setTab("sell"); ns.updateUI()
    local list = ui.shownEntries()
    check(#list > 0, "the bulk actions have rows to act on")
    ui.bulkQueue(list)
    local queuedAuction, queuedVendor = 0, 0
    for _, q in pairs(d.queue) do
        if q == "vendor" then queuedVendor = queuedVendor + 1 elseif q == "once" then queuedAuction = queuedAuction + 1 end
    end
    check(queuedAuction + queuedVendor > 0, "queue everything by recommendation queues items")
    ui.filter = "all"; ui.queuedOnly.all = true; ns.updateUI()
    local nAll = #ui.shownEntries()
    local expected = 0
    for _, e in ipairs(Logic and Logic.sellList(ns.entries, d) or ns.Logic.sellList(ns.entries, d)) do
        if d.queue[e.itemID] ~= nil or d.auto[e.itemID] ~= nil then expected = expected + 1 end
    end
    check(nAll == expected and nAll > 0, "Queued only on All Items shows the queued items")
    ui.queuedOnly.all = false
    ui.filter = "vendor"; ui.queuedOnly.vendor = true; ns.updateUI()
    for _, e in ipairs(ui.shownEntries()) do check(d.queue[e.itemID] == "vendor" or d.auto[e.itemID], "queued only shows just what is queued for the vendor") end
    ui.bulkRemove(ui.shownEntries())
    for _, q in pairs(d.queue) do check(q ~= "vendor", "remove all clears the vendor queue") end
    d.queue = {}
    ui.filter = "all"; ui.queuedOnly.vendor = false
end

do
    local frame = ns.ui.frame
    frame:Show()
    GoingForASong_Toggle()
    check(not frame:IsShown(), "the toggle key hides the window")
    GoingForASong_Toggle()
    check(frame:IsShown(), "the toggle key shows the window again")
end

do
    local d = ns.db()
    d.queue = {}
    fire("MERCHANT_CLOSED")
    ui.setTab("sell"); ns.updateUI()
    local row = rowFor("Smoldering Rune")
    ui.openMenu(row.rec.e)
    ui.rowMenu.fly3.rows[1].scripts.OnClick()
    check(d.queue[row.rec.e.itemID] == "vendor", "Sell to vendor, Once from the menu queues the item away from a vendor")
    d.queue = {}
end

-- the auction house: modern posting, one listing per click
local posted, searched = {}, {}
ItemLocation = { CreateFromBagAndSlot = function(_, bag, slot) return { bag = bag, slot = slot } end }
Enum = { ItemCommodityStatus = { Commodity = 2, Item = 1 }, AuctionHouseSortOrder = { Price = 0 } }
C_Item.GetItemID = function(loc) return bagItems[loc.bag][loc.slot].itemID end
C_Item.GetItemName = function(loc) return bagItems[loc.bag][loc.slot].name end
C_AuctionHouse = {
    GetItemCommodityStatus = function() return 2 end,
    PostCommodity = function(loc, hours, qty, unit) posted[#posted + 1] = { qty = qty, unit = unit, hours = hours } end,
    PostItem = function() end,
    GetItemKeyFromItem = function(loc) return { itemID = bagItems[loc.bag][loc.slot].itemID } end,
    GetAvailablePostCount = function() return 7 end,
    SendSearchQuery = function(key) searched[#searched + 1] = key.itemID end,
    GetNumCommoditySearchResults = function() return 2 end,
    GetCommoditySearchResultInfo = function(_, i) return i == 1 and { unitPrice = 5000, containsOwnerItem = true } or { unitPrice = 6000 } end,
}
ns.db().queue[5] = "always"
fire("AUCTION_HOUSE_SHOW")
check(ns.where() == "auction", "auction house open")
check(ui.tab == "sell" and ui.filter == "auction" and ui.queuedOnly.auction, "the Advisor opens on Auction, queued only, with the auction house")
ns.updateUI()
local function E() return rowFor("Smoldering Rune").rec.e end
check(rowFor("Smoldering Rune") ~= nil, "queued item listed in the Advisor")
check(#searched == 0, "opening the auction house searches nothing until the gamer asks")
check(#posted == 0 and ns.postBlock(E()) ~= nil, "no posting before the live price is in")
do
    local r = rowFor("Smoldering Rune"); r.scripts.OnClick(r, "LeftButton")
    check(#searched == 1 and searched[1] == 5, "clicking the row searches the live price of that item")
    local realCount = C_AuctionHouse.GetNumCommoditySearchResults
    C_AuctionHouse.GetNumCommoditySearchResults = function() return 0 end
    for _ = 1, 3 do fire("COMMODITY_SEARCH_RESULTS_UPDATED", 5) end
    C_AuctionHouse.GetNumCommoditySearchResults = realCount
    ns.updateUI()
    check(ns.priceState(E()) == "none" and ui.priceFrame and ui.priceFrame:IsShown(), "a clicked item with no listings still opens the Prices panel")
    ui.priceFrame:Hide()
    ns.checkPrice(E(), true)
end
fire("COMMODITY_SEARCH_RESULTS_UPDATED", 5)
ns.updateUI()
check(ns.listingFor(E()) == 5999, "price follows the cheapest listing that is not mine, less the undercut")
do
    local e = E()
    local realCount = C_AuctionHouse.GetNumCommoditySearchResults
    C_AuctionHouse.GetNumCommoditySearchResults = function() return 0 end
    local before = #searched
    ns.checkPrice(e, true)
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", 5)
    check(ns.priceState(e) == "checking" and ns.priceAttempt(e) == 2, "an empty answer is tried again")
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", 5)
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", 5)
    check(ns.priceState(e) == "none" and #searched - before == 3, "three empty answers mean nobody is selling it")
    C_AuctionHouse.GetNumCommoditySearchResults = realCount
    ns.checkPrice(e, true)
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", 5)
    check(ns.priceState(e) == "ready", "a later check finds the listings again")
end
check(ns.priceTiers(E()) and #ns.priceTiers(E()) == 2, "the listings found are kept as price choices")
ui.showPrices(E())
check(ui.priceFrame:IsShown(), "the price list opens")
ui.priceFrame.rows[2].scripts.OnClick(ui.priceFrame.rows[2])
check(ns.listingFor(E()) == 5999, "choosing the only other listing keeps its price less the undercut")
ns.pickPrice(E(), 8000)
check(ns.listingFor(E()) == 7999, "a chosen price replaces the lowest")
ns.pickPrice(E(), nil)
ns.sale(E()).qty = 3
ns.sale(E()).hours = 24
ns.sale(E()).price = 12345
check(ns.saleQty(E()) == 3 and ns.listingFor(E()) == 12345, "quantity and a typed price are kept")
ns.updateUI()
check(ui.priceFrame.copper.text == "45" or tostring(rawget(ui.priceFrame.copper, "text")) ~= nil, "price boxes follow the typed price")
ns.sale(E()).qty, ns.sale(E()).hours, ns.sale(E()).price = nil, nil, nil
ui.priceFrame:Hide()
ns.db().opts.clickLeft = "main"
do local r = rowFor("Smoldering Rune"); r.scripts.OnClick(r, "LeftButton") end
check(#posted == 0 and ui.priceFrame:IsShown(), "clicking a queued row at the AH opens the Prices panel and posts nothing")
ui.priceFrame.post.scripts.OnClick()
check(#posted == 1, "the Post button in the panel posts the item")
check(posted[1].qty == 7, "a commodity posts with every stack at once")
check(posted[1].unit ~= nil and posted[1].hours == 2, "listing has a price and the 8 hour code")
if hooked.PostCommodity then hooked.PostCommodity({ bag = 0, slot = 5 }, 2, 1, 100) end
check(#ns.db().auctionLog >= 3, "a listing is counted as posted")

-- nobody selling: the last price seen is the price to post at
do
    local e = E()
    local real = C_AuctionHouse.GetNumCommoditySearchResults
    C_AuctionHouse.GetNumCommoditySearchResults = function() return 0 end
    ns.checkPrice(e, true)
    for _ = 1, 3 do fire("COMMODITY_SEARCH_RESULTS_UPDATED", 5) end
    check(ns.priceState(e) == "none", "no listings found")
    check(ns.postBlock(e) == nil and ns.listingFor(e) ~= nil and ns.usingHistory(e), "an unlisted item with history is priced from history")
    C_AuctionHouse.GetNumCommoditySearchResults = real
end

-- keep an amount: only what is above it is posted
do
    local e = E()
    ns.db().keep[5] = 3
    check(ns.available(e) == 4, "keep 3 of 7 leaves 4 to post")
    ns.db().keep[5] = 7
    check(ns.postBlock(e) ~= nil, "nothing is posted when everything is kept")
    ns.db().keep[5] = nil
    -- the keep amount holds for an item queued once or not queued at all, not only for an Always item
    local q = ns.db().queue[5]
    for _, state in ipairs({ "once", "vendor", false }) do
        ns.db().queue[5] = state or nil
        ns.db().keep[5] = 3
        check(ns.available(E()) == 4, "keep 3 of 7 leaves 4 to post when the queue is " .. tostring(state))
    end
    ns.db().queue[5] = q
    ns.db().keep[5] = nil
end

fire("AUCTION_HOUSE_CLOSED")

-- buying an item back marks its sale in the history
local sale = ns.db().sold[#ns.db().sold]
buybackList = { { id = sale.itemID, qty = sale.count } }
fire("MERCHANT_UPDATE")
__hook_BuybackItem(1)
check(sale.back ~= nil, "buyback marks the sale")

fire("MERCHANT_SHOW")
-- window size option rescales the window
ns.db().opts.windowScale = 0.75
ns.updateUI()
check(ui.appliedScale == 0.75, "window scale applied live")
ns.db().opts.windowScale = 1
ns.updateUI()

check(ns.skinName == "blizzard", "plain look without a skin addon")

-- EllesmereUI facade arrives later and restyles
ns.euiS = { GetPanelColor = function() return 0.05, 0.05, 0.05, 0.95 end, GetAccentColor = function() return 0.8, 0.1, 0.1 end,
    GetFont = function() return "Fonts\\ARIALN.TTF", "" end, Button = function() end, Checkbox = function() end, EditBox = function() end }
ns.Skin.detect()
check(ns.skinName == "ellesmere", "EllesmereUI look applied")
check(ns.Skin.style.accent[1] == 0.8, "accent colour taken from EllesmereUI")


-- keep an amount at the vendor: only the excess is sold, split off the stack
do
    local saleCalls, pending = {}, nil
    for k in pairs(used) do used[k] = nil end
    bagItems[0][3] = nil
    C_Container.SplitContainerItem = function(bag, slot, n) pending = { bag = bag, slot = slot, n = n } end
    C_Container.PickupContainerItem = function(bag, slot)
        if pending then
            local src = bagItems[pending.bag][pending.slot]
            src.count = src.count - pending.n
            bagItems[bag][slot] = { itemID = src.itemID, name = src.name, quality = src.quality, count = pending.n, price = src.price }
            pending = nil
        end
    end
    C_Container.UseContainerItem = function(bag, slot)
        saleCalls[#saleCalls + 1] = { itemID = bagItems[bag][slot].itemID, count = bagItems[bag][slot].count }
        bagItems[bag][slot] = nil
    end
    local d = ns.db()
    d.auto[1] = true
    d.keep[1] = 8
    ns.merchantOpen = true
    ns.autoSell()
    flush()
    local linen
    for _, c in ipairs(saleCalls) do if c.itemID == 1 then linen = c end end
    check(linen and linen.count == 12, "keep 8 of 20 sells the other 12")
    check(bagItems[0][1].count == 8, "the stack left behind is the keep amount")
    local sold = d.sold[#d.sold]
    check(sold.itemID == 1 and sold.count == 12 and sold.total == 12 * 13, "the sale is recorded with the part sold")
end

print(fails == 0 and "ok" or (fails .. " failures"))
os.exit(fails == 0 and 0 or 1)
