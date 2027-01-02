local fails = 0
local SCREEN_RAN, screenSeen = {}, {}
local function check(cond, msg)
    local drawing = type(msg) == "string" and msg:match("^screen: (.-) | ")
    if drawing and not screenSeen[drawing] then
        screenSeen[drawing] = true
        SCREEN_RAN[#SCREEN_RAN + 1] = drawing
    end
    if not cond then
        fails = fails + 1
        print("FAIL " .. msg)
    end
end
local function slotText(w)
    local out = {}
    for _, c in ipairs(w.slotBar and w.slotBar.cells or {}) do
        if c:IsShown() then
            out[#out + 1] = c.dumpName:sub(7) .. "=" .. c.text:GetText()
        end
    end
    return table.concat(out, ",")
end

local frames, events = {}, {}
local Frame = {}
Frame.__index = function(_, k)
    local m = rawget(Frame, k)
    if m then
        return m
    end
    return function() end
end
function Frame.SetSize(self, w, h)
    self.w, self.h = w, h
end
function Frame.SetWidth(self, w)
    self.w = w
end
function Frame.SetHeight(self, h)
    self.h = h
end
function Frame.GetWidth(self)
    return rawget(self, "w") or 100
end
function Frame.GetHeight(self)
    return rawget(self, "h") or 400
end
function Frame.GetStringWidth(self)
    return 5 * #(rawget(self, "text") or "")
end
function Frame.GetStringHeight(self)
    return 14
end
function Frame.SetText(self, t)
    self.text = t
end
function Frame.GetText(self)
    return rawget(self, "text") or ""
end
function Frame.SetNumeric(self, on)
    self.numeric = on
end
function Frame.GetNumber(self)
    return tonumber(rawget(self, "text")) or 0
end
function Frame.SetChecked(self, c)
    self.checked = c
end
function Frame.GetChecked(self)
    return rawget(self, "checked")
end
function Frame.Show(self)
    self.shown = true
    if rawget(self, "scripts").OnShow then
        self.scripts.OnShow(self)
    end
end
function Frame.Hide(self)
    self.shown = false
    if rawget(self, "scripts").OnHide then
        self.scripts.OnHide(self)
    end
end
function Frame.SetShown(self, s)
    if s then
        self:Show()
    else
        self:Hide()
    end
end
function Frame.IsShown(self)
    if rawget(self, "objType") then
        return rawget(self, "shown") ~= false
    end
    return rawget(self, "shown") and true or false
end
function Frame.IsVisible(self)
    if rawget(self, "shown") == false then
        return false
    end
    local p = rawget(self, "parent")
    if p == nil or p == UIParent then
        return true
    end
    return Frame.IsVisible(p)
end
function Frame.SetScript(self, name, fn)
    self.scripts[name] = fn
end
function Frame.GetScript(self, name)
    return self.scripts[name]
end
function Frame.HookScript(self, name, fn)
    local old = self.scripts[name]
    self.scripts[name] = old and function(...)
        old(...)
        fn(...)
    end or fn
end
function Frame.RegisterEvent(self, e)
    events[e] = events[e] or {}
    table.insert(events[e], self)
end
function Frame.CreateTexture(self)
    local t = Frame.new()
    t.owner, t.objType = self, "Texture"
    return t
end
function Frame.SetTexture(self, t)
    self.texture = t
end
function Frame.CreateFontString(self)
    local t = Frame.new()
    t.owner, t.objType = self, "FontString"
    return t
end
function Frame.GetObjectType(self)
    return rawget(self, "objType") or rawget(self, "kind") or "Frame"
end
function Frame.GetChildren(self)
    local out = {}
    for _, f in ipairs(frames) do
        if rawget(f, "parent") == self and not rawget(f, "owner") then
            out[#out + 1] = f
        end
    end
    return unpack(out)
end
function Frame.GetRegions(self)
    local out = {}
    for _, f in ipairs(frames) do
        if rawget(f, "owner") == self then
            out[#out + 1] = f
        end
    end
    return unpack(out)
end
function Frame.GetParent(self)
    return rawget(self, "parent") or rawget(self, "owner")
end
function Frame.SetEnabled(self, e)
    self.enabled = e
end
function Frame.SetVertexColor(self, r, g, b)
    self.vc = { r, g, b }
end
function Frame.IsMouseOver()
    return false
end
function Frame.GetEffectiveScale()
    return 1
end
function Frame.new(parent)
    local f = setmetatable({ scripts = {}, parent = parent }, Frame)
    frames[#frames + 1] = f
    return f
end
function Frame.SetParent(self, p)
    self.parent = p
end
function Frame.SetID(self, id)
    self.id = id
end
function Frame.SetAlpha(self, a)
    self.alpha = a
end
function Frame.SetScale(self, s)
    self.scale = s
end
function Frame.GetScale(self)
    return rawget(self, "scale") or 1
end
function Frame.SetPoint(self, point, rel, relPoint, x, y)
    local list = rawget(self, "anchors") or {}
    list[#list + 1] = { point = point, rel = rel, relPoint = relPoint, x = x, y = y }
    self.anchors = list
end
function Frame.SetClipsChildren(self, on)
    self.clips = on
end
function Frame.SetResizeBounds(self, ...)
    self.bounds = { ... }
end
function Frame.SetAllPoints(self, to)
    self.allPoints = to or true
end
function Frame.SetFont(self, _, size)
    self.fontSize = size
end
function Frame.SetWordWrap(self, on)
    self.wrap = on
end
function Frame.ClearAllPoints(self)
    self.anchors = nil
end
function Frame.GetNumPoints(self)
    return #(rawget(self, "anchors") or {})
end
function Frame.GetPoint(self, i)
    local a = (rawget(self, "anchors") or {})[i or 1]
    if a then
        return a.point, a.rel, a.relPoint, a.x, a.y
    end
end
function Frame.GetID(self)
    return rawget(self, "id") or 0
end

function CreateFrame(kind, name, parent, template)
    if parent ~= nil and getmetatable(parent) ~= Frame then
        error("CreateFrame was given a parent that is not a frame", 2)
    end
    local f = Frame.new(parent)
    f.kind, f.template = kind, template
    if template == "ContainerFrameItemButtonTemplate" then
        for _, key in ipairs({
            "NormalTexture",
            "IconBorder",
            "icon",
            "Count",
            "NewItemTexture",
            "BattlepayItemTexture",
            "flash",
            "searchOverlay",
            "ItemContextOverlay",
            "Cooldown",
            "newitemglowAnim",
        }) do
            f[key] = Frame.new(f)
        end
    end
    if name then
        _G[name] = f
    end
    return f
end
inCombat = false
function GetInventoryItemTexture()
    return 133
end
function InCombatLockdown()
    return inCombat
end
UIParent = Frame.new()
UIParent.w, UIParent.h = 2560, 1440
MerchantFrame = Frame.new()
MerchantFrame.h = 447
local tipLines = {}
GameTooltip = setmetatable({}, {
    __index = function()
        return function() end
    end,
})
function GameTooltip:AddLine(t)
    tipLines[#tipLines + 1] = t
end
function GameTooltip:SetBagItem() end

STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
ITEM_QUALITY_COLORS = {}
for q = 0, 5 do
    ITEM_QUALITY_COLORS[q] = { r = 1, g = 1, b = 1 }
end
NUM_BAG_SLOTS = 4
tinsert = table.insert
UISpecialFrames = {}
SlashCmdList = {}
function geterrorhandler()
    return function(e)
        error(e)
    end
end
date = os.date
local smokeNow = os.time({ year = 2027, month = 1, day = 6, hour = 12 })
time = function(t)
    if t then
        return os.time(t)
    end
    return smokeNow
end
local gameClock = 0
GetTime = function()
    gameClock = gameClock + 0.001
    return gameClock
end

local tickers = {}
C_Timer = {
    After = function(delay, fn)
        if delay >= 5 then
            return
        end
        fn()
    end,
    NewTicker = function(_, fn)
        local t = { cancelled = false, fn = fn }
        function t:Cancel()
            self.cancelled = true
        end
        tickers[#tickers + 1] = t
        return t
    end,
}
local function flush()
    while #tickers > 0 do
        local t = table.remove(tickers, 1)
        for _ = 1, 200 do
            if t.cancelled then
                break
            end
            t.fn()
        end
    end
end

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
    GetContainerNumSlots = function(bag)
        return bag == 0 and 5 or 0
    end,
    GetContainerNumFreeSlots = function()
        return 0
    end,
    ContainerIDToInventoryID = function(bag)
        return 30 + bag
    end,
    GetContainerItemInfo = function(bag, slot)
        local it = bagItems[bag] and bagItems[bag][slot]
        if not it or used[it.itemID] then
            return nil
        end
        return {
            itemID = it.itemID,
            stackCount = it.count,
            iconFileID = 100 + it.itemID,
            isBound = it.bound,
            hyperlink = "item:" .. it.itemID,
            quality = it.quality,
            isLocked = false,
        }
    end,
    GetContainerItemID = function(bag, slot)
        local it = bagItems[bag] and bagItems[bag][slot]
        return it and not used[it.itemID] and it.itemID or nil
    end,
    GetContainerItemEquipmentSetInfo = function(bag, slot)
        local it = bagItems[bag][slot]
        return it.set and true or false, it.set
    end,
    UseContainerItem = function(bag, slot)
        used[bagItems[bag][slot].itemID] = true
    end,
    PickupContainerItem = function(bag, slot)
        C_Container_pick = bagItems[bag][slot].itemID
    end,
}
local byId = {}
for _, it in ipairs(bagItems[0]) do
    byId[it.itemID] = it
end
C_Item = {
    GetItemInfo = function(x)
        local id = tonumber(tostring(x):match("%d+"))
        local it = byId[id]
        if not it then
            return nil
        end
        return it.name,
            "|cffffffff|Hitem:" .. id .. "|h[" .. it.name .. "]|h|r",
            it.quality,
            1,
            1,
            "T",
            "S",
            20,
            "",
            100 + id,
            it.price,
            0,
            0,
            it.boe and 2 or 0
    end,
}
C_EquipmentSet = {
    GetEquipmentSetIDs = function()
        return { 7 }
    end,
    GetEquipmentSetInfo = function()
        return "Feral", 132115
    end,
    GetItemIDs = function()
        return { [5] = 2 }
    end,
}
local catListeners, runeLoaded = {}, false
Songbook = {
    API = {
        GetItemCategory = function(item)
            local id = tonumber(tostring(item):match("%d+"))
            if id == 5 and not runeLoaded then
                return nil
            end
            if id == 3 then
                return "junk", "Junk"
            end
            if id <= 2 then
                return "armor", "Armor"
            end
            return "miscellaneous", "Miscellaneous"
        end,
        GetCategories = function()
            return {
                { key = "junk", name = "Junk", builtin = true },
                { key = "field_kit", name = "Field Kit", builtin = true },
                { key = "camp", name = "Camp", builtin = true, parent = "field_kit" },
                { key = "supplies", name = "Supplies", builtin = true, parent = "field_kit" },
                { key = "equipment", name = "Equipment", builtin = true },
                { key = "armor", name = "Armor", builtin = true, parent = "equipment" },
                { key = "custom:1", name = "Herbs" },
                { key = "miscellaneous", name = "Miscellaneous", builtin = true },
            }
        end,
        IsInside = function(key, top)
            local parent = { camp = "field_kit", supplies = "field_kit", armor = "equipment" }
            while key do
                if key == top then
                    return true
                end
                key = parent[key]
            end
            return false
        end,
        AddListener = function(fn)
            catListeners[#catListeners + 1] = fn
        end,
    },
}

StaticPopupDialogs = {}
popups = {}
function StaticPopup_Show(name)
    popups[#popups + 1] = name
end
YES = "Yes"
buybackList = {}
ctrlDown, shiftDown, chatOpened = false, false, nil
IsControlKeyDown = function()
    return ctrlDown
end
IsShiftKeyDown = function()
    return shiftDown
end
altDown = false
IsAltKeyDown = function()
    return altDown
end
SendChatMessage = function(text, kind)
    chatOpened = text
    chatKind = kind
end
GetChannelName = function()
    return 0
end
IsInRaid = IsInRaid or function()
    return false
end
IsInGroup = IsInGroup or function()
    return false
end
hooked = {}
function hooksecurefunc(a, b, c)
    if type(a) == "table" then
        hooked[b] = c
    else
        _G["__hook_" .. a] = b
    end
end
GetCursorPosition = function()
    return 500, 400
end
UnitName = function()
    return "Tester"
end
UnitClass = function()
    return "Druid", "DRUID"
end
UnitLevel = function()
    return 60
end
ClearCursor = function() end
sentMails, attached = {}, {}
C_Container_pick = nil
SendMail = function(to)
    sentMails[#sentMails + 1] = { to = to, items = attached }
    attached = {}
end
ClickSendMailItemButton = function(i)
    attached[i] = C_Container_pick
end
C_FriendList = {
    GetNumFriends = function()
        return 1
    end,
    GetFriendInfoByIndex = function()
        return { name = "Goma", connected = true }
    end,
}
MailFrame = Frame.new()
function BuybackItem() end
function BuyMerchantItem() end
C_MerchantFrame = { GetItemInfo = function() end }
GetRealmName = function()
    return "PvE"
end
UnitFactionGroup = function()
    return "Horde"
end
GetNumBuybackItems = function()
    return #buybackList
end
GetBuybackItemLink = function(i)
    return "|Hitem:" .. buybackList[i].id .. "|h[x]|h"
end
GetBuybackItemInfo = function(i)
    return "x", 1, 0, buybackList[i].qty
end

ssd = { open = false, runs = {}, sent = {}, attached = {}, checks = {}, callbacks = {}, imported = false }
function ssd.fire(event, ...)
    for _, fn in ipairs(ssd.callbacks[event] or {}) do
        fn(...)
    end
end
SignedSealedDelivered = {
    API = {
        IsMailboxOpen = function()
            return ssd.open and MailFrame:IsShown()
        end,
        IsSendShown = function()
            return SendMailFrame ~= nil and SendMailFrame:IsShown()
        end,
        CanSend = function()
            if not ssd.open then
                return false, "Open the mailbox first."
            end
            return true
        end,
        SendItems = function(to, items, options)
            local id = #ssd.runs + 1
            ssd.runs[id] = { to = to, items = items, options = options, mails = {} }
            return id
        end,
        AttachItems = function(items, onDone, options)
            for _, item in ipairs(items) do
                local ok = true
                for _, fn in pairs(ssd.checks) do
                    local answer, reason = fn({
                        bag = item.bag,
                        slot = item.slot,
                        quantity = item.quantity,
                        itemID = item.itemID or item.id or C_Container.GetContainerItemID(item.bag, item.slot),
                        requestedByAddon = options and options.requestedByAddon,
                    })
                    if answer == false then
                        ok = false
                        ssd.fire("ItemHeldBack", nil, item, reason)
                    end
                end
                if ok then
                    ssd.attached[#ssd.attached + 1] = item
                end
            end
            if onDone then
                onDone(#ssd.attached)
            end
            return true
        end,
        RegisterSendCheck = function(name, fn)
            ssd.checks[name] = fn
        end,
        RegisterCallback = function(event, fn)
            ssd.callbacks[event] = ssd.callbacks[event] or {}
            table.insert(ssd.callbacks[event], fn)
        end,
        GetRun = function(id)
            return ssd.runs[id]
        end,
        GetSent = function(filter)
            if not (filter and filter.itemId) then
                return ssd.sent
            end
            local out = {}
            for _, m in ipairs(ssd.sent) do
                for _, a in ipairs(m.attachments or {}) do
                    if a.itemId == filter.itemId then
                        out[#out + 1] = m
                        break
                    end
                end
            end
            return out
        end,
        GetOwnRecipients = function()
            return ssd.own or {}
        end,
        GetInbox = function()
            return ssd.inbox or {}, ssd.inboxAt
        end,
        Collect = function(kinds, options, done)
            if ssd.collectRefuse then
                return false, ssd.collectRefuse
            end
            ssd.collect = { kinds = kinds, options = options, done = done }
            return true
        end,
        IsCollecting = function()
            return ssd.collect ~= nil
        end,
        SendMoney = function(to, copper)
            ssd.money = { to = to, copper = copper }
            return 99
        end,
        CanMailTo = function(n)
            if ssd.cantMail and ssd.cantMail[n] then
                return false, ssd.cantMail[n]
            end
            return true
        end,
        FullName = function(unit)
            local first, surname = (UnitNameUnmodified or UnitName)(unit or "player")
            return surname and surname ~= "" and (first .. " " .. surname) or first
        end,
        IsSelf = function(n)
            return SignedSealedDelivered.API.NameKey(n) == "tester"
        end,
        GetRuleset = function()
            return "PvE"
        end,
        GetCharacterKey = function()
            return "Tester-PvE"
        end,
        HasImported = function()
            return ssd.imported
        end,
        OfferImport = function(_, rows, onDone)
            ssd.offered = rows
            ssd.imported = true
            onDone(#rows)
            return true
        end,
    },
}

assert(loadfile("tests/ssd_names.lua"))()

gr = { looks = {}, listeners = {}, stored = {}, postLog = {}, sales = {} }
UnitFullName = function()
    return "Tester", "PvE"
end
for _, it in ipairs(bagItems[0]) do
    gr.stored[it.itemID] = it.ah
end
local function grID(item)
    return tonumber(item) or tonumber(tostring(item):match("item:(%d+)"))
end
local function grNotify()
    for _, fn in ipairs(gr.listeners) do
        fn()
    end
end
gr.notify = grNotify
local function grSearch(l)
    l.state, l.attempt = "checking", (l.attempt or 0) + 1
    C_AuctionHouse.SendSearchQuery({ itemID = l.itemID })
end
local function grResults(itemID, commodity)
    local l
    for _, x in pairs(gr.looks) do
        if x.itemID == itemID and x.state == "checking" then
            l = x
        end
    end
    if not l then
        return
    end
    local A = C_AuctionHouse
    local n = (commodity and A.GetNumCommoditySearchResults or A.GetNumItemSearchResults or function()
        return 0
    end)(itemID) or 0
    if n == 0 then
        if l.attempt < 3 then
            grSearch(l)
        else
            l.state = "none"
        end
        return grNotify()
    end
    local tiers = {}
    for i = 1, n do
        local r = commodity and A.GetCommoditySearchResultInfo(itemID, i)
            or A.GetItemSearchResultInfo({ itemID = itemID }, i)
        tiers[#tiers + 1] = {
            unitPrice = r.unitPrice or r.buyoutAmount,
            quantity = r.quantity or 1,
            isMine = r.containsOwnerItem or false,
        }
    end
    table.sort(tiers, function(a, b)
        return a.unitPrice < b.unitPrice
    end)
    l.state, l.tiers, l.observedAt = "ready", tiers, time()
    grNotify()
end
local grFrame = CreateFrame("Frame")
grFrame:RegisterEvent("COMMODITY_SEARCH_RESULTS_UPDATED")
grFrame:RegisterEvent("ITEM_SEARCH_RESULTS_UPDATED")
grFrame:RegisterEvent("AUCTION_HOUSE_AUCTION_CREATED")
grFrame:RegisterEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
grFrame:SetScript("OnEvent", function(_, event, arg)
    if event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
        return grResults(arg, true)
    end
    if event == "ITEM_SEARCH_RESULTS_UPDATED" then
        return grResults(arg and arg.itemID, false)
    end
    local done = gr.confirming
    gr.confirming = nil
    if done then
        done(event == "AUCTION_HOUSE_AUCTION_CREATED", "dropped")
    end
end)
gr.posts = {}
GoingRate = {
    API = {
        IsOpen = function()
            return gr.open
        end,
        CheckItems = function(item, options)
            gr.checks = gr.checks or {}
            gr.checks[#gr.checks + 1] = { item = item, options = options }
            local k = tostring(grID(item))
            local l = gr.looks[k] or { itemID = grID(item) }
            gr.looks[k] = l
            l.attempt = 0
            grSearch(l)
            grNotify()
            return 1
        end,
        GetLatestListings = function(item, options)
            gr.lastBait = options and options.bait
            local id = grID(item)
            local l = gr.looks[tostring(id)] or {}
            local found, at, source = l.tiers, l.observedAt, "check"
            if not found and gr.stored[id] then
                found, at, source =
                    { { unitPrice = gr.stored[id], quantity = 10, isMine = false } }, time() - 60, "full"
            end
            local tiers = {}
            for i, t in ipairs(found or {}) do
                local nextOther
                for j = i + 1, #found do
                    if not found[j].isMine then
                        nextOther = found[j]
                        break
                    end
                end
                tiers[i] = {
                    unitPrice = t.unitPrice,
                    quantity = t.quantity,
                    isMine = t.isMine,
                    isBait = not t.isMine
                        and t.quantity <= 1
                        and nextOther ~= nil
                        and t.unitPrice * 2 < nextOther.unitPrice,
                }
            end
            return {
                state = l.state or "unchecked",
                attempt = l.attempt,
                maxAttempts = 3,
                tiers = tiers,
                observedAt = found and at,
                source = found and source,
            }
        end,
        AddListener = function(fn)
            gr.listeners[#gr.listeners + 1] = fn
        end,
        GetPosts = function(_, _, options)
            gr.lastSeenBy = options and options.seenBy
            return gr.postLog
        end,
        GetSales = function()
            return gr.sales
        end,
        AddPrices = function(source, market, list, done, options)
            gr.importOptions = options
            if gr.syncRefuse then
                return false, gr.syncRefuse
            end
            gr.imports = gr.imports or {}
            gr.imports[#gr.imports + 1] = { source = source, market = market, list = list }
            if gr.refuseImport then
                done(nil, "the player said no")
            else
                done(#list)
            end
            return true
        end,
        CanAct = function()
            if not gr.open then
                return false, "Open the auction house first.", "closed"
            end
            local A = C_AuctionHouse
            if A.IsThrottledMessageSystemReady and not A.IsThrottledMessageSystemReady() then
                return false, "busy", "busy"
            end
            if gr.confirming then
                return false, "confirming", "confirming"
            end
            return true
        end,
        GetDeposit = function(_, _, quantity, hours)
            return 100 * quantity * hours
        end,
        Post = function(bag, slot, quantity, unitPrice, hours, done)
            local ok, why, reason = GoingRate.API.CanAct()
            if not ok then
                return false, why
            end
            local loc = { bag = bag, slot = slot }
            local code = ({ [2] = 1, [8] = 2, [24] = 3 })[hours]
            gr.posts[#gr.posts + 1] =
                { bag = bag, slot = slot, quantity = quantity, unitPrice = unitPrice, hours = hours }
            if C_AuctionHouse.GetItemCommodityStatus(loc) == 2 then
                C_AuctionHouse.PostCommodity(loc, code, quantity, unitPrice)
            else
                C_AuctionHouse.PostItem(loc, code, quantity, nil, unitPrice)
            end
            gr.confirming = done
            return true
        end,
    },
}

local ns = {}
GetCursorInfo = function()
    return nil
end
lockedGear = {}
IsInventoryItemLocked = function(slot)
    return lockedGear[slot]
end
C_Item.GetItemInfoInstant = function(id)
    return id, nil, nil, id == 1 and "INVTYPE_HEAD" or ""
end
local tipHooks = {}
local linePreCalls = {}
TooltipDataProcessor = {
    AddTooltipPostCall = function(kind, fn)
        tipHooks[kind] = fn
    end,
    AddLinePreCall = function(kind, fn)
        linePreCalls[kind] = fn
    end,
}
Enum = Enum or {}
Enum.TooltipDataType = { Item = 0 }
Enum.TooltipDataLineType = { SellPrice = 11 }
Enum.BagIndex, Enum.BankType = { CharacterBankTab_1 = 6, Characterbanktab = -5 }, { Character = 0 }
Enum.PlayerInteractionType = { Banker = 8 }
C_Bank = {
    FetchMaxNumBankTabs = function()
        return 4
    end,
    FetchPurchasedBankTabData = function()
        return { {}, {} }
    end,
    CanPurchaseBankTab = function()
        return false
    end,
}
local globalsBeforeLoad = {}
for k in pairs(_G) do
    globalsBeforeLoad[k] = true
end
local function titleCase(t)
    for word in t:gmatch("%S+") do
        if not word:match("^[%u%d]") then
            return false
        end
    end
    return true
end
local function readoutLine(l)
    local kind, rest = l:match("^(%a+): ?(.*)$")
    local t = { line = kind }
    for pair in (rest or ""):gmatch("[^;]+") do
        local k, v = pair:match("^%s*([^=]+)=(.*)$")
        if k then
            t[k] = v:gsub("%%3B", ";"):gsub("%%3D", "="):gsub("%%25", "%%")
        end
    end
    return t
end
local function iconByTitle(title, body)
    for _, def in pairs(ns.Icons.LIST) do
        if def[2] == title and def[3] == body then
            return def
        end
    end
end
local function elementRules(name, e, seen)
    if e.kind == "icon" then
        local def = iconByTitle(e.tooltipTitle, e.tooltipBody)
        check(def and e.tooltipBody == def[3], name .. " | " .. tostring(e.action) .. " tooltip matches the icon list")
        check(
            titleCase(e.tooltipTitle or ""),
            name .. " | " .. tostring(e.action) .. " tooltip header is in Title Case"
        )
        check(e.tooltipTitleColour and #e.tooltipTitleColour == 6, name .. " | tooltip header has a colour")
        seen[e.action] = true
    elseif e.kind == "button" then
        local a = e.action or ""
        check(
            e.label == "" or e.label:match("^[%d%s]*$") or a:find("^tab:") or a == "post" or a:find("^duration"),
            name .. ": button has no word on it: " .. tostring(e.label)
        )
    elseif e.kind == "itemRow" then
        check(e.itemIcon and e.nameColour, name .. ": item row has its icon and quality colour: " .. tostring(e.label))
    end
    if e.moneyKind == "cost" or e.moneyKind == "gain" then
        local m = tonumber(e.money) or 0
        check((e.moneyKind == "cost") == (m < 0), name .. ": money sign matches its kind: " .. tostring(e.label))
    end
    local text = (e.label or "") .. " " .. (e.tooltipBody or "")
    local lower = text:lower()
    check(
        not text:find("COD") and not text:find("Cash On Delivery") and not text:find("^cash on delivery"),
        name .. ": Cash on Delivery is spelled in full: " .. text
    )
    check(
        not lower:find("donat")
            and not lower:find("patreon")
            and not lower:find("paypal")
            and not lower:find("buy me a"),
        name .. ": no donation or support link: " .. text
    )
end
local function screenRules(name)
    local lines = ns.Readout.screen()
    local rows, seen, mains = {}, {}, 0
    check(
        readoutLine(lines[1]).line == "build" and readoutLine(lines[2]).line == "screen",
        name .. ": readout starts with build and screen"
    )
    local last = readoutLine(lines[#lines])
    check(last.line == "end" and tonumber(last.elements) == #lines - 3, name .. ": readout ends with the element count")
    for i = 3, #lines - 1 do
        local e = readoutLine(lines[i])
        rows[#rows + 1] = e
        elementRules(name, e, seen)
        if e.main == "yes" then
            mains = mains + 1
        end
    end
    check(mains <= 1, name .. ": at most one main button, saw " .. mains)
    seen.screen = readoutLine(lines[2])
    return rows, seen
end

local tocFiles = {}
for line in io.lines("GoingForASong.toc") do
    local f = line:match("^([%w_/]+%.lua)%s*$")
    if f then
        tocFiles[#tocFiles + 1] = f
        local src = io.open(f):read("*a")
        check(
            not src:find("%f[%w]goto%f[%W]") and not src:find("::[%a_][%w_]*::"),
            f .. " has no goto, which the game cannot load"
        )
    end
end
for _, f in ipairs(tocFiles) do
    local chunk, err = loadfile(f)
    assert(chunk, err)
    chunk("GoingForASong", ns)
end

local function fire(event, arg)
    local shows = { MERCHANT_SHOW = "MerchantFrame", MAIL_SHOW = "MailFrame", AUCTION_HOUSE_SHOW = "AuctionHouseFrame" }
    local hides =
        { MERCHANT_CLOSED = "MerchantFrame", MAIL_CLOSED = "MailFrame", AUCTION_HOUSE_CLOSED = "AuctionHouseFrame" }
    if shows[event] then
        _G[shows[event]] = _G[shows[event]] or Frame.new()
        _G[shows[event]]:Show()
    end
    if hides[event] and _G[hides[event]] then
        _G[hides[event]]:Hide()
    end
    if event == "MAIL_SHOW" then
        ssd.open = true
        ssd.fire("MailboxOpened")
    end
    if event == "MAIL_CLOSED" then
        ssd.open = false
        ssd.fire("MailboxClosed", "event")
    end
    if event == "AUCTION_HOUSE_SHOW" then
        gr.open = true
    end
    if event == "AUCTION_HOUSE_CLOSED" then
        gr.open = false
    end
    for _, fr in ipairs(events[event] or {}) do
        if fr.scripts.OnEvent then
            fr.scripts.OnEvent(fr, event, arg)
        end
    end
    flush()
end

EUI_Bags = Frame.new()
SaibaSelloutDB = {
    rulesets = {
        ["RP PvP Horde"] = { mailLog = { { t = 1, from = "Tester" } }, auctionLog = { { t = 1 } } },
        ["PvP Horde"] = { priceHist = {}, priceEach = true },
        ["PvP Alliance"] = { priceHist = { [5] = { { t = 1, p = 2 } } }, priceEach = true },
    },
    friendProfessions = { ["mira bell"] = { at = 1, skills = {} } },
    ignoreAll = { [901] = true },
    ignoreExcept = {},
    profiles = {
        Tester = {
            ignore = { [902] = { untilT = 1 } },
            opts = { newDesign = true, mailOffer = false },
            bags = { area = "gfas:mail", areaBefore = "gfas:recent" },
        },
    },
}
fire("ADDON_LOADED", "GoingForASong")
check(
    SaibaSelloutDB.friendProfessions.mirabell
        and SaibaSelloutDB.friendProfessions["mira bell"] == nil
        and SaibaSelloutDB.friendKeys == true,
    "friends' shared professions are re-keyed once by the mail library's name form"
)
SaibaSelloutDB.friendProfessions = {}
check(
    SaibaSelloutDB.protect[901]
        and SaibaSelloutDB.protect[901].mode == "all"
        and SaibaSelloutDB.protect[902]
        and SaibaSelloutDB.protect[902].characters["Tester-PvE"]
        and SaibaSelloutDB.ignoreAll == nil
        and SaibaSelloutDB.profiles.Tester.ignore == nil
        and SaibaSelloutDB.protectRecords,
    "old protections become one record per item on login"
)
SaibaSelloutDB.protect[901], SaibaSelloutDB.protect[902] = nil, nil
check(
    SaibaSelloutDB.rulesets["RPPvP Horde"]
        and SaibaSelloutDB.rulesets["RP PvP Horde"] == nil
        and SaibaSelloutDB.rulesetWords == true,
    "rulesets saved under the old words move to the mail library's words once"
)
check(
    SaibaSelloutDB.rulesets["PvP Horde"].priceHist == nil and SaibaSelloutDB.rulesets["PvP Alliance"].priceHist == nil,
    "old saved prices are dropped on login: prices live in Going Rate"
)
check(SaibaSelloutDB.rulesets["PvE Horde"].priceHist == nil, "a new market starts with no price table")
check(SaibaSelloutDB.rulesets["RPPvP Horde"].auctionLog == nil, "the old auction log is dropped on load")
check(
    ns.db().opts.newDesign == nil
        and ns.db().opts.mailOffer == nil
        and ns.db().bags.area == nil
        and ns.db().bags.areaBefore == nil,
    "the old layout's keys go on load, and a place's view is left for the bag list"
)
check(#SaibaSelloutDB.rulesets["RPPvP Horde"].mailLog == 1, "the old mail log stays until the mail library has a copy")
SaibaSelloutDB.rulesets["RPPvP Horde"], SaibaSelloutDB.rulesets["PvP Horde"], SaibaSelloutDB.rulesets["PvP Alliance"] =
    nil, nil, nil
check(SaibaSelloutDB and ns.db().opts.grayOn == true, "defaults filled, gray selling on")
local realPrint0 = print
print = function() end
fire("PLAYER_LOGIN")
print = realPrint0
if scanFire then
    scanFire()
end
EUI_Bags:Show()
check(GoingForASongBags and GoingForASongBags:IsShown(), "bag window opens with EllesmereUI's bags")
EUI_Bags:Hide()
check(not GoingForASongBags:IsShown(), "bag window closes with EllesmereUI's bags")
check(popups[1] == "GOINGFORASONG_TAKEOVER", "it offers once to turn off EllesmereUI Bags")
StaticPopupDialogs.GOINGFORASONG_TAKEOVER.OnCancel()
check(SaibaSelloutDB.takeoverAsked == true, "Not now is remembered")
check(#catListeners == 1, "listens to Songbook")
do
    local API = SignedSealedDelivered.API
    local saved = API.GetRuleset
    API.GetRuleset = function()
        return "RPPvP"
    end
    check(ns.rulesetName() == "RPPvP" and ns.ruleKey() == "RPPvP Horde", "the ruleset word is the mail library's")
    API.GetRuleset = saved
end

do
    SlashCmdList.GOINGFORASONG("bags")
    local B = ns.bags
    check(B.frame and B.frame:IsShown(), "/gfas bags opens the bag window")
    local realColors, realName = RAID_CLASS_COLORS, UnitNameUnmodified
    RAID_CLASS_COLORS = { DRUID = { colorStr = "ffff7c0a" } }
    UnitNameUnmodified = function()
        return "Crawler", "Smith"
    end
    check(B.ownerName() == "|cffff7c0aCrawler Smith|r", "the title has the full name in the class colour")
    RAID_CLASS_COLORS, UnitNameUnmodified = realColors, realName
    check(#B.entries == 5, "the bag window reads every slot")
    local kinds, names = {}, {}
    for _, rec in ipairs(B.data) do
        kinds[#kinds + 1] = rec.kind
        if rec.kind ~= "item" then
            names[#names + 1] = rec.node.key
        end
    end
    check(B.data[1] and B.data[1].kind ~= "item", "the list starts with a header")
    check(not table.concat(names, ","):find("gfas:set", 1, true), "Gear Sets is not part of All Items")
    local setButton
    for _ = 1, 10 do
        for _, b in ipairs(B.sideButtons) do
            if b:IsShown() and b.key == "gfas:set:7" then
                setButton = b
            end
        end
        if setButton then
            break
        end
        B.scrollSide(1)
    end
    check(setButton and setButton.name == "Feral", "each equipment set has its own sidebar entry")
    if setButton then
        setButton:GetScript("OnClick")(setButton)
        check(
            B.data[2].node.name == "Feral" and B.data[3].e.itemID == 2,
            "a set shows the items in it, under Gear Sets"
        )
        ns.db().bags.selected = nil
        ns.updateBags()
    end
    local shown = 0
    for _, r in ipairs(B.rows or {}) do
        if r:IsShown() then
            shown = shown + 1
        end
    end
    check(shown > 0, "rows are drawn")
    local cat
    for _, b in ipairs(B.sideButtons) do
        local k = rawget(b, "key")
        if k and not k:find("^gfas:") then
            cat = cat or b
        end
    end
    cat:GetScript("OnClick")(cat)
    check(ns.db().bags.selected == cat.key, "a sidebar click selects that category")
    check(#B.data < #kinds, "and the list narrows to it")
    ns.db().bags.selected = nil
    local hdr
    for _, r in ipairs(B.rows) do
        if r:IsShown() and r.rec.kind ~= "item" then
            hdr = r
            break
        end
    end
    B.onRowClick(hdr, "LeftButton")
    check(ns.db().bags.collapsed[hdr.rec.node.key] == true, "clicking a header folds it")
    B.onRowClick(hdr, "LeftButton")
    B.headButtons[3]:GetScript("OnClick")(B.headButtons[3])
    check(ns.db().bags.sortKey == B.headButtons[3].key, "a column header sorts")
    B.chevronButton:GetScript("OnClick")()
    check(ns.db().bags.rail == true, "the chevron folds the sidebar")
    B.chevronButton:GetScript("OnClick")()
    B.search:SetText("silk")
    B.search:GetScript("OnTextChanged")(B.search, true)
    local items = 0
    for _, rec in ipairs(B.data) do
        if rec.kind == "item" then
            items = items + 1
        end
    end
    check(items == 1, "search narrows the list")
    check(B.search.clear:IsShown(), "a search with text shows its clear X")
    B.search.clear:GetScript("OnClick")(B.search.clear)
    check(B.query == "" and B.search:GetText() == "" and not B.search.clear:IsShown(), "the X clears the search")
    SlashCmdList.GOINGFORASONG("bags")
    check(not B.frame:IsShown(), "/gfas bags closes it again")
end

fire("MERCHANT_SHOW")
check(ns.merchantOpen, "merchant open")
check(used[3] == true, "gray item sold on open")
check(#ns.db().sold >= 1 and ns.db().sold[1].how == "Gray", "gray sale recorded in history")
do
    local by = {}
    for _, e in ipairs(ns.entries) do
        by[e.itemID] = e
    end
    check(by[2].category == "armor" and by[2].inSet, "gear in an equipment set keeps its category")
    check(by[1].category == "armor" and by[1].categoryName == "Armor", "other items take Songbook's key and name")
    check(by[5].category == nil, "an item still loading has no category yet")
    runeLoaded = true
    catListeners[1](5)
    for _, e in ipairs(ns.entries) do
        by[e.itemID] = e
    end
    check(by[5].category == "miscellaneous", "it gets one when Songbook says it has loaded")
end

local says = {}
for _, e in ipairs(ns.entries) do
    says[e.name] = ns.recommendation(e)
end
check(says["Silk Robe"] == "vendor", "rune says vendor")
check(says["Linen Cloth"] == "vendor", "linen says vendor")
check(says["Smoldering Rune"] == "auction", "rune says auction")

local function entry(name)
    for _, e in ipairs(ns.entries) do
        if e.name == name then
            return e
        end
    end
end

ns.Logic.setAuto(ns.db(), 1, true)

do
    local before = #ns.db().sold
    check(ns.sellOne(entry("Light Leather Bracers"), "Click") and #ns.db().sold == before + 1, "the item sold at once")
    flush()
end

fire("MERCHANT_CLOSED")
used[1] = nil
fire("MERCHANT_SHOW")
check(used[1] == true, "auto-sell list sold on open")

fire("MERCHANT_CLOSED")
used = {}
SaibaSelloutDB.protect = {}
ns.db().auto = {}
ns.db().opts.grayOn = false
fire("MERCHANT_SHOW")

do
    local b = Frame.new()
    b.enabled = true
    function b:Enable()
        self.enabled = true
        if hooked.Enable then
            hooked.Enable(self)
        end
    end
    function b:Disable()
        self.enabled = false
    end
    function b:SetMotionScriptsWhileDisabled(on)
        self.motion = on
    end
    MerchantSellAllJunkButton = b
    ns.Logic.setIgnored(ns.db(), 3, true)
    fire("MERCHANT_CLOSED")
    fire("MERCHANT_SHOW")
    check(b.enabled == false, "a protected grey greys out the game's Sell All Junk")
    b:Enable()
    check(b.enabled == false, "and it stays greyed when the game turns it back on")
    tipLines = {}
    b.scripts.OnEnter(b)
    check(tipLines[2] == "item:3", "its tooltip names the protected grey")
    check(b.motion == true, "the greyed button still shows its tooltip on hover")
    ns.Logic.setIgnored(ns.db(), 3, false)
    ns.bags.update()
    check(b.enabled == true, "unprotecting the grey turns the button back on")
    ns.Logic.setKeep(ns.db(), 3, 1)
    ns.bags.update()
    check(b.enabled == false, "a grey protected by an amount greys out Sell All Junk too")
    tipLines = {}
    b.scripts.OnEnter(b)
    check(tipLines[2] == "item:3 (Keep: 1)", "and the tooltip names it with the amount kept")
    ns.Logic.setKeep(ns.db(), 3, 0)
    ns.bags.update()
    check(b.enabled == true, "clearing the amount turns the button back on")
    MerchantSellAllJunkButton = nil
end

do
    local d = ns.db()
    SaibaSelloutDB.protect[4] = { mode = "all", characters = {} }
    check(d.ignore[4] == true, "protected for every character is protected here")
    ns.Logic.setIgnored(d, 4, false)
    check(
        d.ignore[4] == nil
            and SaibaSelloutDB.protect[4].mode == "all"
            and SaibaSelloutDB.protect[4].characters["Tester-PvE"],
        "Unprotect here lifts it only on this character, by its character key"
    )
    ns.Logic.setIgnored(d, 4, true)
    ns.Logic.setIgnoreScope(d, 4, "none", d.charName)
    check(d.ignore[4] == nil and SaibaSelloutDB.protect[4] == nil, "and it can be lifted for all characters")
end

fire("MERCHANT_CLOSED")
SaibaSelloutDB.protect = {}
used = {}
ns.Logic.addMailRecipient(ns.db(), 5, "Kyun", nil, false)
ns.db().queue[5] = "mail"
local bagsWereShown = ns.bags.frame:IsShown()
if not bagsWereShown then
    ns.toggleBags()
end
fire("MAIL_SHOW")
check(ns.where() == "mail", "mailbox open")
AuctionHouseFrame = Frame.new()
AuctionHouseFrame:Hide()
ns.ahOpen = true
check(ns.where() == "mail", "a stale auction house flag is ignored once its frame is gone")
ns.ahOpen = false
ns.refresh()
ns.updateBags()
do
    local S, P, d = ns.send, ns.SendPlan, ns.db()
    local API = SignedSealedDelivered.API
    API.StopRun = API.StopRun or function(id)
        ssd.stopped = id
    end
    do
        local sentWas = ssd.sent
        ssd.own, ssd.sent = { "Crawler Christ" }, { { recipientName = "CrawlerChrist-RPPvP" } }
        local n = 0
        for _, c in ipairs(ns.nameCandidates()) do
            if c.name:lower():find("^crawler") then
                n = n + 1
            end
        end
        check(n == 1, "a name is suggested once however its spaces and suffix are written")
        ssd.sent = { { recipientName = "CrawlerChrist-RPPvP", attachments = { { itemId = 7 } } } }
        ns.openMailPick({ itemID = 7, name = "Thing", count = 1 }, nil, false)
        n = 0
        for _, r in ipairs(ns.mailPick.rows) do
            if r:IsShown() and r.name and r.name:lower():find("^crawler") then
                n = n + 1
            end
        end
        check(n == 1, "and Mail to lists them once")
        ns.mailPick:Hide()
        ssd.sent = sentWas
    end
    ssd.own = { "Crawlersmith" }
    ssd.own, ssd.cantMail =
        { "Crawlersmith", "Pvpalt" },
        { Pvpalt = "That is your character on another ruleset; mail does not cross rulesets." }
    ns.openMailPick({ itemID = 7, name = "Thing", count = 1 }, nil, false)
    local listed = {}
    for _, r in ipairs(ns.mailPick.rows) do
        if r:IsShown() and r.name then
            listed[#listed + 1] = r.name
        end
    end
    check(table.concat(listed, ",") == "Crawlersmith", "and Mail to lists only who mail can reach")
    ns.mailPick:Hide()
    ssd.own, ssd.cantMail = {}, nil
    local F = "screen: Mailbox: Send, "
    local s = ns.activity.state()
    s.view, s.open, s.sections.mail = "mail", true, "Send"
    ns.activity.sync()
    local D1 = F .. "The very first time: nothing queued for mail | "
    d.queue[5] = nil
    ns.updateBags()
    check(S.top.head:GetText() == "Nothing to send", D1 .. "says there is nothing to send")
    check(
        S.top.line:GetText() == "Right-click an item in Inventory, or drag it here, to mail it.",
        D1 .. "and how to queue something"
    )
    check(not S.holder:IsShown(), D1 .. "with no list under it")
    do
        local _, seen = screenRules(D1 .. "rules")
        check(seen.screen.tab == "Send" and seen.screen.state == "empty", D1 .. "readout says Send, empty")
    end
    d.queue[5] = "mail"
    ns.updateBags()
    local people = S.people()
    local kyun = people[1]
    check(kyun and kyun.name == "Kyun" and kyun.items[1].row.itemID == 5, "queued mail is grouped under who gets it")
    local D2 = F .. "Click the Send tab: each person with a read-only list of what goes to them | "
    local data = S.list.data or {}
    check(
        data[1] and data[1].group and data[1].name:find("Kyun", 1, true) and data[1].cells.vendor == "1 mail",
        D2 .. "a person's line shows the name and the mails"
    )
    check(
        data[1].buttons[1].icon == "editLetter" and data[1].buttons[2].icon == "send",
        D2 .. "with Edit Letter and Send for that person"
    )
    check(
        data[2] and data[2].itemID == 5 and data[2].cells.count == "x1" and not data[2].buttons,
        D2 .. "item rows only show: icon, name and count"
    )
    check(
        S.top.head:GetText() == "1 mail to 1 person" and S.top.line:GetText():find("^1 item%. Postage "),
        D2 .. "the top line says what goes, to how many, with postage"
    )
    check(S.top.sendAll:IsShown() and S.top.sendAll.main and S.top.newMail:IsShown(), D2 .. "Send All and New Mail")
    do
        local rows, seen = screenRules(D2 .. "rules")
        check(seen.screen.place == "Mailbox" and seen.screen.state == "people", D2 .. "readout says Mailbox, people")
        check(seen.sendAll and seen.send and seen.editLetter and #rows > 3, D2 .. "the readout lists the people")
    end
    data[1].onClick(data[1])
    ns.updateBags()
    check(S.folded(kyun.key) and #S.list.data == 1, "folding a person hides their items")
    check(ns.db().sendFolded[kyun.key] == true, "and the fold is kept for this character")
    S.toggle(kyun.key)
    ns.updateBags()
    check(not S.folded(kyun.key) and #S.list.data == 2, "people start opened")

    ssd.own = { "KYUN-RPPvP" }
    people = S.people()
    check(people[1].own and S.personRow(people[1], true).name:find("(yours)", 1, true), "your own character is yours")
    local D3 = F .. "Click Edit Letter on a person: subject, message and gold open in place | "
    S.edit(people[1].key)
    ns.updateBags()
    local ed = S.letterFrame
    check(ed:IsShown() and ed.subject:GetText() == "Smoldering Rune (1)", D3 .. "the subject starts filled")
    check(ed.ownPick:IsShown() and not ed.pick:IsShown(), D3 .. "Cash on Delivery is not offered for your own")
    ed.ownPick.items[2]:GetScript("OnClick")(ed.ownPick.items[2])
    check(ed.gold:IsShown(), D3 .. "Send Gold shows the gold box")
    ed.gold:SetText("50")
    ed.gold:GetScript("OnTextChanged")(ed.gold, true)
    check(
        P.letter(people[1]).gold == 500000 and ed.line:GetText() == "1 mail, " .. ns.Icons.coins(500000),
        D3 .. "the person's line shows the gold"
    )
    ed.body:SetText("for the bank")
    ed.body:GetScript("OnTextChanged")(ed.body, true)
    check(#S.list.data == 0, D3 .. "the person being edited is not listed twice")
    do
        local rows, seen = screenRules(D3 .. "rules")
        local acts = {}
        for _, e in ipairs(rows) do
            acts[e.action or ""] = true
        end
        check(
            seen.screen.state == "editing" and acts.subject and acts.body and acts.gold,
            D3 .. "readout has the letter"
        )
    end
    local jobs = P.jobs(people[1])
    check(#jobs == 1 and jobs[1].money == 500000 and jobs[1].cod == 0, "gold rides in the first mail")
    S.edit(people[1].key)
    check(not S.editing, "Edit Letter again closes the letter")
    ed.ownPick.items[1]:GetScript("OnClick")(ed.ownPick.items[1])

    ssd.own = { "Crawlersmith" }
    people = S.people()
    local D4 = F
        .. "In Edit Letter, choose Cash on Delivery: each item line gets a price, and each line is its own mail | "
    S.edit(people[1].key)
    ed.pick.items[3]:GetScript("OnClick")(ed.pick.items[3])
    ns.updateBags()
    local row1 = ed.prices[1]
    check(
        P.letter(people[1]).mode == "cod" and row1.price:IsShown() and row1.name:GetText() == "Smoldering Rune",
        D4 .. "each item line gets a price box"
    )
    check(row1.sending:GetText() == "x1" and not ed.prices[2].price:IsShown(), D4 .. "saying what is sent")
    check(not ed.gold:IsShown(), D4 .. "gold and Cash on Delivery are never both")
    row1.price:SetText("5")
    row1.price:GetScript("OnTextChanged")(row1.price, true)
    jobs = P.jobs(people[1])
    check(#jobs == 1 and jobs[1].cod == 50000 and jobs[1].money == 0, D4 .. "the price is what that mail asks")
    check(ed.line:GetText() == "1 mail, Cash on Delivery " .. ns.Icons.coins(50000), D4 .. "the line says what it asks")
    do
        local rows, seen = screenRules(D4 .. "rules")
        local asks = 0
        for _, e in ipairs(rows) do
            asks = asks + (e.action == "asks" and 1 or 0)
        end
        check(seen.screen.state == "cashOnDelivery" and asks == 1, D4 .. "readout has a price box per item")
    end

    local D5 = F .. "Click Send All: one mail at a time, with a way out | "
    S.top.sendAll:GetScript("OnClick")(S.top.sendAll)
    local runId = #ssd.runs
    local run = ssd.runs[runId]
    check(
        run and run.to == "Kyun" and run.options.codCopper == 50000 and run.options.subject == "Smoldering Rune (1)",
        D5 .. "Send All asks the library to send each mail with its letter"
    )
    check(S.busy() and S.top.stop:IsShown() and not S.top.sendAll:IsShown(), D5 .. "Stop replaces Send All")
    check(
        S.top.head:GetText() == "Sending mail 1 of 1" and S.top.line:GetText() == "To Kyun: Smoldering Rune x1.",
        D5 .. "it says which mail and what is in it"
    )
    do
        local _, seen = screenRules(D5 .. "rules")
        check(seen.screen.state == "running" and seen.stop, D5 .. "readout says running, with Stop")
    end
    run.mails[1] = { attachments = { { itemId = 5, quantity = 1, itemLink = "|Hitem:5|h[x]|h" } } }
    ssd.fire("MailSent", runId, 1)
    ssd.fire("RunFinished", runId, "done")
    check(d.queue[5] == nil and #ns.Logic.mailRecipients(d, 5) == 0, "a one-off pick goes once it has been mailed")
    local D6 = F .. "Finished, or on opening when the character has sending set to automatic: what went | "
    ns.updateBags()
    check(not S.busy() and S.top.head:GetText() == "Sent 1 item", D6 .. "the top says what went")
    check(S.top.line:GetText():find("^1 mail to 1 person%. Postage "), D6 .. "in how many mails, with postage")
    do
        local _, seen = screenRules(D6 .. "rules")
        check(seen.screen.state == "finished", D6 .. "readout says finished")
    end

    ns.Logic.addMailRecipient(d, 5, "Velra", nil, true)
    ns.Logic.setQueue(d, 5, "mail", true)
    d.opts.mailAutoSend = true
    ssd.fire("MailboxOpened")
    runId = #ssd.runs
    check(ssd.runs[runId].to == "Velra", D6 .. "set to automatic, every-visit items go when the mailbox opens")
    S.stop()
    check(ssd.stopped == runId, "Stop asks the library to stop the run")
    ssd.fire("RunFinished", runId, "stopped")
    check(not S.busy() and S.top.line:GetText():find("^Stopped%."), "and the panel says it stopped")
    d.opts.mailAutoSend = false
    S.run = nil
    ns.Logic.setQueue(d, 5, nil)
    d.mailFor[5] = nil

    ns.Logic.setQueue(d, 5, "mail", false)
    ns.updateBags()
    local _, needs = S.people()
    data = S.list.data
    local needsRow = data[1]
    check(
        needs and needsRow.name == "Needs A Person" and needsRow.buttons[1].icon == "choose",
        "items with nobody picked sit under Needs A Person, with Choose"
    )
    check(S.top.sums[1]:GetText():find("Send All skips them", 1, true), "and the top says Send All skips them")
    needsRow.buttons[1].onClick(needsRow, S.top.sendAll)
    local ch = S.chooser
    check(ch:IsShown() and ch.namePick and ch.namePick.items[1], "Choose offers a pick list of names")
    ssd.cantMail = { Pvpalt = "That is your character on another ruleset; mail does not cross rulesets." }
    ch.name:SetText("Pvpalt")
    ch.name:GetScript("OnEnterPressed")(ch.name)
    check(ch:IsShown() and ch.status:GetText():find("another ruleset"), "a name mail cannot reach says why")
    ssd.cantMail = nil
    ch.name:SetText("Velra")
    ch.name:GetScript("OnEnterPressed")(ch.name)
    check(not ch:IsShown() and ns.Logic.mailRecipients(d, 5)[1].name == "Velra", "a typed name takes the group")
    check(S.people()[1].name == "Velra", "and they get their own line")
    ns.Logic.setQueue(d, 5, nil)
    d.mailFor[5] = nil

    S.top.newMail:GetScript("OnClick")(S.top.newMail)
    ch.name:SetText("Bob")
    ch.name:GetScript("OnEnterPressed")(ch.name)
    check(S.editing == P.keyOf("Bob") and ed:IsShown(), "New Mail starts a letter to the new person")
    check(ns.mailReply == "Bob", "and what you right-click in Inventory's Mail goes to them")
    ns.updateBags()
    check(
        not (S.list.empty and S.list.empty:IsShown()),
        "while a letter is open, Send shows no list-is-empty message: it has no filter to blame"
    )
    S.edit(S.editing)
    ns.mailReply, ns.mailExtra = nil, {}
    ssd.own = {}
    ns.updateBags()
end
do
    local d = ns.db()
    local qWas = d.queue[1]
    d.opts.mailTo = "Tester"
    check(ns.postCharacter() == nil, "on the auction character itself nothing is mailed to post")
    d.opts.mailTo = "Alt"
    d.queue[1] = "once"
    local people = ns.send.people()
    local p
    for _, x in ipairs(people) do
        if x.forPost then
            p = x
        end
    end
    check(
        p and p.name == "Alt" and p.items[1].row.itemID == 1,
        "what is queued for Auction is grouped for the auction character"
    )
    check(ns.send.personRow(p, true).name:find("(to post)", 1, true), "marked to post")
    local held1 = 0
    for _, e in ipairs(ns.entries) do
        if e.itemID == 1 then
            held1 = held1 + e.count
        end
    end
    ns.send.start(ns.SendPlan.jobs(p))
    local runId = #ssd.runs
    check(ssd.runs[runId].to == "Alt", "Send mails it to the auction character")
    ssd.runs[runId].mails[1] = { attachments = { { itemId = 1, quantity = held1, itemLink = "|Hitem:1|h[x]|h" } } }
    ssd.fire("MailSent", runId, 1)
    check(d.queue[1] == nil, "a Once Auction item leaves the queue once all of it is mailed")
    ssd.fire("RunFinished", runId, "done")
    ns.openMailPick(entry("Linen Cloth"), nil, false)
    check(
        ns.mailPick.rows[1].name == "Alt" and ns.mailPick.rows[1].why:GetText() == "your auction character",
        "the auction character is first in Mail to"
    )
    check(rawget(ns.mailPick.search, "numeric") == false, "the Mail to search takes letters")
    ns.mailPick:Hide()
    d.queue[1], d.opts.mailTo = qWas, ""
    ns.send.run = nil
end
do
    local B = ns.bags
    ssd.inbox = {
        {
            receivedMailId = 1,
            senderName = "Auction House",
            subject = "Auction successful: Copper Bar",
            kind = "auction",
            auction = { kind = "sold", itemName = "Copper Bar", quantity = 3 },
            firstSeenAt = time() - 3600,
            moneyCopper = 9287,
            moneyLeftCopper = 9287,
            expiresAt = time() + 29 * 86400,
            attachments = {},
        },
        {
            receivedMailId = 2,
            kind = "player",
            senderName = "Mira",
            subject = "herbs",
            moneyLeftCopper = 0,
            expiresAt = time() + 2 * 86400,
            attachments = { { slotIndex = 1, itemLink = "|Hitem:5|h[x]|h", quantity = 20 } },
        },
        {
            receivedMailId = 3,
            kind = "cod",
            senderName = "Tidepods",
            subject = "your order",
            codCopper = 10000,
            moneyLeftCopper = 0,
            expiresAt = time() + 86400,
            attachments = { { slotIndex = 1, itemLink = "|Hitem:5|h[x]|h", quantity = 1 } },
        },
        {
            receivedMailId = 4,
            kind = "player",
            senderName = "Bob",
            subject = "thanks",
            moneyLeftCopper = 0,
            expiresAt = time() + 86400,
            attachments = {},
        },
        {
            receivedMailId = 5,
            kind = "own",
            senderName = "Crawler Christ",
            subject = "hi",
            moneyLeftCopper = 0,
            expiresAt = time() + 20 * 86400,
            attachments = {},
        },
        {
            receivedMailId = 6,
            senderName = "Customer Support",
            subject = "ticket",
            moneyLeftCopper = 0,
            expiresAt = time() + 20 * 86400,
            attachments = {},
            kind = "game",
        },
    }
    local took = {}
    TakeInboxMoney = function(i)
        took[#took + 1] = "money" .. ssd.inbox[i].receivedMailId
        ssd.inbox[i].moneyLeftCopper = 0
    end
    TakeInboxItem = function(i, j)
        took[#took + 1] = "item" .. ssd.inbox[i].receivedMailId
        ssd.inbox[i].attachments[j].takenAt = 1
    end
    local realFree = C_Container.GetContainerNumFreeSlots
    C_Container.GetContainerNumFreeSlots = function()
        return 5
    end
    fire("MAIL_CLOSED")
    fire("MAIL_SHOW")
    ssd.fire("InboxChanged")
    ns.updateBags()
    check(
        ns.activity.state().view == "mail" and ns.activity.state().sections.mail == "Inbox",
        "the mailbox opens Activity on the Inbox, not the Send tab last used there"
    )
    local IB, IL = ns.inbox, ns.InboxLogic
    local realShow = StaticPopup_Show
    local F = "screen: Mailbox: Inbox, "
    local function inboxData()
        ns.updateBags()
        return IB.list.data or {}
    end
    local function groupNames(data)
        local out = {}
        for _, rec in ipairs(data) do
            if rec.group then
                out[#out + 1] = rec.name:gsub("^[%+%-] ", "")
            end
        end
        return table.concat(out, ",")
    end
    local D2 = F .. "Click a mailbox: every group is folded, as you left it on this character | "
    local data = inboxData()
    check(
        groupNames(data) == "Sold,From Your Characters,From Players,Cash on Delivery,From The Game",
        D2 .. "mail is grouped by kind"
    )
    check(#data == 5, D2 .. "every group starts folded")
    do
        local seenIcons, distinct = {}, 0
        for _, rec in ipairs(data) do
            if rec.group and not seenIcons[rec.icon] then
                seenIcons[rec.icon] = true
                distinct = distinct + 1
            end
        end
        check(distinct == 5, D2 .. "each group has its own icon, not all envelopes")
        local oneLine = #(IB.list.rows or {}) > 0
        for _, r in ipairs(IB.list.rows or {}) do
            for _, cl in ipairs(r.cells or {}) do
                oneLine = oneLine and rawget(cl.main, "wrap") == false
            end
        end
        check(
            IB.list.widths.profit >= 150 and oneLine,
            D2 .. "Why and Amount stay on one line each, with room for the coins"
        )
    end
    check(
        IB.top.head:GetText() == ns.Icons.coins(9287) .. " and 1 item waiting"
            and IB.top.line:GetText() == "6 mails. 3 expire soon, the first in 1 day.",
        D2 .. "the top line sums what can be collected, with the expiry warning"
    )
    check(IB.top.sums[1]:GetText() == "Earned  " .. ns.Icons.gain(9287), D2 .. "Earned is a green amount")
    check(
        data[1].cells.vendor == ns.Icons.gain(9287) and data[1].tag:find("1", 1, true),
        D2 .. "the Sold line shows its count and earnings"
    )
    check(
        data[4].buttons and data[4].buttons[1].icon == "pay" and data[4].buttons[2].icon == "returnMail",
        D2 .. "Cash on Delivery shows pay and return on its folded line"
    )
    check(IB.top.collectAll:IsShown() and IB.top.collectAll.main, D2 .. "Collect All is the main button")
    do
        local rows, seen = screenRules(D2 .. "rules")
        check(
            seen.screen.place == "Mailbox" and seen.screen.tab == "Inbox" and seen.screen.state == "groups",
            D2 .. "readout says Mailbox, Inbox, groups"
        )
        check(seen.collectAll and #rows > 5, D2 .. "the readout lists the Inbox")
    end
    data[1].onClick(data[1])
    data = inboxData()
    check(not data[1].folded and data[2].mail and data[2].name == "Copper Bar x3", "opening a group lists its mail")
    check(ns.db().inboxFolded.sold == false, "and the fold is kept for this character")
    data[1].onClick(data[1])
    local postsWas = GoingRate.API.GetPosts
    GoingRate.API.GetPosts = function()
        return {
            { itemName = "Thick Leather", quantity = 20, outcome = "expired", deposit = 120, endedAt = time() - 60 },
        }
    end
    local unsold = {
        receivedMailId = 7,
        kind = "auction",
        senderName = "Auction House",
        auction = { kind = "expired", itemName = "Thick Leather", quantity = 20 },
        firstSeenAt = time() - 60,
        moneyLeftCopper = 0,
        expiresAt = time() + 29 * 86400,
        attachments = { { slotIndex = 1, itemLink = "|Hitem:9|h[Thick Leather]|h", quantity = 20, itemId = 9 } },
    }
    local wool = {
        receivedMailId = 8,
        kind = "auction",
        senderName = "Auction House",
        auction = { kind = "cancelled", itemName = "Wool Cloth", quantity = 20 },
        firstSeenAt = time() - 60,
        moneyLeftCopper = 0,
        expiresAt = time() + 29 * 86400,
        attachments = { { slotIndex = 1, itemLink = "|Hitem:10|h[Wool Cloth]|h", quantity = 20, itemId = 10 } },
    }
    table.insert(ssd.inbox, unsold)
    table.insert(ssd.inbox, wool)
    IB.toggle("unsold")
    data = inboxData()
    local D3 = F .. "Open Did not sell: each auction, why it came back, and the deposit it cost | "
    local unsoldHead, thick, woolRow
    for _, rec in ipairs(data) do
        if rec.group and rec.key == "unsold" then
            unsoldHead = rec
        elseif rec.mail == unsold then
            thick = rec
        elseif rec.mail == wool then
            woolRow = rec
        end
    end
    check(
        thick and thick.cells.vendor == "Expired" and thick.cells.profit == ns.Icons.cost(120),
        D3 .. "why and a red deposit with a minus"
    )
    check(
        woolRow and woolRow.cells.vendor == "Cancelled" and woolRow.cells.profit:find("unknown", 1, true),
        D3 .. "no deposit on record says unknown"
    )
    check(
        unsoldHead.cells.vendor == "2 stacks back, at least " .. ns.Icons.cost(120),
        D3 .. "and the total says at least"
    )
    check(not (unsoldHead.cells.vendor):lower():find("lost"), D3 .. "the word lost is not used")
    screenRules(D3 .. "rules")
    GoingRate.API.GetPosts = postsWas
    IB.toggle("unsold")
    IB.filter:SetText("cloth")
    IB.filter:GetScript("OnTextChanged")(IB.filter)
    data = inboxData()
    local D4 = F .. "Type in the filter: only matching mail shows, and the button collects only that | "
    check(groupNames(data) == "Did Not Sell", D4 .. "only matching mail shows")
    check(
        IB.top.head:GetText() == "1 stack of cloth in 1 mail"
            and IB.top.line:GetText() == "Gold and Cash on Delivery are left alone.",
        D4 .. "the top says what matches and what is left alone"
    )
    check(
        IB.top.collectMatching:IsShown() and IB.top.collectMatching.main and not IB.top.collectAll:IsShown(),
        D4 .. "Collect Matching is the main button"
    )
    screenRules(D4 .. "rules")
    IB.collectMatching("cloth")
    check(
        table.concat(took, ",") == "item8" and wool.attachments[1].takenAt,
        D4 .. "Collect Matching takes only the matching stack"
    )
    IB.filter:SetText("")
    IB.filter:GetScript("OnTextChanged")(IB.filter)
    took = {}
    IB.run = nil
    IB.top.collectAll:GetScript("OnClick")(IB.top.collectAll)
    local c = ssd.collect
    check(
        c and table.concat(c.kinds, ",") == "auction,own,player,game" and c.options.keepFree == 2 and #took == 0,
        "Collect All asks the library to collect every kind but Cash on Delivery, keeping 2 bag slots free"
    )
    ns.updateBags()
    local D5 = F .. "Click Collect All: progress, with a way out | "
    check(
        IB.top.head:GetText():find("^Collecting mail 0 of %d+") and IB.top.line:GetText():find("^Taken so far: ", 1),
        D5 .. "progress and what was taken so far"
    )
    check(IB.top.stop:IsShown() and not IB.top.collectAll:IsShown(), D5 .. "Stop shows while it runs")
    do
        local _, seen = screenRules(D5 .. "rules")
        check(seen.screen.state == "running" and seen.stop, D5 .. "readout says running, with Stop")
    end
    ssd.collect = nil
    c.done({ items = 28, moneyCopper = 41230, itemsStoppedForSpace = true })
    ns.updateBags()
    local D6 = F .. "Bags fill up: items wait, gold still came | "
    check(
        IB.top.line:GetText() == "Stopped: bags are full. Took " .. ns.Icons.gain(41230) .. " and 28 items.",
        D6 .. "stopped line says bags are full and what was taken"
    )
    screenRules(D6 .. "rules")
    local codOnly = {}
    for _, m in ipairs(ssd.inbox) do
        if m.kind == "cod" then
            codOnly[#codOnly + 1] = m
        end
    end
    local inboxWas = ssd.inbox
    ssd.inbox = codOnly
    IB.toggle("cod")
    data = inboxData()
    local D7 = F .. "Open Cash on Delivery: only its own pay button pays | "
    check(
        IB.top.head:GetText() == "1 mail asks for Cash on Delivery"
            and IB.top.line:GetText() == "Everything else is collected.",
        D7 .. "the top says only Cash on Delivery is left"
    )
    check(IB.top.collectAll.alpha == 0.45, D7 .. "Collect All is greyed, as it never pays")
    local codRow = data[2]
    check(codRow.mail == codOnly[1] and codRow.buttons[1].icon == "pay", D7 .. "each row has its own pay button")
    screenRules(D7 .. "rules")
    took = {}
    codRow.buttons[1].onClick()
    data = inboxData()
    local D8 = F .. "Press the pay button: it asks once, in the same spot | "
    check(
        #took == 0 and data[2].buttons[1].asking == "Pay " .. ns.Icons.coins(10000) .. "?",
        D8 .. "the first press asks, in place, paying nothing"
    )
    do
        local rows, seen = screenRules(D8 .. "rules")
        local asked
        for _, e in ipairs(rows) do
            if e.asking == "yes" then
                asked = e
            end
        end
        check(asked and seen.screen.state == "asking", D8 .. "the readout shows the asking state")
    end
    data[2].buttons[1].onClick()
    check(table.concat(took, ",") == "item3" and IB.paid == 10000, D8 .. "the second press pays")
    ssd.inbox = {}
    ns.updateBags()
    local D9 = F .. "Nothing left | "
    check(
        IB.empty:IsShown()
            and IB.empty.head:GetText() == "Inbox is empty"
            and IB.empty.took:GetText():find("Paid " .. ns.Icons.cost(10000), 1, true)
            and IB.empty.author:GetText() == "Made by Saiba_Samurai. Updates and feedback on the addon's page."
            and IB.empty.copyLink:IsShown(),
        D9 .. "empty, what was taken and paid, and the author's note with Copy Link"
    )
    IB.empty.copyLink:GetScript("OnClick")(IB.empty.copyLink)
    check(
        IB.empty.linkBox:IsShown() and IB.empty.linkBox:GetText() == IB.ADDON_PAGE,
        D9 .. "Copy Link puts the page link in a box to copy"
    )
    screenRules(D9 .. "rules")
    IB.run, IB.paid = nil, nil
    ns.updateBags()
    local D1 = F .. "The very first time, or a mailbox with no mail | "
    check(
        IB.empty.line:GetText() == "New mail shows here when it arrives. To mail something, use the Send tab."
            and not IB.empty.author:IsShown(),
        D1 .. "headline and one line, no author's note"
    )
    do
        local _, seen = screenRules(D1 .. "rules")
        check(seen.screen.state == "empty", D1 .. "readout says empty")
    end
    ssd.inbox = inboxWas
    check(
        IL.groupOf({ kind = "auction", auction = { kind = "won" } }) == "bought",
        "won and outbid go to Bought and outbid"
    )
    local menu
    do
        local letterRec
        for _, rec in ipairs(inboxData()) do
            if rec.mail and rec.mail.senderName == "Bob" then
                letterRec = rec
            end
        end
        IB.toggle("player")
        for _, rec in ipairs(inboxData()) do
            if rec.mail and rec.mail.senderName == "Bob" then
                letterRec = rec
            end
        end
        local readText = {}
        GetInboxText = function(i)
            readText[#readText + 1] = ssd.inbox[i].receivedMailId
            return "thanks  friend"
        end
        check(letterRec.buttons[1].icon == "readLetter", "a letter has a Read Letter icon; collecting does not open it")
        letterRec.buttons[1].onClick()
        local shown
        for _, rec in ipairs(inboxData()) do
            if rec.letter then
                shown = rec
            end
        end
        check(
            shown and shown.name:find("thanks friend", 1, true) and table.concat(readText, ",") == "4",
            "Read Letter shows its text under it"
        )
        ns.inboxClick(letterRec, "RightButton", B.frame)
        menu = ns.inboxMenu
        check(
            menu and menu:IsShown() and menu.take and menu.reply and menu.ret and menu.del,
            "right-click offers Take, Reply, Return and Delete"
        )
        menu:Hide()
        IB.toggle("player")
    end
    menu.mail = ssd.inbox[4]
    menu.reply:GetScript("OnClick")(menu.reply)
    check(
        ns.activity.state().sections.mail == "Send" and ns.mailReply == "Bob",
        "Reply opens the Send tab for the sender"
    )
    ns.updateBags()
    check(ns.send.people()[1].name == "Bob", "with a line for them")
    ns.mailReply = nil
    local d = ns.db()
    ns.activity.applyGame("mail")
    check(
        MailFrame:IsShown() and rawget(MailFrame, "alpha") == 0,
        "the game's mail window is made invisible, still open for the library"
    )
    d.opts.hideGameMail = false
    ns.activity.applyGame("mail")
    check(rawget(MailFrame, "alpha") == 1, "and shows again with its setting off")
    d.opts.hideGameMail = true
    do
        local A = ns.activity
        A.state().open = true
        A.applyGames()
        ns.updateBags()
        check(
            A.frame:IsShown() and A.gameButton:IsShown() and rawget(MailFrame, "alpha") == 0,
            "at the mailbox the panel shows, with Show the game's window"
        )
        A.gameButton:GetScript("OnClick")(A.gameButton)
        check(
            rawget(MailFrame, "alpha") == 1 and rawget(MailFrame, "scale") == 1 and not A.frame:IsShown(),
            "Show the game's window brings the game's mail window back and hides the panel"
        )
        ns.updateBags()
        A.applyGame("mail")
        check(rawget(MailFrame, "alpha") == 1 and not A.frame:IsShown(), "and both stay that way for the visit")
        check(A.state().open, "the panel is still open for the next visit")
        local mailTab = A.tabs.buttons[2]
        check(A.tabs:IsShown() and mailTab.place == "mail", "with the game's window up, the place tabs are back")
        mailTab:GetScript("OnClick")(mailTab)
        check(
            A.frame:IsShown() and rawget(MailFrame, "alpha") == 0 and A.tabs:IsShown() and A.tabs.lit == "mail",
            "the Mailbox tab brings the panel back, hides the game's window, and the tabs stay with Mailbox lit"
        )
        A.gameButton:GetScript("OnClick")(A.gameButton)
        fire("MAIL_CLOSED")
        check(A.gameVisit == nil, "leaving ends the visit's choice")
        fire("MAIL_SHOW")
        check(
            MailFrame:IsShown() and rawget(MailFrame, "alpha") == 0 and A.frame:IsShown(),
            "the next visit hides the game's window and shows the panel again"
        )
        check(A.tabs:IsShown(), "a place opening by itself keeps the place tabs")
        for _, v in ipairs({ "bank", "vendor", "auction", "mail" }) do
            check(A.GAME[v] == nil or A.GAME[v].frame, v .. " names its game window")
        end
        A.state().view = "guild"
        A.paintTabs()
        check(not A.gameButton:IsShown(), "the guild bank has no Show the game's window")
        A.state().view = "mail"
        A.paintTabs()
    end
    StaticPopup_Show = realShow
    C_Container.GetContainerNumFreeSlots = realFree
    ssd.inbox = nil
end
do
    local H, A = ns.mailPage, ns.activity
    local API = SignedSealedDelivered.API
    local receivedWas, sentWas = API.GetReceived, ssd.sent
    API.GetReceived = function()
        return ssd.received or {}
    end
    local F = "screen: Mailbox: History, "
    local D1 = F .. "The very first time: nothing collected or sent yet | "
    ssd.sent, ssd.received = {}, {}
    local s = A.state()
    s.view, s.open, s.sections.mail = "mail", true, "History"
    A.sync()
    ns.updateBags()
    check(H.empty:IsShown() and H.empty.head:GetText() == "No mail history yet", D1 .. "says there is no history yet")
    check(H.empty.line:GetText() == "Mail you collect or send shows here.", D1 .. "and what will show")
    do
        local _, seen = screenRules(D1 .. "rules")
        check(seen.screen.tab == "History" and seen.screen.state == "empty", D1 .. "readout says History, empty")
    end
    local now = time()
    local me = "Tester-PvE"
    ssd.own = { "Bankalt" }
    ssd.sent = {
        {
            state = "sent",
            senderCharacterFullName = me,
            recipientName = "Bankalt",
            sentAt = now - 60,
            postageCopper = 30,
            moneyCopper = 2500000,
            attachments = { { itemId = 1, itemLink = "|Hitem:1|h[Linen Cloth]|h", quantity = 40 } },
        },
        {
            state = "sent",
            senderCharacterFullName = me,
            recipientName = "Velra",
            sentAt = now - 120,
            postageCopper = 30,
            codCopper = 50000,
            attachments = { { itemId = 5, itemLink = "|Hitem:5|h[Smoldering Rune]|h", quantity = 12 } },
        },
        {
            state = "sent",
            senderCharacterFullName = me,
            recipientName = "Mira",
            sentAt = now - 2 * 86400,
            postageCopper = 30,
            attachments = { { itemId = 1, itemLink = "|Hitem:1|h[Linen Cloth]|h", quantity = 5 } },
        },
    }
    ssd.received = {
        {
            receivedMailId = 1,
            receiverCharacterFullName = me,
            senderName = "Auction House",
            kind = "auction",
            auction = { kind = "sold", itemName = "Thick Leather", quantity = 20 },
            moneyCopper = 388120,
            moneyTakenAt = now - 180,
            attachments = {},
        },
    }
    ns.updateBags()
    local D2 = F .. "Click the clock icon at a mailbox: days are folded except today | "
    local data = H.list.data or {}
    check(data[1] and data[1].group and data[1].name == "Today" and not data[1].folded, D2 .. "today is open, first")
    local last = data[#data]
    check(last.group and last.folded, D2 .. "older days are folded")
    check(
        data[2].name:find("Linen Cloth x40", 1, true) and data[2].cells.vendor:find("(yours)", 1, true),
        D2 .. "a row says who and what, newest first"
    )
    check(
        data[2].cells.profit == ns.Icons.coins(2500000) .. "  " .. ns.Icons.cost(30),
        D2 .. "gold between your own characters is plain, postage is a cost"
    )
    check(data[2].name:find("Ability_Rogue_Sprint", 1, true), D2 .. "with the transfer icon")
    check(
        data[3].name:find("Cash on Delivery", 1, true) and data[3].name:find("not paid yet", 1, true),
        D2 .. "Cash on Delivery you sent says not paid yet"
    )
    do
        local realInfo = C_Item.GetItemInfo
        C_Item.GetItemInfo = function(item)
            if item == "Thick Leather" then
                return "Thick Leather", nil, 1, nil, nil, nil, nil, nil, nil, 134257
            end
            return realInfo(item)
        end
        local sold
        for _, r in ipairs(H.rows()) do
            if (r.name or ""):find("Thick Leather", 1, true) then
                sold = r
            end
        end
        C_Item.GetItemInfo = realInfo
        check(sold and sold.icon == 134257, D2 .. "an auction mail row shows the item's icon, not an envelope")
    end
    check(
        data[4].cells.vendor == "Auction House"
            and data[4].name:find(" sold", 1, true)
            and data[4].cells.profit == ns.Icons.gain(388120),
        D2 .. "a sale is a green gain"
    )
    check(H.top.sums[1]:GetText() == "Earned  " .. ns.Icons.gain(388120), D2 .. "Earned is gold from sales")
    check(H.top.sums[2]:GetText() == "Spent  " .. ns.Icons.cost(90), D2 .. "Spent is postage in the period")
    check(
        H.top.sums[3]:GetText() == "Moved between your characters  " .. ns.Icons.coins(2500000) .. ", 40 items",
        D2 .. "Moved between yours is never counted as earned or spent"
    )
    check(H.top.sums[4]:GetText() == "Sent to players  17 items", D2 .. "Sent to players counts items")
    do
        local rows, seen = screenRules(D2 .. "rules")
        local picks = {}
        for _, e in ipairs(rows) do
            if e.kind == "pick" then
                picks[e.action or ""] = true
            end
        end
        check(
            seen.screen.state == "days" and picks.kind and picks.period,
            D2 .. "readout has the kind and period pick lists"
        )
    end
    last.onClick(last)
    ns.updateBags()
    check(not H.folded({ key = last.key }, now) and ns.db().histFolded.mail[last.key] == false, "a day's fold is kept")
    H.kindPick.items[2]:GetScript("OnClick")(H.kindPick.items[2])
    ns.updateBags()
    check(
        #H.list.data == 2 and H.list.data[2].cells.vendor == "Auction House",
        "the kind pick list shows only that kind"
    )
    H.kindPick.items[1]:GetScript("OnClick")(H.kindPick.items[1])
    H.filter:SetText("mira")
    ns.updateBags()
    check(#H.list.data == 2 and H.list.data[2].cells.vendor == "Mira", "the filter finds a person")
    H.filter:SetText("")
    H.periodPick.items[1]:GetScript("OnClick")(H.periodPick.items[1])
    ns.updateBags()
    check(H.top.sums[4]:GetText() == "Sent to players  12 items", "the period sets what the totals cover")
    H.periodPick.items[2]:GetScript("OnClick")(H.periodPick.items[2])
    ns.db().histFolded = nil
    API.GetReceived, ssd.sent, ssd.received, ssd.own = receivedWas, sentWas, nil, {}
    s.sections.mail = "Inbox"
    A.sync()
end
if not bagsWereShown then
    ns.setBagsShown(false)
end
ssd.sent = {
    {
        state = "sent",
        senderCharacterFullName = "Tester-PvE",
        recipientName = "Kyun",
        sentAt = time(),
        attachments = { { itemId = 5, itemLink = "|Hitem:5|h[x]|h", quantity = 2 } },
    },
    {
        state = "failed",
        senderCharacterFullName = "Tester-PvE",
        recipientName = "Kyun",
        sentAt = time(),
        attachments = { { itemId = 5, itemLink = "|Hitem:5|h[x]|h", quantity = 9 } },
    },
}
do
    local h = ns.mailHistory()
    local found
    for _, r in ipairs(h) do
        if r.to == "Kyun" and r.itemID == 5 then
            found = (found or 0) + r.count
        end
    end
    check(found == 2, "mail history comes from the library, sent mail only")
end
do
    local check5 = ssd.checks.GoingForASong
    check(check5, "protection is registered as a send check")
    ns.db().ignore[5] = { by = "test" }
    check(
        check5({ itemID = 5, quantity = 1, sendRunId = 40 }) == false,
        "a fully protected item is held back from any send"
    )
    ns.db().ignore[5] = nil
    local total = 0
    for _, e in ipairs(ns.entries) do
        if e.itemID == 5 then
            total = total + e.count
        end
    end
    ns.db().keep[5] = total - 1
    local first = check5({ itemID = 5, quantity = 1, sendRunId = 41 })
    local second = check5({ itemID = 5, quantity = 1, sendRunId = 41 })
    check(
        first == true and second == false,
        "a partly protected item lets only what is above its amount go, across stacks"
    )
    ns.db().keep[5] = nil
end
do
    SaibaSelloutDB.mailImported = nil
    ns.db().mailLog = { { t = 100, from = "Tester", to = "Alt", itemID = 7, link = "|Hitem:7|h[y]|h", count = 3 } }
    SaibaSelloutDB.rulesets["RPPvP Alliance"] =
        { mailLog = { { t = 90, from = "Other", to = "Alt", itemID = 7, count = 1 } } }
    ns.offerMailImport()
    local row, other
    for _, r in ipairs(ssd.offered or {}) do
        if r.sentAt == 100 then
            row = r
        else
            other = r
        end
    end
    check(
        row
            and row.recipientName == "Alt"
            and row.quantity == 3
            and row.ruleset == "PvE"
            and row.faction == "Horde"
            and row.senderCharacterFullName == "Tester-PvE",
        "the old mail log is offered to the library with its ruleset"
    )
    check(
        other
            and other.ruleset == "RPPvP"
            and other.faction == "Alliance"
            and other.senderCharacterFullName == "Other-RPPvP",
        "another ruleset's key is read as the library's word and faction"
    )
    SaibaSelloutDB.rulesets["RPPvP Alliance"] = nil
    check(SaibaSelloutDB.mailImported, "and after a yes it is no longer read from the old log")
    ns.db().mailLog = {}
end

do
    local now = time()
    gr.postLog = {
        {
            itemId = 4,
            itemName = "Silk Robe",
            quantity = 1,
            postedAt = now - 200,
            outcome = "sold",
            endedAt = now - 100,
            soldQuantity = 1,
            amountReceived = 5225,
        },
    }
    gr.sales = {
        {
            itemId = 4,
            itemName = "Silk Robe",
            quantity = 1,
            soldQuantity = 1,
            amountReceived = 5225,
            outcome = "sold",
            endedAt = now - 100,
        },
        { itemId = 4, itemName = "Silk Robe", quantity = 1, outcome = "expired", endedAt = now - 60 },
    }
    gr.notify()
    local kinds = {}
    for _, r in ipairs(ns.auctionLog()) do
        kinds[#kinds + 1] = r.kind .. ":" .. (r.received or "")
    end
    check(table.concat(kinds, ",") == "posted:,sold:5225,expired:", "posts and their ends come from Going Rate")
    check(gr.lastSeenBy == "me", "for this character, as Going Rate names it")
    fire("MAIL_INBOX_UPDATE")
    check(ns.db().auctionLog == nil, "the mailbox is no longer read for auction mail")
    local robe = { name = "Silk Robe", itemID = 4, vendorUnit = 5000, ahUnit = 5500, count = 1 }
    local sales = gr.sales
    gr.sales = {}
    for i = 1, 8 do
        gr.sales[i] = { itemId = 4, itemName = "Silk Robe", quantity = 1, outcome = "expired", endedAt = now - i }
    end
    gr.notify()
    check(ns.failWarn(robe), "an item that keeps failing on Going Rate's record is flagged")
    gr.sales = sales
    gr.notify()
end
fire("MAIL_CLOSED")
check(ns.where() == nil, "mailbox closed")
fire("MAIL_SHOW")
check(ns.where() == "mail", "mailbox reopened")
fire("MAIL_CLOSED")

do
    local row = {
        itemID = 99,
        count = 31,
        stacks = { { itemID = 99, count = 11, bag = 0, slot = 1 }, { itemID = 99, count = 20, bag = 0, slot = 2 } },
    }
    local plan = ns.mailPlan(row, 25)
    check(
        #plan == 2 and plan[1].take == 20 and plan[2].take == 5,
        "a mail quantity takes whole stacks first, then part of the last"
    )
end

local posted, searched = {}, {}
ItemLocation = {
    CreateFromBagAndSlot = function(_, bag, slot)
        return { bag = bag, slot = slot }
    end,
}
Enum = {
    ItemCommodityStatus = { Commodity = 2, Item = 1 },
    AuctionHouseSortOrder = { Price = 0 },
    BagIndex = { CharacterBankTab_1 = 6, Characterbanktab = -5 },
    BankType = { Character = 0 },
}
C_Bank = {
    FetchMaxNumBankTabs = function()
        return 4
    end,
    FetchPurchasedBankTabData = function()
        return { {}, {} }
    end,
    CanPurchaseBankTab = function()
        return false
    end,
}
C_Item.GetItemID = function(loc)
    return bagItems[loc.bag][loc.slot].itemID
end
C_Item.GetItemName = function(loc)
    return bagItems[loc.bag][loc.slot].name
end
C_AuctionHouse = {
    GetItemCommodityStatus = function()
        return 2
    end,
    PostCommodity = function(_, hours, qty, unit)
        posted[#posted + 1] = { qty = qty, unit = unit, hours = hours }
    end,
    PostItem = function() end,
    GetItemKeyFromItem = function(loc)
        return { itemID = bagItems[loc.bag][loc.slot].itemID }
    end,
    GetAvailablePostCount = function()
        return 7
    end,
    SendSearchQuery = function(key)
        searched[#searched + 1] = key.itemID
    end,
    GetNumCommoditySearchResults = function()
        return 2
    end,
    GetCommoditySearchResultInfo = function(_, i)
        return i == 1 and { unitPrice = 5000, containsOwnerItem = true } or { unitPrice = 6000 }
    end,
}
ns.db().queue[5] = "always"
fire("AUCTION_HOUSE_SHOW")
check(ns.where() == "auction", "auction house open")
ns.refresh()
local function E()
    return entry("Smoldering Rune")
end
check(E() ~= nil, "the queued item is in the bags")
check(#searched == 0, "opening the auction house searches nothing until the gamer asks")
check(#posted == 0 and ns.postBlock(E()) ~= nil, "no posting before the live price is in")
do
    ns.checkPrice(E(), true)
    check(#searched == 1 and searched[1] == 5, "a price check searches the live price of that item")
    check(
        grID(gr.checks[1].item) == 5 and gr.checks[1].options.urgent and gr.checks[1].options.force,
        "the item is asked for first in line"
    )
    local b = gr.lastBait
    check(
        b and b.maxListings == 15 and b.outlierMultiple == 3 and b.minJumpPercent == 5 and b.slopePercent == 50,
        "the bait settings go to Going Rate"
    )
    gr.looks["5"].state = "waiting"
    gr.notify()
    local n = #gr.checks
    ns.checkPrice(E(), true)
    check(
        #gr.checks == n + 1 and gr.checks[n + 1].options.urgent and not gr.checks[n + 1].options.force,
        "an item still queued is moved to the front, not asked again"
    )
    gr.looks["5"].state = "checking"
    gr.notify()
    local realCount = C_AuctionHouse.GetNumCommoditySearchResults
    C_AuctionHouse.GetNumCommoditySearchResults = function()
        return 0
    end
    for _ = 1, 3 do
        fire("COMMODITY_SEARCH_RESULTS_UPDATED", 5)
    end
    C_AuctionHouse.GetNumCommoditySearchResults = realCount
    check(ns.priceState(E()) == "none", "three empty answers mean nobody is selling it")
    ns.checkPrice(E(), true)
end
fire("COMMODITY_SEARCH_RESULTS_UPDATED", 5)
check(ns.listingFor(E()) == 5999, "price follows the cheapest listing that is not mine, less the undercut")
do
    local e = E()
    local realCount = C_AuctionHouse.GetNumCommoditySearchResults
    C_AuctionHouse.GetNumCommoditySearchResults = function()
        return 0
    end
    local before = #searched
    ns.checkPrice(e, true)
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", 5)
    check(
        ns.priceState(e) == "checking" and ns.listings(e.link or e.itemID).attempt == 2,
        "an empty answer is tried again"
    )
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", 5)
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", 5)
    check(ns.priceState(e) == "none" and #searched - before == 3, "three empty answers mean nobody is selling it")
    C_AuctionHouse.GetNumCommoditySearchResults = realCount
    ns.checkPrice(e, true)
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", 5)
    check(ns.priceState(e) == "ready", "a later check finds the listings again")
end
check(ns.priceTiers(E()) and #ns.priceTiers(E()) == 2, "the listings found are kept as price choices")
ns.pickPrice(E(), 8000)
check(ns.listingFor(E()) == 7999, "a chosen price replaces the lowest")
ns.pickPrice(E(), nil)
ns.sale(E()).qty = 3
ns.sale(E()).hours = 24
ns.sale(E()).price = 12345
check(ns.saleQty(E()) == 3 and ns.listingFor(E()) == 12345, "quantity and a typed price are kept")
ns.sale(E()).qty, ns.sale(E()).hours, ns.sale(E()).price = nil, nil, nil
check(ns.postOne(E()) == "pending" and ns.postWaiting(), "a post waits for the auction house to confirm it")
fire("AUCTION_HOUSE_AUCTION_CREATED")
check(not ns.postWaiting(), "the auction created confirms it")
check(#posted == 1, "one post per call")
check(posted[1].qty == 7, "a commodity posts with every stack at once")
check(posted[1].unit ~= nil and posted[1].hours == 2, "listing has a price and the 8 hour code")
check(
    gr.posts[1].bag == 0 and gr.posts[1].slot == 5 and gr.posts[1].hours == 8,
    "the post goes through Going Rate for 8 hours"
)
check(ns.deposit(E()) == 100 * 7 * 8, "the deposit is Going Rate's")
do
    local realPost = GoingRate.API.Post
    GoingRate.API.Post = function()
        return false, "Going Rate said no"
    end
    check(
        ns.postOne(E()) == false and ns.postFailure == "Going Rate said no" and not ns.postWaiting(),
        "a post Going Rate refuses says why"
    )
    GoingRate.API.Post = function(_, _, _, _, _, done)
        done(true)
        return true
    end
    ns.Logic.setOverride(ns.db(), 5, "auction")
    check(ns.postOne(E()) == true and not ns.postWaiting(), "a post confirmed at once is done at once")
    check(ns.db().override[5] == nil, "and a pass through protection ends once it posts")
    GoingRate.API.Post = realPost
    gr.confirming = function() end
    check(ns.postBlock(E()) == ns.AH_POSTING, "a post made outside this addon holds Post until it is confirmed")
    gr.confirming = nil
end

do
    local L = entry("Linen Cloth")
    check(ns.ahUnitPrice(L.link, L.itemID) == 15, "an item never checked this visit has Going Rate's stored price")
    local price, from, at = ns.marketPrice(L.link, L.itemID)
    check(from == "full" and at and math.abs(time() - at - 60) <= 1, "and says where and when it was seen")
end

do
    local a = C_AuctionHouse
    local realStatus, realPost = a.GetItemCommodityStatus, a.PostItem
    local itemPosts = {}
    a.GetItemCommodityStatus = function()
        return 1
    end
    a.GetNumItemSearchResults = function()
        return 1
    end
    a.GetItemSearchResultInfo = function()
        return { buyoutAmount = 500, quantity = 20 }
    end
    a.PostItem = function(_, _, qty, _, buyout)
        itemPosts[#itemPosts + 1] = { qty = qty, buyout = buyout }
    end
    local L = entry("Linen Cloth")
    L.commodity = nil
    ns.checkPrice(L, true)
    fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = 1 })
    local tiers = ns.priceTiers(L)
    check(tiers and tiers[1] and tiers[1].price == 500, "an item listing's buyout is read as a price each")
    local unit = ns.listingFor(L)
    ns.postOne(L)
    fire("AUCTION_HOUSE_AUCTION_CREATED")
    check(
        itemPosts[1] and itemPosts[1].buyout == unit and itemPosts[1].qty > 1,
        "an item posts its price each, not times the quantity"
    )
    a.GetItemCommodityStatus, a.PostItem = realStatus, realPost
    for _, x in ipairs(ns.entries) do
        x.commodity = nil
    end
    a.GetNumItemSearchResults, a.GetItemSearchResultInfo = nil, nil
end

do
    local e = E()
    local real = C_AuctionHouse.GetNumCommoditySearchResults
    C_AuctionHouse.GetNumCommoditySearchResults = function()
        return 0
    end
    ns.checkPrice(e, true)
    for _ = 1, 3 do
        fire("COMMODITY_SEARCH_RESULTS_UPDATED", 5)
    end
    check(ns.priceState(e) == "none", "no listings found")
    check(
        ns.postBlock(e) == nil and ns.listingFor(e) ~= nil and ns.usingHistory(e),
        "an unlisted item with history is priced from history"
    )
    C_AuctionHouse.GetNumCommoditySearchResults = real
end

do
    local e = E()
    ns.db().keep[5] = 3
    check(ns.available(e) == 4, "keep 3 of 7 leaves 4 to post")
    ns.db().keep[5] = 7
    check(ns.postBlock(e) ~= nil, "nothing is posted when everything is kept")
    ns.db().keep[5] = nil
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

local sale = ns.db().sold[#ns.db().sold]
buybackList = { { id = sale.itemID, qty = sale.count } }
fire("MERCHANT_UPDATE")
__hook_BuybackItem(1)
check(sale.back ~= nil, "buyback marks the sale")
do
    local infoWas, idWas = C_MerchantFrame.GetItemInfo, GetMerchantItemID
    C_MerchantFrame.GetItemInfo = function()
        return { name = "Salt", price = 50, stackCount = 5 }
    end
    GetMerchantItemID = function()
        return 77
    end
    __hook_BuyMerchantItem(1, 10)
    local b = ns.db().bought[#ns.db().bought]
    check(
        b and b.itemID == 77 and b.count == 10 and b.total == 100,
        "a vendor purchase is logged with what it cost for that many"
    )
    C_MerchantFrame.GetItemInfo = function()
        return { name = "Salt" }
    end
    local logged = #ns.db().bought
    __hook_BuyMerchantItem(1, 10)
    check(#ns.db().bought == logged, "a vendor purchase with no readable price is not logged")
    C_MerchantFrame.GetItemInfo, GetMerchantItemID = infoWas, idWas
end

fire("MERCHANT_SHOW")

check(ns.skinName == "blizzard", "plain look without a skin addon")

ns.euiS = {
    GetPanelColor = function()
        return 0.05, 0.05, 0.05, 0.95
    end,
    GetAccentColor = function()
        return 0.8, 0.1, 0.1
    end,
    GetFont = function()
        return "Fonts\\ARIALN.TTF", ""
    end,
    Button = function() end,
    Checkbox = function() end,
    EditBox = function() end,
}
ns.Skin.detect()
check(ns.skinName == "ellesmere", "EllesmereUI look applied")
check(ns.Skin.style.accent[1] == 0.8, "accent colour taken from EllesmereUI")

do
    local saleCalls, pending = {}, nil
    for k in pairs(used) do
        used[k] = nil
    end
    bagItems[0][3] = nil
    C_Container.SplitContainerItem = function(bag, slot, n)
        pending = { bag = bag, slot = slot, n = n }
    end
    C_Container.PickupContainerItem = function(bag, slot)
        if pending then
            local src = bagItems[pending.bag][pending.slot]
            src.count = src.count - pending.n
            bagItems[bag][slot] =
                { itemID = src.itemID, name = src.name, quality = src.quality, count = pending.n, price = src.price }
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
    for _, c in ipairs(saleCalls) do
        if c.itemID == 1 then
            linen = c
        end
    end
    check(linen and linen.count == 12, "keep 8 of 20 sells the other 12")
    check(bagItems[0][1].count == 8, "the stack left behind is the keep amount")
    local sold = d.sold[#d.sold]
    check(sold.itemID == 1 and sold.count == 12 and sold.total == 12 * 13, "the sale is recorded with the part sold")
end

do
    fire("MERCHANT_CLOSED")
    local d = ns.db()
    d.queue, d.auto, SaibaSelloutDB.protect = {}, {}, {}
    ns.toggleBags()
    local B = ns.bags
    local function row(name)
        for _, r in ipairs(B.rows) do
            if r:IsShown() and r.rec and r.rec.e and r.rec.e.name == name then
                return r
            end
        end
    end
    local function press(r, key, button)
        for _, b in ipairs(r.acts) do
            if b.key == key then
                b:GetScript("OnClick")(b, button or "LeftButton")
            end
        end
    end
    local r = row("Smoldering Rune")
    check(r and #r.acts == 5, "each item row has five action buttons")
    ssd.own = { "Crawlersmith", "Tester" }
    ssd.sent[#ssd.sent + 1] = { recipientName = "Bob", sentAt = time(), attachments = { { itemId = 5, quantity = 1 } } }
    press(r, "mail")
    local pick = ns.mailPick
    check(pick and pick:IsShown() and d.queue[5] == nil, "Mail with nobody picked asks who first")
    local names = {}
    for _, b in ipairs(pick.rows) do
        if b:IsShown() then
            names[#names + 1] = b.name .. ":" .. b.why:GetText()
        end
    end
    check(
        table.concat(names, ",") == "Crawlersmith:your character,Kyun:mailed it before,Bob:mailed it before",
        "it lists your other characters, then who got it before"
    )
    tipLines = {}
    for _, b in ipairs(row("Smoldering Rune").acts) do
        if b.key == "mail" then
            b:GetScript("OnEnter")(b)
        end
    end
    local asked = false
    for _, l in ipairs(tipLines) do
        if tostring(l):match("^No one is set to get") then
            asked = true
        end
    end
    check(asked, "the Mail tooltip says nobody is set yet")
    pick.rows[3]:GetScript("OnClick")(pick.rows[3])
    check(
        d.queue[5] == "mail" and not pick:IsShown() and ns.Logic.mailRecipients(d, 5)[1].name == "Bob",
        "picking someone queues it once to them"
    )
    press(row("Smoldering Rune"), "mail")
    press(row("Smoldering Rune"), "mail")
    check(d.queue[5] == "mail" and not pick:IsShown(), "with someone picked, Mail just queues again")
    local kit = { itemID = 99, name = "Kit", count = 7 }
    ns.openMailPick(kit, nil, false, 7)
    pick.how.up:GetScript("OnClick")(pick.how.up)
    check(pick.how:GetText() == "7", "How many never steps past what is free")
    pick.how.down:GetScript("OnClick")(pick.how.down)
    pick.how:GetScript("OnMouseWheel")(pick.how, -1)
    check(pick.how:GetText() == "5", "its down button and the wheel step it down")
    pick.how:SetText("4")
    pick.search:SetText("Mira")
    pick.search:GetScript("OnEnterPressed")(pick.search)
    check(pick:IsShown() and d.queue[99] == "mail", "on a stack, a pick queues that many and stays open for the next")
    pick.how:SetText("4")
    pick.remember:SetChecked(false)
    pick.rows[1]:GetScript("OnClick")(pick.rows[1])
    check(
        pick.picked:GetText() == "Mail to Mira 4, Crawlersmith 4 |cffff8a1f(1 short)|r",
        "it lists who gets how many, and the shortfall"
    )
    check(ns.Logic.mailRecipients(d, 99)[2].once == true, "Remember off makes it a one-off")
    pick:Hide()
    d.queue[99], d.mailFor[99] = nil, nil
    press(row("Smoldering Rune"), "mail")
    check(d.queue[5] == nil, "a second click takes it off")
    press(row("Smoldering Rune"), "bank", "RightButton")
    check(d.queue[5] == "bank:always", "right-click queues every visit")
    press(row("Smoldering Rune"), "protect")
    check(d.ignore[5] ~= nil and d.queue[5] == "bank:always", "Protect keeps a bank queue")
    press(row("Smoldering Rune"), "protect")
    press(row("Smoldering Rune"), "mail")
    press(row("Smoldering Rune"), "protect")
    check(d.ignore[5] ~= nil and d.queue[5] == nil, "Protect clears any other queue")
    press(row("Smoldering Rune"), "vendor")
    check(d.queue[5] == nil, "a protected item's buttons do nothing")
    press(row("Smoldering Rune"), "bank")
    check(d.queue[5] == "bank", "except Bank")
    press(row("Smoldering Rune"), "bank")
    press(row("Smoldering Rune"), "protect")
    check(d.ignore[5] == nil, "Protect again unprotects")
    check(d.queue[5] == "mail", "and the mail queue it had before Protect comes back")
    d.queue[5] = nil
    local before = #d.sold
    fire("MERCHANT_SHOW")
    flush()
    local rune = row("Silk Robe")
    if rune then
        press(rune, "vendor")
        flush()
    end
    check(#d.sold > before, "Vendor at a vendor sells right away")
    fire("MERCHANT_CLOSED")
    local deposited = {}
    C_Container.UseContainerItem = function(bag, slot)
        deposited[#deposited + 1] = bagItems[bag][slot].itemID
    end
    d.queue[5] = "bank"
    BankFrame = Frame.new()
    BankFrame:Show()
    fire("BANKFRAME_OPENED")
    flush()
    check(deposited[1] == 5 and d.queue[5] == nil, "an item queued once for the bank goes in when the bank opens")
    BankFrame:Hide()
    fire("BANKFRAME_CLOSED")
    ns.toggleBags()
end
do
    local A, BANKER = ns.activity, 8
    local realTime, now = GetTime, 5000
    GetTime = function()
        return now
    end
    fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", BANKER)
    now = now + 30
    BankFrame:Hide()
    check(
        ns.bankOpen and ns.where() == "bank",
        "the bank counts as open from the game's open event on, even with the game's window hidden"
    )
    A.showGame()
    check(
        BankFrame.parent == UIParent and BankFrame:IsShown() and A.gameVisit == "bank",
        "Show The Game's Window at the bank brings the game's bank window back"
    )
    fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", BANKER)
    check(
        not ns.bankOpen and ns.where() ~= "bank" and BankFrame.parent ~= UIParent,
        "the game's close event ends the visit and tucks the game's bank window away again"
    )
    BankFrame:Hide()
    local openWas = A.state().open
    local bagsWas = ns.bags.frame:IsShown()
    ns.setBagsShown(true)
    ns.merchantOpen = true
    MerchantFrame:Show()
    A.state().open = true
    A.sync()
    check(
        rawget(MerchantFrame, "alpha") == 0 and MerchantFrame:IsShown(),
        "at a vendor with the Activity window open, the game's merchant window is hidden but stays open for selling"
    )
    A.showGame()
    check(
        A.gameVisit == "vendor" and not A.frame:IsShown() and rawget(MerchantFrame, "alpha") == 1,
        "Show The Game's Window at a vendor brings the game's window back and hides the panel"
    )
    A.gameVisit = nil
    A.state().open = false
    A.sync()
    check(rawget(MerchantFrame, "alpha") == 1, "with the Activity window closed, the game's merchant window shows")
    A.state().open = true
    A.sync()
    local host = A.frame:GetParent()
    local function follow(script)
        local fn = A.frame:GetScript(script)
        if fn then
            fn(A.frame)
        end
    end
    local hostWas = rawget(host, "shown")
    host.shown = false
    follow("OnHide")
    check(
        not A.frame:IsVisible() and rawget(MerchantFrame, "alpha") == 1,
        "closing Inventory at a vendor takes the panel with it and the game's merchant window shows again"
    )
    host.shown = hostWas
    follow("OnShow")
    check(
        A.frame:IsVisible() and rawget(MerchantFrame, "alpha") == 0,
        "opening Inventory again brings the panel back and hides the game's merchant window"
    )
    A.state().open = false
    A.sync()
    ns.merchantOpen = false
    MerchantFrame:Hide()
    A.gameVisit, A.state().open = nil, openWas
    ns.setBagsShown(bagsWas)
    A.sync()
    GetTime = realTime
end

do
    local d = ns.db()
    d.queue, SaibaSelloutDB.protect = { [5] = "mail" }, {}
    ns.toggleBags()
    local B = ns.bags
    local mail
    for _, b in ipairs(B.footBtns) do
        if b.key == "mail" then
            mail = b
        end
    end
    check(mail:IsShown() and mail.text:GetText() == "1", "the Mail count shows one queued item")
    mail:GetScript("OnClick")(mail)
    local names = {}
    for _, rec in ipairs(B.data) do
        if rec.kind == "item" then
            names[#names + 1] = rec.e.name
        end
    end
    check(#names == 1 and names[1] == "Smoldering Rune", "clicking it shows only that item")
    d.queue[5] = "bank"
    ns.updateBags()
    local still
    for _, rec in ipairs(B.data) do
        if rec.kind == "item" and rec.e.name == "Smoldering Rune" then
            still = true
        end
    end
    check(still, "queuing it for another action keeps its row in the filter")
    local faded
    for _, r in ipairs(B.rows) do
        if r:IsShown() and r.rec and r.rec.e and r.rec.e.name == "Smoldering Rune" then
            faded = r.name.alpha
        end
    end
    check(faded and faded < 1, "and dims it")
    local wasQ, wasIgnore, wasFilter = d.queue[5], d.ignore[5], B.footFilter
    d.queue[5], d.ignore[5], B.footFilter = nil, true, nil
    ns.updateBags()
    local kept
    for _, r in ipairs(B.rows) do
        if r:IsShown() and r.rec and r.rec.e and r.rec.e.name == "Smoldering Rune" then
            kept = r
        end
    end
    check(
        kept and rawget(kept.icon, "alpha") == 1 and not kept.name:GetText():find("|cff8a8a8a", 1, true),
        "away from a vendor, auction house or mailbox a protected item is not dimmed"
    )
    local wasMerchant = ns.merchantOpen
    ns.merchantOpen = true
    ns.updateBags()
    for _, r in ipairs(B.rows) do
        if r:IsShown() and r.rec and r.rec.e and r.rec.e.name == "Smoldering Rune" then
            kept = r
        end
    end
    check(
        kept and rawget(kept.icon, "alpha") == 0.5 and kept.name:GetText():find("|cff8a8a8a", 1, true),
        "at a vendor a protected item with nothing spare is dimmed to half, its name grey"
    )
    ns.merchantOpen = wasMerchant
    local wasArea = d.bags.area
    d.bags.area = "gfas:auction"
    ns.Logic.setOverride(d, 5, "auction")
    ns.updateBags()
    local passRow
    for _, r in ipairs(B.rows) do
        if r:IsShown() and r.rec and r.rec.e and r.rec.e.name == "Smoldering Rune" then
            passRow = r
        end
    end
    check(
        passRow
            and rawget(passRow.icon, "alpha") == 1
            and passRow.name:GetText():find("pass", 1, true)
            and not passRow.name:GetText():find("|cff8a8a8a", 1, true),
        "with a pass to post it, it shows undimmed at the auction house, marked pass"
    )
    d.override[5], d.bags.area = nil, wasArea
    d.queue[5], d.ignore[5], B.footFilter = wasQ, wasIgnore, wasFilter
    ns.updateBags()
    mail:GetScript("OnClick")(mail)
    check(#B.data > 2, "clicking again shows everything")
    B.moneyHit:GetScript("OnEnter")(B.moneyHit)
    check(
        B.moneyTip and B.moneyTip:IsShown() and B.moneyTip.rows.total.q:GetText() ~= nil,
        "hovering the money shows what is waiting"
    )
    check(
        B.moneyTip.session:GetText():find("This session:", 1, true) and B.sessionTotals.sold.items > 0,
        "and at its foot what was sold this session"
    )
    B.moneyHit:GetScript("OnLeave")(B.moneyHit)
    d.queue = {}
    ns.toggleBags()
end

do
    local d = ns.db()
    ns.toggleBags()
    local B = ns.bags
    local heldKeep = d.keep[1]
    d.keep[1] = nil
    ns.Logic.setIgnored(d, 5, true)
    d.bags.area = "gfas:protected"
    ns.updateBags()
    local names = {}
    for _, rec in ipairs(B.data) do
        if rec.kind == "item" then
            names[#names + 1] = rec.e.name
        end
    end
    check(table.concat(names, ",") == "Smoldering Rune", "Protected shows only protected items")
    check(B.data[1] and B.data[1].kind ~= "item", "under their category headers")
    local filter
    for _, b in ipairs(B.sideButtons) do
        if b:IsShown() and not rawget(b, "isArea") and not rawget(b, "isHeading") then
            filter = filter or b
        end
    end
    filter:GetScript("OnClick")(filter)
    check(d.bags.area == "gfas:protected" and d.bags.selected == filter.key, "a category filters within the area")
    filter:GetScript("OnClick")(filter)
    check(d.bags.selected == nil, "and a second click clears the filter")
    local fkey = filter.key
    filter:GetScript("OnClick")(filter)
    local allItems = B.viewPick.items[1]
    local recentBtn = B.viewPick.items[2]
    recentBtn:GetScript("OnClick")(recentBtn)
    check(d.bags.area == "gfas:recent" and d.bags.selected == nil, "switching views clears the filter by default")
    d.opts.keepFilter = true
    d.bags.area, d.bags.selected = "gfas:protected", fkey
    allItems:GetScript("OnClick")(allItems)
    check(d.bags.area == nil and d.bags.selected == fkey, "with keepFilter on, the filter follows to the next view")
    d.opts.keepFilter = false
    d.bags.area, d.bags.selected = nil, nil
    ns.updateBags()
    local empty
    for _, b in ipairs(B.sideButtons) do
        local k = rawget(b, "key")
        if
            b:IsShown()
            and k
            and not rawget(b, "isArea")
            and not rawget(b, "isHeading")
            and k ~= filter.key
            and (B.counts[k] or 0) > 0
            and not empty
        then
            empty = k
        end
    end
    check(empty, "some category holds no protected item")
    d.bags.selected = empty
    d.bags.area = "gfas:protected"
    ns.updateBags()
    check(
        d.bags.selected == nil and #B.data > 0,
        "switching to a view with nothing in the filter's category clears the filter"
    )
    d.bags.area = "gfas:protected"
    d.bags.selected = filter.key
    ns.updateBags()
    check(d.bags.selected == filter.key, "a filter the view has items in stays")
    d.bags.selected = nil
    do
        local e5
        for _, e in ipairs(ns.entries) do
            if e.itemID == 5 then
                e5 = e
            end
        end
        local function listed()
            for _, rec in ipairs(B.data) do
                if rec.kind == "item" and rec.e.itemID == 5 then
                    return true
                end
            end
        end
        check(e5 and d.ignore[5] ~= nil, "item 5 is fully protected for the view checks")
        local wasQ, wasAuto = d.queue[5], d.auto[5]
        ns.Logic.setQueue(d, 5, "auction")
        if (e5.vendorUnit or 0) > 0 then
            d.bags.area = "gfas:vendor"
            ns.updateBags()
            check(listed(), "a fully protected item is listed in the Vendor view")
        end
        if not e5.bound then
            d.bags.area = "gfas:auction"
            ns.updateBags()
            check(listed(), "and in the Auction view")
            local inQueue
            for _, q in ipairs(B.postQueue or {}) do
                if q.itemID == 5 then
                    inQueue = true
                end
            end
            check(not inQueue, "but stays off the post queue, even when queued")
            local r5
            for _, x in ipairs(B.rows) do
                if x:IsShown() and x.rec and x.rec.kind == "item" and x.rec.e.itemID == 5 and not x.rec.stack then
                    r5 = x
                end
            end
            ns.Logic.setQueue(d, 5, nil)
            B.postProtected(r5)
            check(
                ns.protectConfirm:IsShown() and not B.postNextE,
                "a right-click on it at the auction house asks first"
            )
            ns.protectConfirm.yes:GetScript("OnClick")(ns.protectConfirm.yes)
            check(
                d.override[5] == "auction" and B.postNextE and B.postNextE.itemID == 5 and ns.available(B.postNextE) > 0,
                "Yes queues it and it posts next, all of it"
            )
            inQueue = false
            for _, q in ipairs(B.postQueue or {}) do
                if q.itemID == 5 then
                    inQueue = true
                end
            end
            check(inQueue, "and with the pass it is in the post queue")
            ns.Logic.setQueue(d, 5, "vendor")
            check(d.override[5] == nil, "the pass ends when it leaves the auction queue")
            ns.Logic.setOverride(d, 5, "auction")
            ns.Logic.dropOverrides(d, "auction")
            check(d.override[5] == nil, "and every auction pass can be dropped at once")
            B.chosenNext = nil
        end
        d.queue[5], d.auto[5] = wasQ, wasAuto
    end
    ns.Logic.setIgnored(d, 5, false)
    d.bags.area = "gfas:history"
    ns.updateBags()
    check(
        B.data[1] and B.data[1].kind == "parent" and B.data[1].node.name == "Today",
        "History groups by day, today first"
    )
    local soldRow
    for _, rec in ipairs(B.data) do
        if rec.how == "Sold to vendor" then
            soldRow = rec
        end
    end
    check(#d.sold > 0 and soldRow, "History lists what was sold")
    local tools = B.histTools
    check(tools:IsShown() and tools.group.text:GetText() == "Group: Day", "History shows its Group button over Actions")
    tools.group:GetScript("OnClick")(tools.group, "LeftButton")
    check(tools.group.menu:IsShown() and #tools.group.items == 3, "Group opens its list of Day, Category and None")
    tools.group.items[3]:GetScript("OnClick")(tools.group.items[3], "LeftButton")
    check(
        d.bags.histGroup == "none" and B.data[1].kind == "log" and tools.group.text:GetText() == "Group: None",
        "picking None shows the flat list"
    )
    check(
        B.logCell({ gold = -250 }, "profit") == "|cffe06060-" .. ns.Logic.plainMoney(250) .. "|r",
        "a sale below vendor shows what it lost, in red"
    )
    local lossy = { itemID = 990, count = 1, vendorUnit = 500, ahUnit = 100 }
    local realProfit = ns.Logic.profitEa
    ns.Logic.profitEa = function()
        return -250
    end
    check(
        B.itemCell(lossy, "profit") == B.logCell({ gold = -250 }, "profit"),
        "and a loss reads the same in the item list"
    )
    ns.Logic.profitEa = realProfit
    check(
        B.logCell({ gold = 0 }, "profit"):find("-", 1, true) and B.logCell({}, "profit"):find("-", 1, true),
        "and nothing known or nothing gained is a dash"
    )
    B.query = "auction"
    ns.updateBags()
    local allAuction = #B.data > 0
    for _, rec in ipairs(B.data) do
        if rec.kind == "log" and rec.event.place ~= "auction" then
            allAuction = false
        end
    end
    check(allAuction, "the History search matches where an item went, such as the auction house")
    B.query = ""
    ns.updateBags()
    check(B.headButtons[#B.headButtons].label:GetText() == "Item", "and its header reads Item")
    local atAuction
    for _, rec in ipairs(B.data) do
        if rec.how == "Sold at auction" and rec.gold == 5225 and rec.itemID == 4 then
            atAuction = true
        end
    end
    check(atAuction, "and what sold at auction, from Going Rate")
    local soldWas = {}
    for i, r in ipairs(d.sold) do
        soldWas[i] = r
    end
    local realAfter = C_Timer.After
    C_Timer.After = function() end
    tools.clear:GetScript("OnClick")(tools.clear)
    check(#d.sold > 0 and tools.clear.text:GetText() == "Click Again", "Clear history asks for a second click")
    tools.clear:GetScript("OnClick")(tools.clear)
    check(#d.sold == 0, "and the second clears Vendored history")
    C_Timer.After = realAfter
    for i, r in ipairs(soldWas) do
        d.sold[i] = r
    end
    d.bags.histGroup = nil
    d.bags.area = "gfas:protected"
    gr.looks = {}
    gr.notify()
    fire("AUCTION_HOUSE_SHOW")
    ns.updateBags()
    check(
        d.bags.area == "gfas:auction"
            and ns.activity.state().view == "auction"
            and ns.activity.state().sections.auction == "Buy",
        "the auction house opens Activity on Auction: Buy and Inventory on its Auction view"
    )
    ns.activity.state().sections.auction = "Sell"
    check(ns.activity.LISTS["auction:Sell"] == nil, "Sell has no list of its own; Inventory's Auction view is the list")
    local sell = setmetatable({}, {
        __index = function(_, k)
            return k == "data" and B.data or k == "rows" and B.rows or nil
        end,
    })
    local bound = false
    for _, rec in ipairs(sell.data) do
        if rec.kind == "item" and rec.e.bound then
            bound = true
        end
    end
    check(not bound, "Auction leaves out bound items")
    local sellable = {}
    for _, rec in ipairs(sell.data) do
        if rec.kind == "item" and not rec.stack then
            sellable[#sellable + 1] = rec.e
        end
    end
    check(#sellable >= 2, "something to queue")
    local secs = {}
    for _, rec in ipairs(sell.data) do
        if rec.section then
            secs[#secs + 1] = rec.node.name
        end
    end
    check(
        secs[#secs] == "Other Auctionable Items" or secs[#secs] == "Recommended for Auction",
        "unqueued items sit in their own sections, with headers"
    )
    local function recommendedIDs()
        local ids, inRec = {}, false
        for _, rec in ipairs(sell.data) do
            if rec.section then
                inRec = rec.node.name == "Recommended for Auction"
            elseif inRec and rec.kind == "item" and not rec.stack then
                ids[rec.e.itemID] = rec.e.count
            end
        end
        return ids
    end
    local keptID, keptCount = next(recommendedIDs())
    check(keptID, "something is recommended for auction")
    if keptID then
        d.keep[keptID] = keptCount
        ns.updateBags()
        check(not recommendedIDs()[keptID], "keeping all of an item takes it off Recommended for Auction")
        d.keep[keptID] = keptCount - 1
        ns.updateBags()
        check(keptCount < 2 or recommendedIDs()[keptID], "holding more than the keep leaves it recommended")
        d.keep[keptID] = nil
        ns.updateBags()
    end
    ns.Logic.setQueue(d, sellable[1].itemID, "auction")
    ns.Logic.setQueue(d, sellable[2].itemID, "auction")
    ns.updateBags()
    check(#B.postQueue == 2 and B.postNextE == B.postQueue[1], "two queued: posting the first")
    check(searched[#searched] == B.postNextE.itemID, "the item posting next gets its price checked")
    local before = #searched
    ns.updateBags()
    check(#searched == before, "and not again on every redraw")
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", B.postNextE.itemID)
    ns.priceTick()
    check(#searched == before, "a fresh price is left alone")
    local realTime = time
    time = function()
        return realTime() + 16
    end
    ns.priceTick()
    time = realTime
    check(
        #searched == before + 1 and searched[#searched] == B.postNextE.itemID,
        "after 15 s waiting it is checked again"
    )
    check(ns.listingFor(B.postNextE) ~= nil, "and the old price stays usable while it is")
    fire("COMMODITY_SEARCH_RESULTS_UPDATED", B.postNextE.itemID)
    local P = ns.postPanel
    ns.updateBags()
    check(
        P and P:IsShown() and P.name:GetText():find(B.postNextE.name, 1, true),
        "the post panel shows the item posting next"
    )
    check(P.gold:GetText() ~= "" or P.silver:GetText() ~= "" or P.copper:GetText() ~= "", "with its price filled in")
    check(
        P.tiers[1]:IsShown() and P.tiers[1].tier.price == 5000 and P.tiers[1].price:GetText():find("yours", 1, true),
        "the lowest listings are listed, yours marked"
    )
    check(P.tiers[2].lit:IsShown(), "and the cheapest that is not yours is the one followed")
    do
        local A = C_AuctionHouse
        local n, info = A.GetNumCommoditySearchResults, A.GetCommoditySearchResultInfo
        local out = { 9000, 4000, 6000 }
        A.GetNumCommoditySearchResults = function()
            return 3
        end
        A.GetCommoditySearchResultInfo = function(_, i)
            return { unitPrice = out[i], quantity = i == 2 and 5 or 1 }
        end
        ns.recheckNext()
        fire("COMMODITY_SEARCH_RESULTS_UPDATED", B.postNextE.itemID)
        A.GetNumCommoditySearchResults, A.GetCommoditySearchResultInfo = n, info
        local got = {}
        for i = 1, 3 do
            got[i] = P.tiers[i].tier and P.tiers[i].tier.price
        end
        check(
            table.concat(got, ",") == "4000,6000,9000" and select(2, ns.priceState(B.postNextE)) == 4000,
            "listings that come back out of order are sorted, and the cheapest is followed"
        )
        out = { 1000, 6000 }
        local qty = { 1, 20 }
        A.GetNumCommoditySearchResults = function()
            return 2
        end
        A.GetCommoditySearchResultInfo = function(_, i)
            return { unitPrice = out[i], quantity = qty[i] }
        end
        ns.recheckNext()
        fire("COMMODITY_SEARCH_RESULTS_UPDATED", B.postNextE.itemID)
        A.GetNumCommoditySearchResults, A.GetCommoditySearchResultInfo = n, info
        check(
            select(2, ns.priceState(B.postNextE)) == 6000
                and P.tiers[1].hook:IsShown()
                and P.tiers[1].strikeP:IsShown()
                and P.tiers[2].lit:IsShown()
                and not P.tiers[2].hook:IsShown(),
            "a bait listing is struck, hooked and passed over"
        )
        ns.recheckNext()
        fire("COMMODITY_SEARCH_RESULTS_UPDATED", B.postNextE.itemID)
    end
    P.gold:SetText("2")
    P.silver:SetText("")
    P.copper:SetText("")
    P.gold:GetScript("OnTextChanged")(P.gold, true)
    check(ns.listingFor(B.postNextE) == 20000 and P.how:GetText() == "Typed by you", "a typed price is used as it is")
    check(
        P.copper.up and P.copper.down and P.gold.up and P.qty.up,
        "the quantity and each coin box have up and down buttons"
    )
    P.copper.up:GetScript("OnClick")(P.copper.up)
    check(ns.listingFor(B.postNextE) == 20001 and P.copper:GetText() == "1", "copper up adds a copper")
    P.silver:GetScript("OnMouseWheel")(P.silver, -1)
    check(
        ns.listingFor(B.postNextE) == 19901 and P.gold:GetText() == "1" and P.silver:GetText() == "99",
        "the wheel down over silver takes a silver, borrowing from the gold"
    )
    P.gold.down:GetScript("OnClick")(P.gold.down)
    P.gold.down:GetScript("OnClick")(P.gold.down)
    check(ns.listingFor(B.postNextE) == 1, "stepping below nothing stops at one copper")
    do
        local e = B.postNextE
        local was, most = ns.sale(e).qty, ns.available(e)
        ns.sale(e).qty = most
        ns.postRefresh()
        P.qty.up:GetScript("OnClick")(P.qty.up)
        check(ns.saleQty(e) == most, "the quantity never steps past what can be posted")
        P.qty:GetScript("OnMouseWheel")(P.qty, -1)
        check(
            most == 1 or (ns.saleQty(e) == most - 1 and P.qty:GetText() == tostring(most - 1)),
            "and the wheel steps it down"
        )
        ns.sale(e).qty = was
    end
    P.tiers[1]:GetScript("OnClick")(P.tiers[1])
    check(
        ns.sale(B.postNextE).price == nil and ns.pickedPrice(B.postNextE) == 5000,
        "clicking a listing follows it instead"
    )
    d.keep[1] = nil
    local wasNext, postedBefore = B.postNextE.itemID, #posted
    do
        local e = B.postNextE
        local vendor = e.vendorUnit
        e.vendorUnit = 1000000
        local shown
        local realShow = StaticPopup_Show
        StaticPopup_Show = function(which)
            shown = which
        end
        GoingForASong_Post()
        StaticPopup_Show = realShow
        check(
            shown == "GOINGFORASONG_POST_LOSS" and #posted == postedBefore,
            "a price under the vendor's asks before posting"
        )
        ns.postRefresh()
        check(P.note:GetText():find("Below vendor price", 1, true), "and warns in the panel")
        e.vendorUnit = vendor
    end
    GoingForASong_Post()
    check(
        #posted == postedBefore + 1 and B.postNextE and B.postNextE.itemID == wasNext,
        "Post waits on the auction house before moving on"
    )
    fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
    check(B.postNextE.itemID == wasNext, "a dropped post stays queued")
    check(P.note:GetText():find("Not posted", 1, true) and P.note:IsShown(), "and says so in the price list")
    check(P.noteRows > 0, "which gives up its bottom listings to the note instead of covering them")
    local function abovePost(r)
        for _, a in ipairs(rawget(r, "anchors") or {}) do
            if a.point:find("BOTTOM") then
                if a.rel == P.post then
                    return a.y or 0
                end
                local h = a.relPoint:find("TOP") and (rawget(a.rel, "h") or (a.rel:GetText() ~= "" and 28 or 0)) or 0
                return abovePost(a.rel) + h + (a.y or 0)
            end
        end
    end
    local function rowsAt()
        return table.concat(
            { abovePost(P.profitL), abovePost(P.vals.profit), abovePost(P.vals.get), abovePost(P.vals.deposit) },
            ","
        )
    end
    local noteRows = rowsAt()
    check(rawget(P, "status") == nil, "there is no notice line above Post")
    realAfter, realTime = C_Timer.After, GetTime
    local later, now = {}, -10
    C_Timer.After = function(_, fn)
        later[#later + 1] = fn
    end
    GetTime = function()
        return now
    end
    C_AuctionHouse.IsThrottledMessageSystemReady = function()
        return false
    end
    ns.postRefresh()
    check(
        P.post.text:GetText() == "Scanning..." and P.post.enabled == false,
        "a scan greys Post and it reads Scanning..."
    )
    check(not P.note:IsShown() and P.noteRows == 0, "with no scan notice in the price list")
    check(rowsAt() == noteRows, "the Profit, You get and Deposit rows stay put")
    GoingForASong_Post()
    check(#posted == postedBefore + 1, "and nothing is posted while it is busy")
    C_AuctionHouse.IsThrottledMessageSystemReady = nil
    now = now + 0.5
    ns.postRefresh()
    check(P.post.text:GetText() == "Scanning...", "it stays Scanning... in the gap between a scan's queries")
    now = now + 0.2
    for _, fn in ipairs(later) do
        fn()
    end
    check(P.post.text:GetText() == "Post" and P.post.enabled, "and goes back to Post once the scan has ended")
    check(not P.note:IsShown(), "pressing Post mid-scan leaves no notice behind")
    C_Timer.After, GetTime = realAfter, realTime
    GoingForASong_Post()
    fire("AUCTION_HOUSE_AUCTION_CREATED")
    check(
        #posted == postedBefore + 2 and B.postNextE and B.postNextE.itemID ~= wasNext,
        "Post posts it and moves on to the next"
    )
    check(B.posted == 1, "and counts it")
    B.done = {}
    B.posted = 0
    ns.Logic.setQueue(d, wasNext, "auction")
    ns.updateBags()
    do
        local id = B.postNextE.itemID
        P.vendor:GetScript("OnClick")(P.vendor)
        check(
            ns.Logic.queueOf(d, id) == "vendor" and B.postNextE.itemID ~= id,
            "Vendor moves the item to the vendor queue and on to the next"
        )
        ns.Logic.setQueue(d, id, "auction")
        ns.updateBags()
        id = B.postNextE.itemID
        P.mail:GetScript("OnClick")(P.mail)
        check(ns.Logic.queueOf(d, id) == "mail", "Mail moves it to the mail queue")
        ns.Logic.setQueue(d, id, "auction")
        ns.updateBags()
    end
    local first = sell.data[1]
    check(first and first.kind ~= "item", "the queue's rows start with a header")
    local lit
    for _, r in ipairs(sell.rows) do
        if r:IsShown() and r.next:IsShown() then
            lit = r
        end
    end
    check(lit and lit.rec.e == B.postNextE, "the item posting next is lit")
    local other
    for _, r in ipairs(sell.rows) do
        if
            r:IsShown()
            and r.rec.kind == "item"
            and r.rec.e.itemID ~= B.postNextE.itemID
            and r.rec.inSection == "gfas:sec:queued"
        then
            other = other or r
        end
    end
    check(other and other.rec.pick and not other.slot:IsShown(), "an Auction row takes its clicks from its bag slot")
    local pickedID = other.rec.e.itemID
    local lifted
    local realPickup = C_Container.PickupContainerItem
    C_Container.PickupContainerItem = function()
        lifted = true
    end
    B.onRowClick(other, "LeftButton")
    check(lifted and B.postNextE.itemID ~= pickedID, "left-click picks it up")
    for _, l in pairs(gr.looks) do
        if l.itemID == pickedID then
            l.state = "failed"
        end
    end
    gr.notify()
    B.onRowClick(other, "RightButton")
    check(B.postNextE.itemID == pickedID, "right-click on a queued row makes it post next")
    check(searched[#searched] == pickedID, "and checks its price")
    do
        local api, query = GoingRate.API, nil
        local searchWas = api.Search
        api.Search = function(q)
            query = q
            return true
        end
        ns.activity.state().sections.auction = "Buy"
        B.onRowClick(other, "RightButton")
        check(
            query and query.exactMatch == true and query.text == other.rec.e.name,
            "on Buy, right-click searches the item by exact name"
        )
        ns.db().opts.ahClick = "sell"
        query = nil
        B.onRowClick(other, "RightButton")
        check(
            query == nil and ns.activity.state().sections.auction == "Sell",
            "set to Always sells, right-click loads it on Sell from any tab"
        )
        ns.db().opts.ahClick = "follow"
        api.Search = searchWas
        ns.buy.box:SetText("")
        ns.buy.exact, ns.buy.searched, ns.buy.results = nil, nil, {}
    end
    lifted = false
    for _, r in ipairs(sell.rows) do
        if r:IsShown() and r.rec.kind == "item" and r.rec.e.itemID == pickedID then
            r.scripts.OnDragStart(r)
        end
    end
    C_Container.PickupContainerItem = realPickup
    check(lifted, "and dragging it still picks it up")
    B.chosenNext = nil
    ns.updateBags()
    local was = B.postNextE
    B.skipNext()
    check(B.postNextE.itemID ~= was.itemID, "Skip moves on to the next")
    local tagged
    for _, r in ipairs(sell.rows) do
        if r:IsShown() and r.rec.e and r.rec.e.itemID == was.itemID then
            tagged = r.name:GetText():find("skipped", 1, true)
        end
    end
    check(tagged, "a skipped item says so")
    ns.Logic.setQueue(d, sellable[1].itemID, nil)
    ns.Logic.setQueue(d, sellable[2].itemID, nil)
    fire("AUCTION_HOUSE_CLOSED")
    ns.updateBags()
    d.bags.area = nil
    ns.toggleBags()
    d.keep[1] = heldKeep
end

do
    local d = ns.db()
    d.auto = {}
    ns.toggleBags()
    local B = ns.bags
    local sorted
    C_Container.SortBags = function()
        sorted = true
    end
    B.sortBtn:GetScript("OnClick")(B.sortBtn)
    check(sorted, "Sort Items asks the game to sort")
    B.bagBtn:GetScript("OnClick")(B.bagBtn)
    check(B.bagBar:IsShown(), "Bags shows the bag bar")
    B.bagBtn:GetScript("OnClick")(B.bagBtn)
    check(not B.bagBar:IsShown(), "and hides it")
    local row
    for _, r in ipairs(B.rows) do
        local e = r.rec and r.rec.e
        if
            r:IsShown()
            and e
            and e.quality > 0
            and (e.vendorUnit or 0) > 0
            and not d.ignore[e.itemID]
            and (d.keep[e.itemID] or 0) < (e.count or 1)
        then
            row = row or r
        end
    end
    local vendor
    for _, b in ipairs(row.acts) do
        if b.key == "vendor" then
            vendor = b
        end
    end
    vendor:GetScript("OnClick")(vendor, "RightButton")
    check(d.auto[row.rec.e.itemID] == true, "right-click Vendor puts the item on the Auto-Sell List")
    vendor:GetScript("OnClick")(vendor, "RightButton")
    check(not d.auto[row.rec.e.itemID], "and a second right-click takes it off")
    d.auto = {}
    ns.toggleBags()
end

do
    local eui = EUI_Bags
    EUI_Bags = nil
    ContainerFrame1 = Frame.new(UIParent)
    local clock = GetTime
    GetTime = function()
        return 50
    end
    ns.followBags()
    check(ContainerFrame1:GetParent() ~= UIParent, "the game's bag frames are parked")
    __hook_ToggleAllBags()
    check(GoingForASongBags:IsShown(), "the bag key opens this window")
    __hook_ToggleBackpack()
    check(GoingForASongBags:IsShown(), "the same key press reaching ToggleBackpack does not close it again")
    GetTime = function()
        return 99
    end
    __hook_ToggleAllBags()
    check(not GoingForASongBags:IsShown(), "a second press closes it")
    __hook_OpenAllBags(MerchantFrame)
    check(GoingForASongBags:IsShown(), "a merchant opens it")
    __hook_CloseAllBags(MerchantFrame)
    check(not GoingForASongBags:IsShown(), "and closes it again")
    EUI_Bags, GetTime = eui, clock
end

do
    ns.toggleBags()
    local B = ns.bags
    local item, header
    for _, r in ipairs(B.rows) do
        if r:IsShown() and r.rec then
            if r.rec.kind == "item" then
                item = item or r
            else
                header = header or r
            end
        end
    end
    local slot = item and item.slot
    check(slot and slot.btn.template == "ContainerFrameItemButtonTemplate", "an item row has a bag-slot button")
    check(
        slot and slot:GetID() == item.rec.e.bag and slot.btn:GetID() == item.rec.e.slot,
        "the button points at the row's bag and slot"
    )
    check(slot and slot.btn:IsShown(), "the button is shown")
    check(header and not header.slot:IsShown(), "a group row hides its button")
    inCombat = true
    B.rows = {}
    B.drawList()
    local late = B.rows[1]
    check(late and late.slot == false, "a row made in combat has no button yet")
    inCombat = false
    fire("PLAYER_REGEN_ENABLED")
    check(late and late.slot, "the button comes when combat ends")
    ns.toggleBags()
end

do
    ns.toggleBags()
    local B = ns.bags
    local r
    for _, x in ipairs(B.rows) do
        if x:IsShown() and x.slot and x.rec and x.rec.e and x.rec.e.itemID == 1 then
            r = x
        end
    end
    local inv = { ["0:1"] = 20 }
    local info, freeSlots, numFree =
        C_Container.GetContainerItemInfo, C_Container.GetContainerFreeSlots, C_Container.GetContainerNumFreeSlots
    local split, pick = C_Container.SplitContainerItem, C_Container.PickupContainerItem
    local held
    C_Container.GetContainerItemInfo = function(bag, slot)
        local c = inv[bag .. ":" .. slot]
        return c and { itemID = 1, stackCount = c, isLocked = false } or nil
    end
    C_Container.GetContainerFreeSlots = function(bag)
        if bag ~= 1 then
            return {}
        end
        local out = {}
        for s2 = 1, 4 do
            if not inv["1:" .. s2] then
                out[#out + 1] = s2
            end
        end
        return out
    end
    C_Container.GetContainerNumFreeSlots = function(bag)
        return #C_Container.GetContainerFreeSlots(bag), 0
    end
    C_Container.SplitContainerItem = function(bag, slot, n)
        inv[bag .. ":" .. slot] = inv[bag .. ":" .. slot] - n
        held = n
    end
    C_Container.PickupContainerItem = function(bag, slot)
        if held then
            inv[bag .. ":" .. slot] = held
            held = nil
        end
    end
    C_Item.GetItemMaxStackSizeByID = function()
        return 20
    end
    local ssfShown = true
    StackSplitFrame = {
        owner = r.slot.btn,
        maxStack = 20,
        IsShown = function()
            return ssfShown
        end,
        Hide = function()
            ssfShown = false
        end,
    }
    r.slot.btn:GetScript("PostClick")(r.slot.btn)
    check(not ssfShown, "the game's split popup gives way")
    local d = B.splitBox
    check(d and d:IsShown() and d.max == 19, "the Split box opens, up to all but one")
    d.eb:SetText("18")
    d.eb.up:GetScript("OnClick")(d.eb.up)
    d.eb.up:GetScript("OnClick")(d.eb.up)
    check(d.eb:GetText() == "19", "its up button stops at all but one")
    d.eb.down:GetScript("OnClick")(d.eb.down)
    d.eb:GetScript("OnMouseWheel")(d.eb, -1)
    check(d.eb:GetText() == "17", "its down button and the wheel step it down")
    d.eb:SetText("5")
    d.split:GetScript("OnClick")(d.split)
    check(inv["0:1"] == 15 and inv["1:1"] == 5, "Split puts 5 in an empty slot")
    check(B.openStacks and B.openStacks[ns.BagLogic.stackKey(r.rec.e)], "and the item's stacks are listed under it")
    ssfShown = true
    r.slot.btn:GetScript("PostClick")(r.slot.btn)
    d.eb:SetText("4")
    d.auto:GetScript("OnClick")(d.auto)
    check(inv["0:1"] == 3 and inv["1:2"] == 4 and inv["1:4"] == 4, "Auto Split repeats until 4 or less is left")
    ns.toggleBags()
    C_Container.GetContainerItemInfo, C_Container.GetContainerFreeSlots, C_Container.GetContainerNumFreeSlots =
        info, freeSlots, numFree
    C_Container.SplitContainerItem, C_Container.PickupContainerItem = split, pick
    StackSplitFrame = nil
end

do
    ns.toggleBags()
    local B = ns.bags
    GetCursorInfo = function()
        return "item", 999
    end
    lockedGear[1] = true
    ns.updateDrop()
    check(ns.dropSlot() == 1, "the held item came from the head slot")
    local headRow, other
    for _, r in ipairs(B.rows) do
        if r:IsShown() and r.rec and r.rec.e then
            if r.rec.e.itemID == 1 then
                headRow = r
            else
                other = other or r
            end
        end
    end
    check(headRow and rawget(headRow.icon, "alpha") > 0.35, "a helm stays lit")
    check(other and (rawget(other.icon, "alpha") or 1) < 1, "the rest dim")
    check(B.dropWin and B.dropWin:IsShown(), "a Drop here window shows")
    local placed
    local freeSlots, numFree, pick =
        C_Container.GetContainerFreeSlots, C_Container.GetContainerNumFreeSlots, C_Container.PickupContainerItem
    C_Container.GetContainerFreeSlots = function(bag)
        return bag == 2 and { 4 } or {}
    end
    C_Container.GetContainerNumFreeSlots = function(bag)
        return bag == 2 and 1 or 0, 0
    end
    C_Container.PickupContainerItem = function(bag, slot)
        placed = bag .. ":" .. slot
    end
    B.dropWin:GetScript("OnClick")(B.dropWin)
    check(placed == "2:4", "a click there puts it in the first free slot")
    C_Container.GetContainerFreeSlots, C_Container.GetContainerNumFreeSlots, C_Container.PickupContainerItem =
        freeSlots, numFree, pick
    lockedGear[1] = nil
    GetCursorInfo = function()
        return nil
    end
    ns.updateDrop()
    check(ns.dropSlot() == nil, "letting go ends the dim")
    check(not B.dropWin:IsShown(), "and the window")
    GetCursorInfo = function()
        return "item", 1
    end
    local info = C_Container.GetContainerItemInfo
    C_Container.GetContainerItemInfo = function(bag, slot)
        local i = info(bag, slot)
        if i and i.itemID == 1 then
            i.isLocked = true
        end
        return i
    end
    ns.updateDrop()
    check(not B.dropWin:IsShown(), "an item picked up from the bags gets no window")
    C_Container.GetContainerItemInfo = info
    GetCursorInfo = function()
        return nil
    end
    ns.updateDrop()
    ns.toggleBags()
end

do
    ns.toggleBags()
    local B = ns.bags
    local d = ns.db()
    local r
    for _, x in ipairs(B.rows) do
        if x:IsShown() and x.slot and x.rec and x.rec.e then
            r = r or x
        end
    end
    local id = r.rec.e.itemID
    d.ignore[id] = { by = "test" }
    local de = CreateFrame("Button", "FojjiCoreQuickDisenchant", UIParent, "SecureActionButtonTemplate")
    function de:GetPoint()
        return "TOPLEFT", self.anchor
    end
    ns.guardQuickDE()
    local function place(owner)
        de.anchor = owner
        hooked.SetAllPoints(de, owner)
        de:Show()
    end
    place(r.slot.btn)
    check(not de:IsShown(), "no Alt+click disenchant over a protected item")
    d.ignore[id] = nil
    place(r.slot.btn)
    check(de:IsShown(), "an unprotected item keeps it")
    _G.FojjiCoreQuickDisenchant = nil
    ns.toggleBags()
end

do
    ns.toggleBags()
    local B = ns.bags
    local vend
    for _, b in ipairs(B.headButtons) do
        if b.key == "vendor" then
            vend = b
        end
    end
    local acts
    for _, b in ipairs(B.headButtons) do
        if b.key == "actions" then
            acts = b
        end
    end
    check(
        type(rawget(vend, "grip")) == "table" and rawget(acts, "grip") == nil,
        "value columns have a grip, Actions none"
    )
    local g = vend.grip
    local cx = 500
    local gcp = GetCursorPosition
    GetCursorPosition = function()
        return cx, 400
    end
    g:GetScript("OnMouseDown")(g)
    cx = 460
    g:GetScript("OnUpdate")(g)
    g:GetScript("OnMouseUp")(g)
    check(ns.db().bags.colWidths.vendor == 136, "dragging left 40 px widens Vendor to 136")
    cx = 100
    g:GetScript("OnMouseDown")(g)
    cx = -900
    g:GetScript("OnUpdate")(g)
    g:GetScript("OnMouseUp")(g)
    check(ns.db().bags.colWidths.vendor == 240, "and no wider than 240")
    g:GetScript("OnDoubleClick")(g)
    check(ns.db().bags.colWidths.vendor == nil, "a double-click puts it back")
    local vendorCol, countCol = { "vendor", "Vendor", 96 }, { "count", "#", 50 }
    ns.db().bags.colWidths.count = 30
    B.fitColumns(3000)
    check(
        B.colW(vendorCol) == 96 and B.colW(countCol) == 60,
        "a wide list keeps its widths, and # keeps room for its stacks line"
    )
    B.fitColumns(900)
    local v = B.colW(vendorCol)
    check(v < 96 and v >= 64, "a narrow list shrinks the value columns before the names")
    B.fitColumns(300)
    check(B.colW(vendorCol) == 64 and B.colW(countCol) == 60, "and no narrower than their text")
    B.fitColumns(3000)
    ns.db().bags.colWidths.count = nil
    GetCursorPosition = gcp
    ns.toggleBags()
end

do
    ns.toggleBags()
    local B = ns.bags
    local r
    for _, x in ipairs(B.rows) do
        if x:IsShown() and x.rec and x.rec.kind == "item" then
            r = r or x
        end
    end
    local e = r.rec.e
    local cd = r.icon.cd
    rawset(cd, "SetCooldown", function(self, _, dur)
        self.dur = dur
    end)
    rawset(cd, "Clear", function(self)
        self.dur = nil
    end)
    local dur = 300
    C_Container.GetContainerItemCooldown = function(bag, slot)
        if bag == e.bag and slot == e.slot then
            return 100, dur, 1
        end
        return 0, 0, 1
    end
    fire("BAG_UPDATE_COOLDOWN")
    check(rawget(cd, "dur") == 300, "an item on cooldown shows the swirl")
    dur = 1.5
    fire("BAG_UPDATE_COOLDOWN")
    check(rawget(cd, "dur") == nil, "the global cooldown leaves it alone")
    C_Container.GetContainerItemCooldown = nil
    ns.toggleBags()
end

do
    C_TooltipInfo = {
        GetBagItem = function(bag, slot)
            if bag == 0 and slot == 5 then
                return {
                    lines = {
                        { leftText = "Smoldering Rune" },
                        { leftText = "Requires Level 40", leftColor = { r = 1, g = 0.13, b = 0.13 } },
                    },
                }
            end
            return { lines = { { leftText = "x" } } }
        end,
    }
    ns.refresh()
    ns.toggleBags()
    local rune, other
    for _, x in ipairs(ns.bags.rows) do
        local e = x:IsShown() and x.rec and x.rec.kind == "item" and x.rec.e
        if e and e.itemID == 5 then
            rune = x
        elseif e and not other then
            other = x
        end
    end
    local vc = rune and rawget(rune.icon.tex, "vc")
    check(vc and vc[1] == 1 and vc[2] < 0.2, "an unusable item's icon is red")
    local ov = other and rawget(other.icon.tex, "vc")
    check(ov and ov[2] == 1, "a usable item's icon is not tinted")
    ns.toggleBags()
    C_TooltipInfo = {
        GetHyperlink = function(link)
            return {
                lines = {
                    { leftText = link },
                    {
                        leftText = link == "locked" and "Requires Level 40" or "Use: x",
                        leftColor = link == "locked" and { r = 1, g = 0.13, b = 0.13 } or { r = 0, g = 1, b = 0 },
                    },
                },
            }
        end,
    }
    check(ns.cannotUseLink("locked") and not ns.cannotUseLink("fine"), "a saved copy's item is checked from its link")
    C_TooltipInfo = nil
    ns.refresh()
end

do
    ns.toggleBags()
    local B = ns.bags
    local d = ns.db()
    local r
    for _, x in ipairs(B.rows) do
        if x:IsShown() and x.slot and x.rec and x.rec.e then
            r = r or x
        end
    end
    local id = r.rec.e.itemID
    d.ignore[id] = { by = "test" }
    ns.updateBags()
    check(not (r.guard and r.guard:IsShown()), "away from a vendor its clicks are its own")
    MerchantFrame:Show()
    ns.merchantOpen = true
    ns.updateBags()
    check(r.guard and r.guard:IsShown(), "at a vendor a guard takes its clicks")
    local said, chat
    local p = print
    print = function(m)
        chat = m
    end
    UIErrorsFrame = {
        AddMessage = function(_, m)
            said = m
        end,
    }
    r.guard:GetScript("OnClick")(r.guard, "LeftButton")
    check(said == "Protected" and chat == nil, "and a left-click says Protected at the top of the screen, not in chat")
    UIErrorsFrame = nil
    r.guard:GetScript("OnClick")(r.guard, "RightButton")
    print = p
    check(ns.protectConfirm and ns.protectConfirm:IsShown(), "a right-click asks before selling it")
    local realSell0 = ns.sellItem
    local sold0
    ns.sellItem = function(e)
        sold0 = e
    end
    ns.protectConfirm.yes:GetScript("OnClick")(ns.protectConfirm.yes)
    check(sold0 and sold0.itemID == id, "Yes sells it")
    check(d.ignore[id] ~= nil and d.override[id] == "vendor", "keeping its protection, passed through this once")
    ns.sellItem = realSell0
    d.override[id] = nil
    d.ignore[id] = nil
    local held = r.rec.e.count or 1
    d.keep[id] = held
    ns.updateBags()
    check(r.guard:IsShown(), "a partly protected item is guarded at a vendor too")
    local realSell = ns.sellItem
    local sold
    ns.sellItem = function(e)
        sold = e
    end
    print = function() end
    r.guard:GetScript("OnClick")(r.guard, "RightButton")
    check(not sold and ns.protectConfirm:IsShown(), "holding no more than its amount, a right-click asks first")
    ns.protectConfirm:Hide()
    d.keep[id] = held - 1
    local cursor
    ShowContainerSellCursor = function(bag, slot)
        cursor = bag .. ":" .. slot
    end
    r.guard:GetScript("OnEnter")(r.guard)
    check(cursor == nil, "and keeps the hand cursor")
    if held > 1 then
        ns.updateBags()
        r.guard:GetScript("OnClick")(r.guard, "RightButton")
        check(sold and sold.itemID == id, "above its amount, a right-click sells only the rest")
        r.guard:GetScript("OnEnter")(r.guard)
        check(cursor ~= nil, "and shows the sell cursor")
    end
    ShowContainerSellCursor = nil
    print = p
    ns.sellItem = realSell
    d.keep[id] = nil
    MerchantFrame:Hide()
    ns.merchantOpen = false
    ns.updateBags()
    check(not r.guard:IsShown(), "unprotected: no guard")
    ns.toggleBags()
end

do
    ns.toggleBags()
    local B = ns.bags
    local d = ns.db()
    SendMailFrame = SendMailFrame or Frame.new()
    SendMailFrame:Hide()
    fire("MAIL_SHOW")
    B.state().area = "gfas:mail"
    ns.updateBags()
    local r
    for _, x in ipairs(B.rows) do
        if x:IsShown() and x.slot and x.rec and x.rec.e then
            r = r or x
        end
    end
    local id = r.rec.e.itemID
    d.ignore[id] = { by = "test" }
    ns.updateBags()
    check(not (r.guard and r.guard:IsShown()), "on the Inbox tab nothing is guarded")
    SendMailFrame:Show()
    check(r.guard and r.guard:IsShown(), "opening the Send tab puts the guards on at once")
    local realAttach, put = ns.attachToMail, nil
    ns.attachToMail = function(row, n)
        put = { id = row.itemID, n = n }
    end
    r.guard:GetScript("OnClick")(r.guard, "RightButton")
    check(
        not put and ns.protectConfirm:IsShown() and ns.protectConfirm.text:GetText():find("Mail the protected", 1, true),
        "a right-click asks before mailing it"
    )
    ns.protectConfirm.yes:GetScript("OnClick")(ns.protectConfirm.yes)
    local held = r.rec.e.count or 1
    check(put and put.id == id and put.n == held and d.ignore[id] ~= nil, "Yes attaches it and it stays protected")
    d.ignore[id] = nil
    if held > 1 then
        d.keep[id] = held - 1
        ns.updateBags()
        put = nil
        r.guard:GetScript("OnClick")(r.guard, "RightButton")
        check(
            put and put.n == 1 and not ns.protectConfirm:IsShown(),
            "above its amount only the rest goes in, with no box"
        )
        r.rec.e.count = held + 5
        put = nil
        r.guard:GetScript("OnClick")(r.guard, "RightButton")
        check(put and put.n == 1, "the amount above protection is counted in the bags at the click")
        r.rec.e.count = held
        d.keep[id] = held
        ns.updateBags()
        put = nil
        r.guard:GetScript("OnClick")(r.guard, "RightButton")
        check(not put and ns.protectConfirm:IsShown(), "with nothing spare it asks instead of holding it back")
        ns.protectConfirm:Hide()
        d.keep[id] = nil
    end
    ns.attachToMail = realAttach
    d.ignore[id] = true
    local heldFor, sounds = nil, 0
    UIErrorsFrame = {
        AddMessage = function(_, msg, _, _, _, _, hold)
            errorLine, heldFor = msg, hold
        end,
    }
    SOUNDKIT, PlaySound =
        { IG_QUEST_FAILED = 847 }, function(kit)
            if kit == 847 then
                sounds = sounds + 1
            end
        end
    errorLine = nil
    ns.attachToMail(ns.stackedRow(r.rec.e), 1)
    check(errorLine == "Protected in Going for a Song.", "a mail hold says why in the red error line")
    check(heldFor == 4 and sounds == 1, "an alert stays up 4 s and plays the error sound")
    ns.alert("again")
    check(sounds == 1, "but not a second sound in the same moment")
    SOUNDKIT, PlaySound = nil, nil
    d.ignore[id] = nil
    SendMailFrame:Hide()
    check(not r.guard:IsShown(), "closing the Send tab takes the guards off")
    fire("MAIL_CLOSED")
    ns.toggleBags()
end

do
    local api = Songbook.API
    local realCat = api.GetItemCategory
    api.GetItemCategory = function(item)
        local key, name = realCat(item)
        if key == "junk" then
            return "miscellaneous", "Miscellaneous"
        end
        return key, name
    end
    catListeners[1]()
    ns.toggleBags()
    ns.updateBags()
    local B = ns.bags
    local function side()
        local out = {}
        B.sideOffset = 0
        for _ = 1, 30 do
            B.drawSide()
            for _, b in ipairs(B.sideButtons) do
                if b:IsShown() and rawget(b, "key") then
                    out[rawget(b, "key")] = true
                end
            end
            B.sideOffset = (B.sideOffset or 0) + 1
        end
        return out
    end
    local function button(key)
        B.sideOffset = 0
        for _ = 1, 30 do
            B.drawSide()
            for _, b in ipairs(B.sideButtons) do
                if b:IsShown() and rawget(b, "key") == key then
                    return b
                end
            end
            B.sideOffset = (B.sideOffset or 0) + 1
        end
    end
    local shownNow = side()
    check(
        not shownNow.junk and not shownNow["custom:1"] and not shownNow["gfas:reset"],
        "empty categories hide while nothing is held"
    )
    local filed, cleared
    local realCursor, realClear = GetCursorInfo, ClearCursor
    api.SetItemCategory = function(item, key)
        filed = item .. ">" .. key
        return true
    end
    GetCursorInfo = function()
        return "item", 42, "[Rag]"
    end
    ClearCursor = function()
        cleared = true
    end
    B.drawSide()
    shownNow = side()
    check(
        shownNow.junk and shownNow["custom:1"] and shownNow["gfas:reset"],
        "holding an item shows them all, with Reset Category"
    )
    local junkBtn = button("junk")
    local p0 = print
    local chat, top, sounds = 0, nil, 0
    print = function()
        chat = chat + 1
    end
    UIErrorsFrame = {
        AddMessage = function(_, msg)
            top = msg
        end,
    }
    SOUNDKIT, PlaySound = { IG_QUEST_FAILED = 847 }, function()
        sounds = sounds + 1
    end
    junkBtn:GetScript("OnReceiveDrag")(junkBtn)
    check(filed == "42>junk" and cleared, "dropping an item on a category files it there in Songbook")
    check(
        top == "Moved [Rag] to Junk." and chat == 0 and sounds == 0,
        "a notice at the top says where it went, with no chat line or sound"
    )
    UIErrorsFrame, SOUNDKIT, PlaySound = nil, nil, nil
    local misc = button("miscellaneous")
    local unpinned
    api.RemoveItemCategory = function(item)
        unpinned = item
    end
    filed = nil
    check(misc, "Miscellaneous is in the sidebar")
    if misc then
        misc:GetScript("OnReceiveDrag")(misc)
    end
    check(unpinned == 42 and filed == nil, "a drop on Miscellaneous hands the item back to Songbook's rules")
    unpinned = nil
    local reset = button("gfas:reset")
    reset:GetScript("OnReceiveDrag")(reset)
    check(unpinned == 42 and filed == nil, "and so does a drop on Reset Category")
    api.RemoveItemCategory = nil
    print = p0
    GetCursorInfo, ClearCursor, api.SetItemCategory = realCursor, realClear, nil
    ns.toggleBags()
    api.GetItemCategory = realCat
    catListeners[1]()
end

do
    local B = ns.bags
    check(B.hearthBtn == nil, "no Hearthstone button is built for a character without one")
    C_Item.GetItemCount = function(id)
        return id == 6948 and 1 or 0
    end
    fire("BAG_UPDATE_DELAYED")
    check(B.hearthBtn ~= nil, "it is built once a Hearthstone is in the bags")
    local pinned = true
    B.hearthBtn.SetAllPoints = function()
        pinned = true
    end
    B.hearthBtn.ClearAllPoints = function()
        pinned = false
    end
    ns.toggleBags()
    ns.syncHearth()
    check(B.hearthBtn and B.hearthBtn:IsShown(), "the Hearthstone button shows with the window")
    fire("PLAYER_REGEN_DISABLED")
    check(not B.hearthBtn:IsShown(), "and hides as combat starts")
    check(not pinned, "and lets go of the top bar, so the window can open in combat")
    check(B.hearthGhost:IsShown(), "a dimmed stand-in shows in its spot during combat")
    fire("PLAYER_REGEN_ENABLED")
    check(B.hearthBtn:IsShown(), "and comes back after")
    check(pinned, "pinned back to its spot")
    check(not B.hearthGhost:IsShown(), "and the stand-in goes away")
    ns.toggleBags()
    ns.syncHearth()
    check(not B.hearthBtn:IsShown(), "closing the window hides it")
    C_Item.GetItemCount = nil
end

do
    ns.toggleBags()
    local B = ns.bags
    local function shown()
        return B.sideCount
    end
    local parent
    for _, b in ipairs(B.sideButtons) do
        if b:IsShown() and b.fold:IsShown() then
            parent = parent or b
        end
    end
    if parent then
        local before = shown()
        parent.fold:GetScript("OnClick")(parent.fold)
        check(shown() < before, "folding a parent hides its sub-categories")
        parent.fold:GetScript("OnClick")(parent.fold)
        check(shown() == before, "and opening it shows them again")
    else
        check(false, "a sidebar parent has a fold arrow")
    end
    ns.toggleBags()
end

do
    local savedEnum, slots, free = Enum, C_Container.GetContainerNumSlots, C_Container.GetContainerNumFreeSlots
    C_Container.GetContainerNumFreeSlots = function(bag)
        if bag == 6 then
            return 2, 0
        end
        return free(bag)
    end

    bagItems[6] = {
        { itemID = 11, name = "Wool Cloth", quality = 1, count = 20, price = 33 },
        { itemID = 12, name = "Iron Ore", quality = 1, count = 10, price = 25 },
    }
    C_Container.GetContainerNumSlots = function(bag)
        if bag == 6 then
            return 4
        end
        return slots(bag)
    end
    fire("BANKFRAME_OPENED")
    local K = ns.bank
    check(K.frame and K.frame:IsShown(), "the bank opens its own window")
    check(ns.bags.frame:IsShown(), "and the bags with it")
    local items = 0
    for _, r in ipairs(K.rows or {}) do
        if r:IsShown() and r.rec and r.rec.kind == "item" then
            items = items + 1
        end
    end
    check(items == 2, "listing the bank's items")
    check(K.rows[1] and #K.rows[1].acts == 0, "with no action buttons")
    check(
        K.titleText:GetText():find("Bank", 1, true) and not K.freeText and slotText(K) == "bank=2 / 4 used",
        "its slots are in the footer, not the title"
    )
    local cell = K.slotBar.cells[1]
    tipLines = {}
    cell:GetScript("OnEnter")(cell)
    check(
        tipLines[1] == "Bank Slots" and tipLines[2] and tipLines[2]:find("^Slots used in your bank"),
        "the bank slot count has a tooltip with a header and a description"
    )
    check(K.bagBtn and not K.bagBar:IsShown(), "the bank has a Bags icon")
    K.bagBtn:GetScript("OnClick")(K.bagBtn)
    local slotsShown = 0
    for _, b in ipairs(K.bagBar.slots) do
        if b:IsShown() then
            slotsShown = slotsShown + 1
        end
    end
    check(K.bagBar:IsShown() and slotsShown == 3, "showing the bank's bag slots")
    GetCursorInfo = function()
        return "item", 999
    end
    ns.updateDrop()
    check(K.dropWin and K.dropWin:IsShown(), "holding an item shows the bank's Drop here")
    local placed
    local freeSlots, pick = C_Container.GetContainerFreeSlots, C_Container.PickupContainerItem
    C_Container.GetContainerFreeSlots = function(bag)
        return bag == 6 and { 3 } or {}
    end
    C_Container.PickupContainerItem = function(bag, slot)
        placed = bag .. ":" .. slot
    end
    K.dropWin:GetScript("OnClick")(K.dropWin)
    check(placed == "6:3", "a click there puts it in the first free bank slot")
    C_Container.GetContainerFreeSlots, C_Container.PickupContainerItem = freeSlots, pick
    GetCursorInfo = function()
        return "item", 11
    end
    local info = C_Container.GetContainerItemInfo
    C_Container.GetContainerItemInfo = function(bag, slot)
        local i = info(bag, slot)
        if i and i.itemID == 11 then
            i.isLocked = true
        end
        return i
    end
    ns.updateDrop()
    check(not K.dropWin:IsShown(), "an item picked up from the bank gets no bank box")
    C_Container.GetContainerItemInfo = info
    GetCursorInfo = function()
        return nil
    end
    ns.updateDrop()
    fire("BANKFRAME_CLOSED")
    check(not K.frame:IsShown(), "it closes with the bank")
    check(not ns.bags.frame:IsShown(), "and so do the bags it opened")
    bagItems[6] = nil
    Enum, C_Container.GetContainerNumSlots, C_Container.GetContainerNumFreeSlots = savedEnum, slots, free

    do
        local B = ns.bags
        if not B.frame:IsShown() then
            ns.toggleBags()
        end
        B.update()
        B.state().area = "gfas:cheapest"
        B.update()
        local p = B.makeRoomPanel
        local shown, set = 0, false
        for _, r in ipairs(p and p.rows or {}) do
            if r:IsShown() then
                shown = shown + 1
                if r.e.itemID == 2 then
                    set = true
                end
            end
        end
        check(p and p:IsShown() and shown > 0, "Cheapest lists the stacks to destroy first over the item list")
        check(not set, "leaving out gear in an equipment set")
        local feral = bagItems[0][2].set
        bagItems[0][2].set = nil
        B.update()
        local boundRow
        for _, r in ipairs(p.rows) do
            if r:IsShown() and r.e and r.e.itemID == 2 then
                boundRow = r
            end
        end
        check(
            boundRow and boundRow.name:GetText():find("Soulbound", 1, true),
            "soulbound gear out of a set is listed, marked Soulbound"
        )
        bagItems[0][2].set = feral
        B.update()
        local first = p.rows[1]
        local tip = {}
        local add = GameTooltip.AddLine
        GameTooltip.AddLine = function(_, line)
            tip[#tip + 1] = line
        end
        first:GetScript("OnEnter")(first)
        GameTooltip.AddLine = add
        check(table.concat(tip, "\n"):find("Worth: ", 1, true), "pointing at a row shows how its Worth is worked out")
        local id = first.e.itemID
        first.act:GetScript("OnClick")(first.act)
        local still = false
        for _, r in ipairs(p.rows) do
            if r:IsShown() and r.e and r.e.itemID == id then
                still = true
            end
        end
        check(
            not still and ns.db().makeRoomIgnore[id] and ns.db().ignore[id] == nil,
            "Ignore hides it here without protecting it"
        )
        p.ignoredBtn:GetScript("OnClick")(p.ignoredBtn)
        check(p.rows[1]:IsShown() and p.rows[1].ignored and p.rows[1].ignored.id == id, "Ignored lists it")
        p.rows[1].act:GetScript("OnClick")(p.rows[1].act)
        check(ns.db().makeRoomIgnore[id] == nil, "and Unignore brings it back")
        p.backBtn:GetScript("OnClick")(p.backBtn)
        B.scrollMakeRoom(50)
        check((B.makeRoomOffset or 0) >= 0, "scrolling past the end stops at the last row")
        B.state().area = nil
        B.update()
        check(not p:IsShown(), "and leaving the view puts the list away")
    end
    do
        local before = GoingForASongDebug.bagToggles()
        local wasShown = ns.bags.frame:IsShown()
        ns.toggleBags()
        local after = GoingForASongDebug.bagToggles()
        check(
            after.count == before.count + 1
                and after.lastResult == (wasShown and "hidden" or "shown")
                and after.lastInCombat == false,
            "the debug global counts each bag toggle and what it did"
        )
        after.count = 99
        check(
            GoingForASongDebug.bagToggles().count == before.count + 1,
            "and hands out a copy, so checks cannot change it"
        )
        ns.toggleBags()
        local lines = GoingForASongDebug.worthOf(0, 1)
        check(lines and lines[#lines]:find("^Worth: "), "the debug global explains one slot's Worth")
        check(GoingForASongDebug.worthOf("0", 1) == nil, "and returns nil for anything but bag and slot numbers")
    end
    check(rawget(ns.bags.topDivider, "line"), "the top bar divider is a frame, not a texture")
    check(
        not ns.bags.freeText
            and slotText(ns.bags):find("^bags=%d+ free")
            and ns.bags.slotBar:GetParent() == ns.bags.footFrame,
        "Inventory's free slots are in its footer with a bag icon, not in the title bar"
    )
    check(
        rawget(ns.bags.slotBar.cells[1].icon, "texture") == "Interface\\Icons\\INV_Misc_Bag_07",
        "the bag slot count shows a bag"
    )
    _G.Syndicator = {
        API = {
            GetAllCharacters = function()
                return { "Me-Realm" }
            end,
            GetByCharacterFullName = function()
                return {
                    details = {},
                    money = 0,
                    bags = {},
                    bankTabs = {
                        {
                            slots = {
                                { itemID = 11, itemCount = 20, itemLink = "item:11" },
                                { itemID = 12, itemCount = 10, itemLink = "item:12" },
                                {},
                                {},
                            },
                        },
                    },
                }
            end,
            GetCurrentCharacter = function()
                return "Me-Realm"
            end,
        },
    }
    ns.setBagsShown(true)
    ns.bank.toggle()
    check(K.frame:IsShown() and K.offline, "away from the banker it opens the bank as Syndicator last saw it")
    items = 0
    for _, r in ipairs(K.rows or {}) do
        if r:IsShown() and r.rec and r.rec.kind == "item" then
            items = items + 1
        end
    end
    check(items == 2, "listing what the bank held")
    check(
        slotText(K) == "bank=2 / 4 used"
            and K.visit:GetText() == ""
            and ns.visitText(nil, "bank") == "Last visit: unknown",
        "with its slots; the visit time is in the Away banner only, not the footer too"
    )
    check(K.money:GetText() == "", "the bank footer leaves the gold to the bag window")
    check(rawget(K.sortBtn, "alpha") == 0.45, "with Sort greyed")
    local slotShown = false
    for _, r in ipairs(K.rows or {}) do
        if r:IsShown() and r.slot and r.slot:IsShown() then
            slotShown = true
        end
    end
    check(not slotShown, "and no slots to click")
    GetCursorInfo = function()
        return "item", 999
    end
    ns.updateDrop()
    check(not (K.dropWin and K.dropWin:IsShown()), "and no bank Drop here")
    GetCursorInfo = function()
        return nil
    end
    ns.updateDrop()
    ns.bank.toggle()
    check(not K.frame:IsShown(), "a second toggle closes it again")
    ns.setBagsShown(false)
    _G.Syndicator = nil
end

do
    local alt = {
        details = { character = "Altie", className = "MAGE" },
        money = 123456,
        bags = { { { itemID = 11, itemCount = 5, itemLink = "item:11", quality = 1 }, {}, {} } },
        bankTabs = {},
        bank = {},
    }
    _G.Syndicator = {
        API = {
            GetAllCharacters = function()
                return { "Me-Realm", "Altie-Realm" }
            end,
            GetByCharacterFullName = function(k)
                return k == "Altie-Realm" and alt or { details = {}, bags = {} }
            end,
            GetCurrentCharacter = function()
                return "Me-Realm"
            end,
        },
    }
    local B = ns.bags
    ns.setBagsShown(true)
    local list = ns.otherCharacters("bags")
    check(#list == 1 and list[1].key == "Altie-Realm", "Syndicator's other characters are listed")
    check(B.switchBtn, "the bags window has a Switch character icon")
    B.switchBtn:GetScript("OnClick")(B.switchBtn)
    B.viewing = "Altie-Realm"
    B.update()
    local items, acts, slots = 0, 0, 0
    for _, r in ipairs(B.rows or {}) do
        if r:IsShown() and r.rec and r.rec.kind == "item" then
            items = items + 1
            for _, a in ipairs(r.acts) do
                if a:IsShown() then
                    acts = acts + 1
                end
            end
            if r.slot and r.slot:IsShown() then
                slots = slots + 1
            end
        end
    end
    check(items == 1 and acts > 0 and slots == 0, "an alt's bags list its items with their buttons greyed")
    check(
        B.titleText:GetText():find("Altie", 1, true) and slotText(B) == "bags=2 free",
        "titled with the alt's name, free slots in the footer"
    )
    check(rawget(B.sortBtn, "alpha") == 0.45, "Sort greys while looking at an alt")
    check(B.money:GetText() == ns.Logic.money(123456), "the footer shows the alt's gold")
    ns.setBagsShown(false)
    ns.setBagsShown(true)
    check(
        B.viewing == nil and rawget(B.sortBtn, "alpha") == 1 and not B.offline,
        "closing and opening again shows your own bags"
    )
    ns.setBagsShown(false)
    _G.Syndicator = nil
end

do
    local gslots = { [1] = { [1] = { id = 1, count = 20 }, [5] = { id = 4, count = 1 } } }
    local stored, picked, popped
    GetNumGuildBankTabs = function()
        return 1
    end
    GetGuildBankTabInfo = function()
        return "Mats", 133784, true, true, 20, 12
    end
    GetGuildBankItemLink = function(t, s)
        local it = gslots[t] and gslots[t][s]
        return it and ("item:" .. it.id) or nil
    end
    GetGuildBankItemInfo = function(t, s)
        local it = gslots[t] and gslots[t][s]
        if it then
            return 100, it.count, false, false, 1
        end
    end
    GetGuildBankMoney = function()
        return 2401200
    end
    GetGuildBankWithdrawMoney = function()
        return 500000
    end
    CanWithdrawGuildBankMoney = function()
        return true
    end
    GetGuildInfo = function()
        return "Samurai Clan"
    end
    QueryGuildBankTab, QueryGuildBankLog, QueryGuildBankText = function() end, function() end, function() end
    GetCurrentGuildBankTab, SetCurrentGuildBankTab = function()
        return 1
    end, function() end
    PickupGuildBankItem = function(t, s)
        picked = t .. ":" .. s
    end
    AutoStoreGuildBankItem = function(t, s)
        stored = t .. ":" .. s
    end
    GetNumGuildBankMoneyTransactions = function()
        return 1
    end
    GetGuildBankMoneyTransaction = function()
        return "deposit", "Crawler", 10000, 0, 0, 1, 2
    end
    GetNumGuildBankTransactions = function()
        return 1
    end
    GetGuildBankTransaction = function()
        return "withdraw", "Crawler", "item:1", 5, 1, nil, 0, 0, 0, 3
    end
    GetGuildBankText = function()
        return "Mats only, please."
    end
    StaticPopupDialogs.GUILDBANK_DEPOSIT = {}
    local realShow = StaticPopup_Show
    StaticPopup_Show = function(which)
        popped = which
    end

    GuildBankFrame = Frame.new()
    GuildBankFrame:Show()
    fire("GUILDBANKFRAME_OPENED")
    local G = ns.guild
    check(
        G.frame and G.frame:IsShown() and ns.bags.frame:IsShown(),
        "the guild bank opens its own window, and the bags"
    )
    check(
        GuildBankFrame:IsShown() and rawget(GuildBankFrame, "alpha") == 0,
        "the game's guild bank stays shown, but invisible"
    )
    check(
        G.titleText:GetText() == "Samurai Clan's Bank" and G.freeText:GetText() == "2 / 98 Slots",
        "titled with the guild and its slots"
    )
    local items, row = 0, nil
    for _, r in ipairs(G.rows or {}) do
        if r:IsShown() and r.rec and r.rec.kind == "item" then
            items = items + 1
            row = row or r
        end
    end
    check(items == 2 and #row.acts == 0, "listing the guild's items with no action buttons")
    row:GetScript("OnClick")(row, "RightButton")
    check(stored and stored:match("^1:"), "a right-click takes the item to the bags")
    check(
        G.allowText:GetText():find("Daily Withdraw Allowance: 12 of 20 items left", 1, true),
        "the footer says what can still be withdrawn today"
    )
    check(G.money:GetText():find("Guild:", 1, true), "and shows the guild's gold")
    local realCash = GetGuildBankWithdrawMoney
    GetGuildBankWithdrawMoney = function()
        return 18446744073709551615
    end
    G.drawFoot()
    check(
        G.allowText:GetText():find("No Limit on money", 1, true),
        "the guild master's unlimited withdraw reads as no limit"
    )
    GetGuildBankWithdrawMoney = realCash
    G.depositMoneyBtn:GetScript("OnClick")(G.depositMoneyBtn)
    check(popped == "GUILDBANK_DEPOSIT", "Deposit money opens the game's deposit box")
    G.tabBtn:GetScript("OnClick")(G.tabBtn)
    local shown = 0
    for _, b in ipairs(G.tabBar.slots) do
        if b:IsShown() then
            shown = shown + 1
        end
    end
    check(G.tabBar:IsShown() and shown == 6, "Tabs shows every tab, bought or not")
    ns.db().guild.area = "gfas:moneylog"
    G.update()
    check(G.data[1] and G.data[1].kind == "log" and G.data[1].gold == 10000, "the Money log lists deposits")
    ns.db().guild.area = "gfas:guildlog"
    G.update()
    check(G.data[1] and G.data[1].how == "Withdrawn by Crawler", "the Log lists who took what")
    ns.db().guild.area = "gfas:guildinfo"
    G.update()
    check(G.infoText:IsShown() and G.infoText:GetText() == "Mats only, please.", "Info shows the tab's text")
    check(not G.empty:IsShown() and not G.head:IsShown(), "Info says only its text: no Nothing here, no column headers")
    local sideNames = {}
    for _, b in ipairs(G.sideButtons) do
        if b:IsShown() then
            sideNames[#sideNames + 1] = rawget(b, "name") or "?"
        end
    end
    local order = table.concat(sideNames, ",")
    check(
        order:find("Log,Money Log,Info", 1, true)
            and order:find("Info", 1, true) < (order:find("Categories", 1, true) or math.huge),
        "the guild's Log, Money log and Info sit above Categories, not in it"
    )
    GetNumGuildBankTabs = function()
        return 0
    end
    ns.db().guild.area = nil
    G.update()
    check(
        G.empty:IsShown() and G.empty.head:GetText() == "No tabs bought yet" and not G.head:IsShown(),
        "a guild with no tabs says so once, with no column headers"
    )
    GetNumGuildBankTabs = function()
        return 1
    end
    ns.db().guild.area = nil
    G.update()
    GetCursorInfo = function()
        return "item", 999
    end
    ns.updateDrop()
    check(G.dropWin and G.dropWin:IsShown(), "holding an item shows the guild bank's Drop here")
    G.dropWin:GetScript("OnClick")(G.dropWin)
    check(picked == "1:2", "a click there puts it in the first free guild slot")
    GetCursorInfo = function()
        return nil
    end
    ns.updateDrop()
    G.frame:Hide()
    check(
        not ns.guildOpen and ns.bags.frame:IsShown(),
        "closing the window with its X ends the visit and leaves the bags open"
    )
    ns.setBagsShown(false)
    fire("GUILDBANKFRAME_OPENED")
    fire("GUILDBANKFRAME_CLOSED")
    check(
        not ns.guildOpen and not G.frame:IsShown() and not ns.bags.frame:IsShown(),
        "leaving the guild bank closes it, and the bags it opened"
    )
    gslots = {}
    IsInGuild = function()
        return true
    end
    local guilds = {
        ["Samurai Clan-Realm"] = {
            money = 2401200,
            details = { guild = "Samurai Clan", visited = true },
            bank = {
                {
                    slots = {
                        { itemID = 1, itemCount = 20, itemLink = "item:1" },
                        {},
                        {},
                        { itemID = 4, itemCount = 1, itemLink = "item:4" },
                    },
                },
            },
        },
        ["Other Clan-Realm"] = {
            money = 5000,
            details = { guild = "Other Clan", visited = true },
            bank = {
                {
                    slots = {
                        { itemID = 4, itemCount = 1, itemLink = "item:4" },
                        {},
                    },
                },
            },
        },
    }
    _G.Syndicator = {
        API = {
            GetAllCharacters = function()
                return {}
            end,
            GetByCharacterFullName = function()
                return nil
            end,
            GetAllGuilds = function()
                return { "Samurai Clan-Realm", "Other Clan-Realm" }
            end,
            GetByGuildFullName = function(k)
                return guilds[k]
            end,
            GetCurrentGuild = function()
                return "Samurai Clan-Realm"
            end,
        },
    }
    ns.noteVisit("guild")
    ns.setBagsShown(true)
    ns.guild.toggle()
    items = 0
    for _, r in ipairs(G.rows or {}) do
        if r:IsShown() and r.rec and r.rec.kind == "item" then
            items = items + 1
        end
    end
    check(
        G.frame:IsShown() and G.offline and items == 2,
        "away from the guild bank, it shows as Syndicator last saw it"
    )
    check(
        G.visit:GetText() == ""
            and ns.visitText(nil, "guild"):find("^Last visit: %a+ %d+, %d+:%d+$")
            and rawget(G.tabBtn, "alpha") == 0.45,
        "the last visit is said once, in the banner, with Tabs greyed"
    )
    check(
        G.money:GetText():find("Guild:", 1, true) and rawget(G.depositMoneyBtn, "alpha") == 0.45,
        "the saved gold shows, money buttons greyed"
    )
    local others = ns.otherCharacters("guild")
    check(
        #others == 1 and others[1].key == "Other Clan-Realm" and others[1].label == "Other Clan",
        "Switch character lists another guild bank by its guild's name"
    )
    check(G.switchBtn, "the guild bank window has Switch character")
    G.viewing = "Other Clan-Realm"
    G.update()
    items = 0
    for _, r in ipairs(G.rows or {}) do
        if r:IsShown() and r.rec and r.rec.kind == "item" then
            items = items + 1
        end
    end
    check(items == 1 and G.titleText:GetText() == "Other Clan's Bank", "showing that guild bank under its guild's name")
    check(G.money:GetText():find("Guild:", 1, true), "with that guild's gold")
    G.frame:Hide()
    check(G.viewing == nil, "closing goes back to your own guild bank")
    ns.setBagsShown(false)
    IsInGuild = nil
    _G.Syndicator = nil
    StaticPopup_Show = realShow
    GetNumGuildBankTabs = nil
end

do
    local d, B = ns.db(), ns.bags
    local Shop, V, R, A = ns.vendorShop, ns.VendorStock, ns.vendorReturns, ns.activity
    ns.setBagsShown(true)
    d.bags.area, d.bags.selected = nil, nil
    local goods = {
        { id = 201, name = "Sacred Candle", price = 1000, stack = 1, left = -1 },
        { id = 202, name = "Ice Cold Milk", price = 200, stack = 1, left = -1 },
        { id = 203, name = "Recipe: Smoked Bear Meat", price = 12500, stack = 1, left = 1 },
    }
    local merchant = goods
    local carried = { [201] = 6, [202] = 18 }
    local bought = {}
    local merchantWas = {
        C_MerchantFrame.GetItemInfo,
        GetMerchantItemID,
        GetMerchantNumItems,
        GetMerchantItemLink,
        BuyMerchantItem,
        C_Item.GetItemCount,
    }
    GetMerchantNumItems = function()
        return #merchant
    end
    GetMerchantItemID = function(i)
        return merchant[i] and merchant[i].id
    end
    GetMerchantItemLink = function(i)
        return "|Hitem:" .. merchant[i].id .. "|h[" .. merchant[i].name .. "]|h"
    end
    C_MerchantFrame.GetItemInfo = function(i)
        local g = merchant[i]
        return g and { name = g.name, texture = 100 + i, price = g.price, stackCount = g.stack, numAvailable = g.left }
    end
    BuyMerchantItem = function(i, n)
        bought[#bought + 1] = merchant[i].id .. "x" .. n
    end
    C_Item.GetItemCount = function(id)
        return carried[id] or 0
    end
    fire("MERCHANT_SHOW")
    ns.updateBags()
    check(
        d.bags.area == nil and A.state().view == "vendor" and A.state().sections.vendor == "Buy",
        "a merchant opens Activity on Vendor: Buy, leaving Inventory's view alone"
    )
    local F = "screen: Vendor, "
    local D3 = F .. "A vendor that sells nothing you have pinned and cannot repair | "
    check(not Shop.pins:IsShown() and not Shop.strip:IsShown(), D3 .. "no Pinned block and no repair strip")
    local data = Shop.list.data or {}
    check(#data == 3 and data[3].tag:find("1 left", 1, true), D3 .. "For sale lists every item, with stock left")
    check(data[1].buttons[1].icon == "pin", D3 .. "with a pin on every row")
    check(Shop.sale.count:GetText() == "3", D3 .. "and how many the vendor sells")
    do
        local _, seen = screenRules(D3 .. "rules")
        check(
            seen.screen.place == "Vendor" and seen.screen.tab == "Buy" and seen.screen.state == "forSale",
            D3 .. "readout says Vendor, Buy, for sale"
        )
    end
    check(
        #A.secTabs >= 2 and A.secTabs[1].name == "Buy" and A.secTabs[2].name == "Buyback",
        "Vendor's tabs are Buy and Buyback"
    )

    data[1].buttons[1].onClick(data[1])
    data[2].buttons[1].onClick(data[2])
    V.setKeep(201, 20)
    V.setKeep(202, 20)
    ns.updateBags()
    local D1 = F .. "Open a vendor: queued items and junk sell at once, and Buy shows | "
    local rows = Shop.pins.rows
    check(
        Shop.pins:IsShown() and rows[1]:IsShown() and rows[2]:IsShown() and not rows[3]:IsShown(),
        D1 .. "pinned items sit at the top"
    )
    check(
        rows[1].have:GetText() == "6" and rows[1].keep:GetText() == "20" and rows[1].buyBox:GetText() == "14",
        D1 .. "Have, Keep On Hand, and Buy filled with the gap"
    )
    check(rows[1].cost:GetText() == ns.Icons.coins(14000), D1 .. "with what it costs")
    check(
        Shop.pins.sum:GetText() == "2 to refill, " .. ns.Icons.coins(14400),
        D1 .. "the header says how many need it and the cost"
    )
    check(Shop.pins.refill.main, D1 .. "Refill is the main button")
    check(Shop.list.data[1].buttons[1].icon == "unpin", D1 .. "a pinned item's sale row offers Unpin")
    local realToRepair, realAge = ns.Logic.toRepair, ns.ahAge
    local gear
    for _, e in ipairs(ns.entries) do
        if not gear and (e.vendorUnit or 0) > 0 and not e.bound and d.ignore[e.itemID] == nil then
            gear = e
        end
    end
    ns.Logic.toRepair = function()
        gear.repair = 10
        return { gear }, {}
    end
    CanMerchantRepair = function()
        return true
    end
    ns.updateBags()
    check(
        Shop.strip:IsShown() and Shop.strip.text:GetText():find("1 auction item needs repair", 1, true),
        D1 .. "a repair strip shows damaged auction items"
    )
    local shown = #popups
    Shop.strip.repair:GetScript("OnClick")(Shop.strip.repair)
    check(
        popups[#popups] == "GOINGFORASONG_REPAIR" and #popups == shown + 1,
        D1 .. "its hammer asks once before paying"
    )
    Shop.strip:GetScript("OnClick")(Shop.strip)
    check(Shop.strip.items:GetText():find(gear.name, 1, true), D1 .. "the arrow unfolds the items")
    do
        local _, seen = screenRules(D1 .. "rules")
        check(
            seen.screen.state == "pinned" and seen.refill and seen.refillOnOpening and seen.repair,
            D1 .. "readout has Refill, the switch and the hammer"
        )
    end
    Shop.repairOpen = nil
    ns.Logic.toRepair, CanMerchantRepair = realToRepair, nil
    rows[2].buyBox:SetText("3")
    rows[2].buyBox:GetScript("OnTextChanged")(rows[2].buyBox, true)
    rows[2].cart:GetScript("OnClick")(rows[2].cart)
    check(bought[#bought] == "202x3", "the cart buys the Buy amount")
    V.setKeep(202, 0)
    ns.updateBags()
    check(rows[2].buyBox:GetText() == "1", "with Keep On Hand at 0, Buy starts at 1")
    V.setKeep(202, 20)
    Shop.pins.refill:GetScript("OnClick")(Shop.pins.refill)
    check(
        bought[#bought - 1] == "201x14" and bought[#bought] == "202x2",
        "Refill buys every pinned item up to Keep On Hand"
    )

    local D2 = F .. "With Refill On Opening switched on: the pinned items are already bought | "
    Shop.pins.auto:GetScript("OnClick")(Shop.pins.auto)
    check(d.opts.vendorRefillOnOpen and Shop.pins.auto.lit:IsShown(), D2 .. "the switch is lit when on")
    fire("MERCHANT_CLOSED")
    bought = {}
    d.opts.vendorRefillLimit = 2
    fire("MERCHANT_SHOW")
    ns.updateBags()
    check(
        #bought == 2 and Shop.pins.sum:GetText() == "refilled " .. ns.Icons.cost(14400),
        D2 .. "the refill happens by itself and the header shows what it spent"
    )
    do
        local _, seen = screenRules(D2 .. "rules")
        check(seen.screen.state == "refilled", D2 .. "readout says refilled")
    end
    fire("MERCHANT_CLOSED")
    bought = {}
    d.opts.vendorRefillLimit = 0
    fire("MERCHANT_SHOW")
    ns.updateBags()
    check(
        #bought == 0 and Shop.pins.sum:GetText():find("Refill skipped", 1, true),
        "over the limit it buys nothing and says so"
    )
    d.opts.vendorRefillOnOpen, d.opts.vendorRefillLimit = false, 10

    merchant = { goods[3] }
    ns.updateBags()
    check(not Shop.pins:IsShown(), "Pinned hides when this vendor sells none of them")
    merchant = goods

    local D5 = F .. "Buyback with nothing sold this visit | "
    local realBuyback = buybackList
    buybackList = {}
    A.state().sections.vendor = "Buyback"
    A.sync()
    ns.updateBags()
    check(R.top.head:GetText() == "Nothing sold this visit" and not R.holder:IsShown(), D5 .. "says nothing was sold")
    check(R.top.line:GetText() == "Items you sell here show up to buy back.", D5 .. "and what shows here")
    do
        local _, seen = screenRules(D5 .. "rules")
        check(seen.screen.tab == "Buyback" and seen.screen.state == "empty", D5 .. "readout says Buyback, empty")
    end
    local target
    for _, e in ipairs(ns.entries) do
        if not target and (e.vendorUnit or 0) > 0 and not e.bound and d.ignore[e.itemID] == nil then
            target = e
        end
    end
    buybackList = { { id = target.itemID, qty = 1 } }
    local D4 = F .. "Click Buyback: what was sold this visit | "
    ns.updateBags()
    data = R.list.data or {}
    check(R.top.head:GetText():find("^Sold 1 item for "), D4 .. "the top says how many sold and for what")
    check(
        data[1] and data[1].itemID == target.itemID and data[1].buttons[1].icon == "buyBack",
        D4 .. "each row has Buy Back"
    )
    do
        local _, seen = screenRules(D4 .. "rules")
        check(seen.screen.state == "sold" and seen.buyBack, D4 .. "readout says sold, with Buy Back")
    end
    local back
    local realBuy = BuybackItem
    BuybackItem = function(i)
        back = i
    end
    data[1].buttons[1].onClick(data[1])
    BuybackItem = realBuy
    check(back == 1, "Buy Back buys it back, with no question")
    local brow
    for _, r in ipairs(R.list.rows or {}) do
        if r:IsShown() and r.rec and r.rec.buyback then
            brow = r
        end
    end
    ctrlDown, shiftDown = true, true
    B.onRowClick(brow, "LeftButton")
    ctrlDown, shiftDown = false, false
    check(chatOpened == data[1].link and chatKind == "SAY", "Ctrl+Shift+click sends the item's link to chat")
    local inserted
    local chatBox = {
        SetAttribute = function() end,
        Insert = function(_, t)
            inserted = t
        end,
    }
    ChatEdit_ChooseBoxForSend = function()
        return chatBox
    end
    ChatEdit_ActivateChat, ChatEdit_UpdateHeader = function() end, function() end
    SlashCmdList.GOINGFORASONG("preview")
    chatOpened = nil
    ctrlDown, shiftDown = true, true
    B.onRowClick(brow, "LeftButton")
    ctrlDown, shiftDown = false, false
    SlashCmdList.GOINGFORASONG("preview")
    check(
        inserted == data[1].link and chatOpened == nil and not d.opts.linkPreview,
        "/gfas preview puts the link in the chat box instead of sending it"
    )
    buybackList = realBuyback
    V.pin(201, false)
    V.pin(202, false)
    ns.ahAge = realAge
    fire("MERCHANT_CLOSED")
    ns.updateBags()
    check(not Shop.pins:IsShown() and Shop.away:IsShown(), "closing the merchant leaves only the away note")
    C_MerchantFrame.GetItemInfo, GetMerchantItemID, GetMerchantNumItems, GetMerchantItemLink, BuyMerchantItem, C_Item.GetItemCount =
        unpack(merchantWas)
    A.state().sections.vendor = "Buy"
    local realStack = C_Item.GetItemMaxStackSizeByID
    C_Item.GetItemMaxStackSizeByID = function()
        return 20
    end
    d.bags.area = nil
    ns.updateBags()
    local krow
    for _, r in ipairs(B.rows) do
        if not krow and r:IsShown() and r.rec and r.rec.kind == "item" and not r.rec.stack then
            krow = r
        end
    end
    local id = krow.rec.e.itemID
    B.onAction(krow, "protect", "LeftButton")
    local box = B.protectBox
    check(box and box:IsShown() and d.ignore[id] == nil, "Protect on a stackable item asks how many")
    box.amount:SetValue(999)
    check(
        box.amount:GetValue() == box.total and rawget(box.info, "text") == "0 can be sold, mailed or posted.",
        "Protect stops at the count, and says how many are left free"
    )
    box.amount:GetScript("OnMouseWheel")(box.amount, -1)
    check(box.amount:GetValue() == box.total - 1 or box.total == 1, "and the mouse wheel steps it")
    box.eb:SetText("1")
    box.eb:GetScript("OnEnterPressed")(box.eb)
    check(d.keep[id] == 1 and d.ignore[id] == nil and not box:IsShown(), "an amount protects only that many")
    d.bags.area = "gfas:protected"
    ns.updateBags()
    local listed = false
    for _, rec in ipairs(B.data) do
        if rec.kind == "item" and rec.e.itemID == id then
            listed = true
        end
    end
    check(listed, "a partly protected item is in the Protected view")
    d.bags.area = nil
    ns.updateBags()
    local realUnqueue, setAsides = ns.Logic.unqueueRisky, 0
    ns.Logic.unqueueRisky = function(...)
        setAsides = setAsides + 1
        return realUnqueue(...)
    end
    B.onAction(krow, "protect", "LeftButton")
    box.all:GetScript("OnClick")(box.all)
    check(d.ignore[id] ~= nil and d.keep[id] == nil, "All protects the whole item")
    check(setAsides == 1, "and sets its queues aside once")
    B.onAction(krow, "protect", "LeftButton")
    box.clear:GetScript("OnClick")(box.clear)
    check(d.ignore[id] == nil and d.keep[id] == nil, "Unprotect takes it off")
    C_Item.GetItemMaxStackSizeByID = function()
        return 1
    end
    setAsides = 0
    B.onAction(krow, "protect", "LeftButton")
    check(d.ignore[id] ~= nil and not box:IsShown(), "an item that cannot stack is protected at once")
    check(setAsides == 1, "and its queues are set aside once")
    ns.Logic.unqueueRisky = realUnqueue
    B.onAction(krow, "protect", "LeftButton")
    check(d.ignore[id] == nil, "and a second click unprotects it")
    ns.Logic.setIgnoreScope(d, id, "all", d.charName)
    B.onAction(krow, "protect", "LeftButton")
    local lift = B.liftBox
    check(lift and lift:IsShown() and d.ignore[id] ~= nil, "Unprotect on an everywhere item asks where")
    lift.here:GetScript("OnClick")(lift.here)
    check(d.ignore[id] == nil and SaibaSelloutDB.protect[id] ~= nil, "On this character lifts it here only")
    ns.Logic.setIgnored(d, id, true)
    B.onAction(krow, "protect", "LeftButton")
    lift.everywhere:GetScript("OnClick")(lift.everywhere)
    check(d.ignore[id] == nil and SaibaSelloutDB.protect[id] == nil, "On all characters lifts it everywhere")
    ns.Logic.setIgnoreScope(d, id, "all", d.charName)
    B.onAction(krow, "protect", "LeftButton")
    lift.cancel:GetScript("OnClick")(lift.cancel)
    check(d.ignore[id] ~= nil and not lift:IsShown(), "Cancel leaves it protected")
    ns.Logic.setIgnoreScope(d, id, "none", d.charName)
    C_Item.GetItemMaxStackSizeByID = function()
        return 20
    end
    ns.Logic.setIgnoreScope(d, id, "all", d.charName)
    B.onAction(krow, "protect", "LeftButton")
    box.amount:SetValue(1)
    box.save:GetScript("OnClick")(box.save)
    check(lift:IsShown() and d.keep[id] == nil, "saving an amount on an everywhere item asks where first")
    lift.here:GetScript("OnClick")(lift.here)
    check(d.keep[id] == 1 and d.ignore[id] == nil, "then keeps that amount here")
    d.keep[id] = nil
    ns.Logic.setIgnoreScope(d, id, "none", d.charName)
    B.onAction(krow, "protect", "LeftButton")
    check(
        box.here:GetChecked() and box.forever:GetChecked() and not box.everywhere:GetChecked(),
        "the Protect box starts on this character, until unprotected"
    )
    check(
        rawget(box.days, "alpha") == 0.45
            and rawget(box.levels, "alpha") == 0.45
            and rawget(box.whoBtn, "alpha") == 0.45,
        "the day and level boxes and Choose... are greyed until their choice is picked"
    )
    box.everywhere:GetScript("OnClick")(box.everywhere)
    box.daysRadio:GetScript("OnClick")(box.daysRadio)
    check(
        box.everywhere:GetChecked() and not box.here:GetChecked() and rawget(box.days, "alpha") == 1,
        "picking For wakes its day box"
    )
    box.days:SetValue(5)
    box.days:GetScript("OnMouseWheel")(box.days, -1)
    box.days.down:GetScript("OnClick")(box.days.down)
    box.days.up:GetScript("OnClick")(box.days.up)
    check(box.days:GetValue() == 4, "the mouse wheel and the arrows step the day box")
    box.days:SetValue(99)
    check(box.days:GetValue() == 30 and box.days.eb:GetText() == "30", "days stop at 30")
    box.days:SetValue(0)
    check(box.days:GetValue() == 1, "and start at 1")
    box.levels:SetValue(40)
    check(box.levels:GetValue() == 15, "levels stop at 15")
    box.days:SetValue(3)
    box.all:GetScript("OnClick")(box.all)
    local v = SaibaSelloutDB.protect[id]
    check(
        v and v.mode == "all" and v.untilAt and v.untilAt - time() > 2 * 86400 and v.untilAt - time() <= 3 * 86400,
        "All protects it on all characters for 3 days"
    )
    B.onAction(krow, "protect", "LeftButton")
    check(
        box.everywhere:GetChecked() and box.daysRadio:GetChecked() and box.days:GetValue() == 3,
        "reopening shows where it is protected and the days left"
    )
    local was = v.untilAt
    v.untilAt = was - 100
    box.all:GetScript("OnClick")(box.all)
    check(
        SaibaSelloutDB.protect[id].untilAt == was - 100,
        "saving again without touching How long keeps the timer running"
    )
    tipLines = {}
    B.frame:Show()
    for _, b in ipairs(krow.acts) do
        if b.key == "protect" then
            b:GetScript("OnEnter")(b)
        end
    end
    local said = false
    for _, l in ipairs(tipLines) do
        if tostring(l):match("^Protected: All characters, 3 days") then
            said = true
        end
    end
    check(said, "the Protect tooltip says where and how long")
    box:Hide()
    ns.Logic.setIgnoreScope(d, id, "none", d.charName)
    B.onAction(krow, "protect", "LeftButton")
    box.levelsRadio:GetScript("OnClick")(box.levelsRadio)
    box.levels:SetValue(2)
    box.all:GetScript("OnClick")(box.all)
    v = SaibaSelloutDB.protect[id]
    check(
        v
            and v.mode == "only"
            and v.untilLevel == (UnitLevel and UnitLevel("player") or 1) + 2
            and v.levelOf == "Tester-PvE",
        "Until I gain 2 levels counts on this character"
    )
    ns.Logic.setIgnoreScope(d, id, "none", d.charName)
    SaibaSelloutDB.profiles.Alt = ns.Logic.fillProfile({})
    B.onAction(krow, "protect", "LeftButton")
    box.someRadio:GetScript("OnClick")(box.someRadio)
    check(
        box.someRadio:GetChecked() and box.whoBtn.text:GetText() == "Choose..." and rawget(box.whoBtn, "alpha") == 1,
        "Some characters wakes Choose..., with nobody chosen yet"
    )
    box.all:GetScript("OnClick")(box.all)
    check(box:IsShown() and d.ignore[id] == nil, "All with nobody chosen waits for a choice")
    box.whoBtn:GetScript("OnClick")(box.whoBtn)
    local altRow
    for _, b in ipairs(box.pick.rows) do
        if b:IsShown() and b.name == "Alt" then
            altRow = b
        end
    end
    check(box.pick:IsShown() and altRow, "Choose... lists every character")
    altRow:SetChecked(true)
    altRow:GetScript("OnClick")(altRow)
    check(box.whoBtn.text:GetText() == "Alt", "ticking a character names it")
    box.all:GetScript("OnClick")(box.all)
    check(
        ns.Logic.covers(SaibaSelloutDB.protect[id], "?Alt") and d.ignore[id] == nil and not box.pick:IsShown(),
        "All protects it on the chosen characters only"
    )
    B.onAction(krow, "protect", "LeftButton")
    check(box.someRadio:GetChecked() and box.whoBtn.text:GetText() == "Alt", "reopening shows who it is protected for")
    box:Hide()
    tipLines = {}
    for _, b in ipairs(krow.acts) do
        if b.key == "protect" then
            b:GetScript("OnEnter")(b)
        end
    end
    said = false
    for _, l in ipairs(tipLines) do
        if l == "Protected on: Alt" then
            said = true
        end
    end
    check(said, "the Protect tooltip names the other characters it is protected on")
    ns.Logic.setIgnoreScope(d, id, "none", d.charName)
    SaibaSelloutDB.profiles.Alt = nil
    C_Item.GetItemMaxStackSizeByID = function()
        return 1
    end
    B.onAction(krow, "protect", "RightButton")
    check(
        box:IsShown() and d.ignore[id] == nil,
        "right-click Protect on an item that cannot stack opens the Protect box"
    )
    box:Hide()
    C_Item.GetItemMaxStackSizeByID = realStack
    SlashCmdList.GOINGFORASONG("debug click")
    check(B.clickDebug, "/gfas debug click starts logging bag-slot clicks")
    B.clickDebug = nil
    ns.setBagsShown(false)
end

do
    local B = ns.bags
    if not B.frame:IsShown() then
        ns.toggleBags()
    end
    ns.Logic.setIgnored(ns.db(), 5, true)
    ns.db().bags.area, ns.db().bags.selected = "gfas:protected", nil
    fire("BAG_UPDATE_DELAYED")
    local v = GoingForASong_ViewState(5)
    SlashCmdList.GOINGFORASONG("debug view 5")
    check(
        v.area == "gfas:protected" and v.inBags and v.inScan and v.inList and v.categoryInSidebar and v.protected,
        "the view state says where a protected item shows"
    )
    check(v.lastUpdate and v.lastRescan, "and when the window was last rebuilt")
    check(v.spare == 0 and v.sellable == false, "a protected item has nothing spare to sell")
    ns.Logic.setIgnored(ns.db(), 5, false)
    local keepWas = ns.db().keep[1]
    ns.Logic.setKeep(ns.db(), 1, 5)
    v = GoingForASong_ViewState(1)
    check(
        v.protected == false and v.keep == 5 and v.held > 5 and v.spare == v.held - 5 and v.sellable,
        "a kept amount is not protected: the rest is spare to sell"
    )
    ns.db().keep[1] = keepWas
end

do
    local B, d = ns.bags, ns.db()
    if not B.frame:IsShown() then
        ns.toggleBags()
    end
    ns.Logic.setIgnored(d, 777, true)
    d.auto[778] = true
    d.bags.area = "gfas:protected"
    ns.updateBags()
    local function ruleRow(id)
        for _, rec in ipairs(B.data) do
            if rec.rule and rec.itemID == id then
                return rec
            end
        end
    end
    local head = false
    for _, rec in ipairs(B.data) do
        if rec.kind == "parent" and rec.node.name == "Not in your bags" then
            head = true
        end
    end
    check(
        head and ruleRow(777) and ruleRow(777).how == "This character",
        "Protected lists items not in your bags, with who they are protected for"
    )
    B.ruleClick(ruleRow(777), B.frame)
    check(d.ignore[777] == nil, "clicking one stops protecting it")
    d.bags.area = "gfas:autosell"
    ns.updateBags()
    check(ruleRow(778) ~= nil, "Auto-Sell lists items not in your bags")
    B.ruleClick(ruleRow(778), B.frame)
    check(d.auto[778] == nil, "clicking one takes it off the Auto-Sell List")
    local realCursor, realClear = GetCursorInfo, ClearCursor
    GetCursorInfo = function()
        return "item", 779, "|Hitem:779|h[Thing]|h"
    end
    ClearCursor = function() end
    check(B.fileDropped({ key = "gfas:autosell" }) and d.auto[779], "dropping an item on Auto-Sell adds it")
    check(
        B.fileDropped({ key = "gfas:protected" }) and d.ignore[779] ~= nil,
        "dropping an item on Protected protects it"
    )
    GetCursorInfo, ClearCursor = realCursor, realClear
    ns.Logic.setIgnored(d, 779, false)
    d.auto[779] = nil
    d.bags.area = nil
    ns.setBagsShown(false)
end

do
    local B, o = ns.bags, ns.db().opts
    if not B.frame:IsShown() then
        ns.toggleBags()
    end
    check(B.settingsBtn ~= nil, "the top bar has a Settings cog")
    B.settingsBtn:GetScript("OnClick")(B.settingsBtn)
    local p = ns.settingsPanel
    check(p and p:IsShown(), "the cog opens the Settings panel")
    local function find(key)
        for _, sec in ipairs(ns.SETTINGS) do
            for _, it in ipairs(sec.widgets) do
                local r = it.row
                if r.check == key or (r.choice and r.choice.key == key) or r.num == key then
                    return it
                end
            end
        end
    end
    local grey = find("grayOn")
    local greyWas = o.grayOn
    o.grayOn = true
    p.paint()
    check(grey.w.check:GetChecked() == true, "a check shows its setting")
    grey.w.check:SetChecked(false)
    grey.w.check:GetScript("OnClick")(grey.w.check)
    check(o.grayOn == false, "unticking it turns the setting off")
    o.grayOn = greyWas
    local mini = find("minimapHide")
    check(mini.w.check:GetChecked() == true, "Show the minimap icon reads the account setting the other way round")
    mini.w.check:SetChecked(false)
    mini.w.check:GetScript("OnClick")(mini.w.check)
    check(ns.db().minimapHide == true and o.minimapHide == nil, "unticking it hides the icon for the account")
    ns.db().minimapHide = nil
    local rule = find("postRule")
    local function pick(it, n)
        local d = it.w.choice
        d:GetScript("OnClick")(d, "LeftButton")
        check(d.menu:IsShown(), "a click opens the choice list")
        d.items[n]:GetScript("OnClick")(d.items[n], "LeftButton")
        check(not d.menu:IsShown(), "a pick closes it")
    end
    check(
        rawget(rule.w, "cycle") == nil and #rule.w.choice.items == 2,
        "Price is a list of its two choices, not a cycler"
    )
    pick(rule, 1)
    check(
        o.postRule == "lowest" and rule.w.choice.text:GetText() == "Lowest found",
        "picking Lowest found saves it and shows it"
    )
    local under = find("postUndercutNum")
    check(under.w.check == nil and under.box ~= nil, "the undercut amount sits in a box under Price")
    check(under.w.choice.enabled == false and under.w.num.on == false, "the box is faded while Price is Lowest found")
    pick(rule, 2)
    check(
        o.postRule == "undercut" and under.w.choice.enabled == true and under.w.num.on == true,
        "picking Undercut wakes the box"
    )
    local scale = find("bagScale")
    B.state().pos = { left = 100, top = 800 }
    pick(scale, 3)
    check(o.bagScale == 1.15 and B.frame:GetScale() == 1.15, "Window scale resizes the window at once")
    check(math.abs(B.state().pos.left * 1.15 - 100) < 0.01, "keeping its corner where it was")
    o.bagScale = 1
    ns.applyScale()
    B.state().pos = nil
    local sizeWas = B.state().size
    B.state().size = { w = 500, h = 600 }
    o.bagScale = 1.3
    ns.applyScale()
    local a1 = B.frame.anchors[1]
    check(
        a1.point == "TOPLEFT"
            and math.abs(a1.x * 1.3 - (UIParent:GetWidth() - 40 - 500)) < 0.01
            and math.abs(a1.y * 1.3 - (90 + 600)) < 0.01,
        "a window never moved keeps its top-left corner when the scale changes"
    )
    o.bagScale = 1
    ns.applyScale()
    B.state().pos, B.state().size = nil, sizeWas
    local prof = find("auctionProfit")
    pick(prof, 2)
    check(
        o.auctionProfit == "gain" and prof.w.choice.text:GetText() == "Above vendor",
        "Auction sales show picks Above vendor"
    )
    o.auctionProfit = "received"
    local stale = find("staleNum")
    local sn = stale.w.num
    check(sn.up and sn.down and sn.eb:GetText() == "3", "a number box has up and down buttons and shows its setting")
    sn.up:GetScript("OnClick")(sn.up)
    check(o.staleNum == 4, "up adds one and saves it")
    sn.eb:GetScript("OnMouseWheel")(sn.eb, -1)
    check(o.staleNum == 3, "the wheel over the box steps it down")
    sn:GetScript("OnMouseWheel")(sn, 1)
    check(o.staleNum == 4, "and over the gap beside it too")
    sn:SetValue(3)
    sn.eb:SetText("0")
    sn.eb:GetScript("OnEditFocusLost")(sn.eb)
    check(o.staleNum == 1 and sn.eb:GetText() == "1", "a number under its least is raised to it")
    sn.eb:SetText("500")
    sn.eb:GetScript("OnEditFocusLost")(sn.eb)
    check(o.staleNum == 99, "and one over its most is lowered to it")
    o.staleNum = 3
    local limit
    for _, sec in ipairs(ns.SETTINGS) do
        for _, it in ipairs(sec.widgets) do
            if it.row.choice and it.row.choice.key == "limitMode" then
                limit = it
            end
        end
    end
    check(limit.w.num.hi == 1000, "a percent limit goes up to 1000")
    pick(limit, 2)
    check(
        o.limitMode == "amount" and limit.w.num.eb:GetText() == tostring(o.limitCopper) and limit.w.num.hi == 999999,
        "the limit box follows Percent or Amount, range and all"
    )
    o.limitMode = "percent"
    local who
    for _, sec in ipairs(ns.SETTINGS) do
        for _, it in ipairs(sec.widgets) do
            if it.row.name == "mailTo" then
                who = it
            end
        end
    end
    who.w.name:SetText("  Alt ")
    who.w.name:GetScript("OnEnterPressed")(who.w.name)
    check(o.mailTo == "Alt", "the auction character box saves the name, trimmed")
    o.mailTo = ""
    for _, sec in ipairs(ns.SETTINGS) do
        for _, it in ipairs(sec.widgets) do
            check(it.row.num == nil or it.row.max ~= nil, "every number row has a most: " .. tostring(it.row.label))
            local control = it.row.check or it.row.num or it.row.choice or it.row.name or it.row.button
            check(
                not control or (type(it.row.tip) == "string" and it.row.tip:find("%.$") and not it.row.tip:find("COD")),
                "every setting has a one-line description: " .. tostring(it.row.label or it.row.button)
            )
            if it.row.num == "repairFreshMins" then
                tipLines = {}
                local enter = it.w.num.eb:GetScript("OnEnter")
                if enter then
                    enter(it.w.num.eb)
                end
                local said = table.concat(tipLines, "|")
                check(said:find("Repair prices last") and said:find("worth repairing"), "a number row shows its tip")
            end
        end
    end
    B.settingsBtn:GetScript("OnClick")(B.settingsBtn)
    check(not p:IsShown(), "the cog closes it again")
    ns.db().bags.area = nil
    ns.updateBags()
    local vendorHead
    for _, h in ipairs(B.headButtons) do
        if h.key == "vendor" then
            vendorHead = h
        end
    end
    vendorHead:GetScript("OnClick")(vendorHead, "RightButton")
    local m = B.colMenu
    local V, R = 5, 3
    check(
        m and m:IsShown() and m.checks[V]:GetChecked(),
        "right-clicking a header lists the columns, shown ones ticked"
    )
    check(
        not m.checks[R]:GetChecked() and B.colHidden("req") and not B.colHidden("tags") and not B.colHidden("ilvl"),
        "Tags and iLvl show at first, Required level does not"
    )
    check(B.colW({ "tags", "Tags", 110, true }, true) == 0, "History and the logs have no Tags, iLvl or Required level")
    m.checks[R]:SetChecked(true)
    m.checks[R]:GetScript("OnClick")(m.checks[R])
    check(not B.colHidden("req"), "ticking Required level shows it")
    m.checks[V]:SetChecked(false)
    m.checks[V]:GetScript("OnClick")(m.checks[V])
    check(
        B.state().hiddenCols.vendor and B.colW({ "vendor", "Vendor", 96 }) == 0 and not vendorHead:IsShown(),
        "unticking hides the column"
    )
    m.reset:GetScript("OnClick")(m.reset)
    check(
        B.state().hiddenCols == nil and vendorHead:IsShown() and B.colHidden("req"),
        "Reset Columns puts every column back as it started"
    )
    ns.setBagsShown(false)
end

do
    local B, d = ns.bags, ns.db()
    if not B.frame:IsShown() then
        ns.toggleBags()
    end
    d.bags.area = nil
    ns.updateBags()
    local row, act
    for _, r in ipairs(B.rows) do
        local e = r:IsShown() and r.rec and r.rec.kind == "item" and not r.rec.stack and r.rec.e
        local rec = e and d.ignore[e.itemID] == nil and ns.recommendation(e)
        if rec == "auction" or rec == "vendor" then
            row, act = r, rec
            break
        end
    end
    local e = row.rec.e
    local qWas, amtWas = d.queue[e.itemID], d.queueAmt[e.itemID]
    d.queue[e.itemID] = nil
    row:GetScript("OnClick")(row, "MiddleButton")
    check(d.ignore[e.itemID] ~= nil, "Middle-click protects the item")
    ns.Logic.setIgnored(d, e.itemID, false)
    ns.updateBags()
    for _, r in ipairs(B.rows) do
        if r:IsShown() and r.rec and r.rec.e and r.rec.e.itemID == e.itemID and not r.rec.stack then
            row = r
        end
    end
    altDown = true
    row:GetScript("OnClick")(row, "LeftButton")
    altDown = false
    check(ns.Logic.queueOf(d, e.itemID) == act, "Alt+click queues the recommended action")
    d.queue[e.itemID], d.queueAmt[e.itemID] = qWas, amtWas
    local ageWas = ns.ahAge
    d.opts.staleOn = true
    ns.ahAge = function()
        return 30 * 86400
    end
    local _, oldSub = B.itemCell({ itemID = 990, count = 1, ahUnit = 100 }, "ah")
    local _, noneSub = B.itemCell({ itemID = 991, count = 1 }, "ah")
    ns.ahAge = function()
        return 60
    end
    local _, freshSub = B.itemCell({ itemID = 990, count = 1, ahUnit = 100 }, "ah")
    ns.ahAge = ageWas
    check(
        oldSub:find("no recent price", 1, true)
            and noneSub:find("no recent price", 1, true)
            and not freshSub:find("no recent price", 1, true),
        "an item with no price, or one too old to trust, says no recent price in its Auction column"
    )
    d.bags.area = nil
    ns.setBagsShown(false)
end

do
    local B, d = ns.bags, ns.db()
    GetProfessions = function()
        return 1, nil, nil, nil, 2
    end
    GetProfessionInfo = function(i)
        if i == 1 then
            return "Mining", 0, 75, 150, 0, 0, 186
        end
        return "Cooking", 0, 40, 75, 0, 0, 185
    end
    ns.recordProfessions()
    check(d.professions[186] == 75 and d.professions[185] == 40, "this character's professions are kept in its profile")
    SaibaSelloutDB.profiles.Stitch = ns.Logic.fillProfile({ professions = { [197] = 60 } })
    local realInstant = C_Item.GetItemInfoInstant
    C_Item.GetItemInfoInstant = function(id)
        if id == 1 then
            return 1, "Tradeskill", "Cloth", "", 0, 7, 5
        end
        return realInstant(id)
    end
    if not B.frame:IsShown() then
        ns.toggleBags()
    end
    d.bags.area = nil
    ns.updateBags()
    local row
    for _, r in ipairs(B.rows) do
        if r:IsShown() and r.rec and r.rec.e and r.rec.e.itemID == 1 and not r.rec.stack then
            row = r
        end
    end
    local qWas, forWas = d.queue[1], d.mailFor[1]
    d.queue[1], d.mailFor[1] = nil, nil
    B.onAction(row, "mail", "LeftButton")
    local list = d.mailFor[1] or {}
    check(
        list[1] and list[1].name == "Stitch" and list[1].guessed and ns.Logic.queueOf(d, 1) == "mail",
        "Mail on cloth queues it to your one tailor, guessed"
    )
    check(not (ns.mailPick and ns.mailPick:IsShown()), "without asking")
    d.queue[1], d.mailFor[1] = nil, nil
    B.onAction(row, "mail", "RightButton")
    local _, always = ns.Logic.queueOf(d, 1)
    check(ns.Logic.queueOf(d, 1) == "mail" and not always, "a right-click on a guess queues one send, not every visit")
    local qBefore, forBefore = d.queue[1], d.mailFor[1]
    check(GoingForASongDebug.mailGuess(1) == "Stitch", "the debug global gives the same guess by itemID")
    check(d.queue[1] == qBefore and d.mailFor[1] == forBefore, "and changes nothing")
    check(
        GoingForASongDebug.mailGuess("1") == nil and GoingForASongDebug.mailGuess(nil) == nil,
        "anything but an itemID gets nil"
    )
    d.queue[1], d.mailFor[1] = qWas, forWas
    C_Item.GetItemInfoInstant = realInstant
    SaibaSelloutDB.profiles.Stitch = nil
    GetProfessions, GetProfessionInfo = nil, nil
    ns.setBagsShown(false)
end

do
    local sent = {}
    BNGetNumFriends = function()
        return 1
    end
    C_BattleNet = C_BattleNet or {}
    C_BattleNet.GetFriendNumGameAccounts = function()
        return 1
    end
    C_BattleNet.GetFriendGameAccountInfo = function()
        return { isOnline = true, clientProgram = "WoW", characterName = "Mira", realmName = "", gameAccountID = 42 }
    end
    BNSendGameData = function(id, prefix, text)
        sent[#sent + 1] = { id, prefix, text }
    end
    SaibaSelloutDB.shareProfessions, ns.shareAsked = nil, nil
    local asked = 0
    local realShow = StaticPopup_Show
    StaticPopup_Show = function(which)
        if which == "GOINGFORASONG_SHARE_PROFESSIONS" then
            asked = asked + 1
        end
    end
    ns.tellFriends()
    ns.tellFriends()
    check(asked == 1 and #sent == 0, "sharing professions asks first, once, and sends nothing until a yes")
    ns.heardFriend("GFAS", "P1:197", 42)
    check(
        #sent == 0 and ns.bnetWhy("Mira") == "Battle.net friend, Tailoring",
        "a friend's share still shows, with no answer sent"
    )
    local dialog = StaticPopupDialogs.GOINGFORASONG_SHARE_PROFESSIONS
    check(dialog.noCancelOnEscape, "Escape closes the question without answering it")
    dialog.OnCancel(nil, nil, "override")
    check(SaibaSelloutDB.shareProfessions == nil, "nor does another popup taking its place")
    dialog.OnCancel(nil, nil, "clicked")
    ns.tellFriends()
    check(
        SaibaSelloutDB.shareProfessions == false and #sent == 0 and asked == 1,
        "after a no, nothing goes and it does not ask again"
    )
    StaticPopup_Show = realShow
    StaticPopupDialogs.GOINGFORASONG_SHARE_PROFESSIONS.OnAccept()
    check(SaibaSelloutDB.shareProfessions == true, "a yes turns on Share professions")
    check(
        sent[1] and sent[1][1] == 42 and sent[1][2] == "GFAS" and sent[1][3]:match("^P1:"),
        "your professions go to online Battle.net friends"
    )
    ns.heardFriend("GFAS", "P1:197", 42)
    check(#sent == 1, "once a session")
    check(ns.bnetWhy("Mira") == "Battle.net friend, Tailoring", "what a friend shared shows beside their name")
    check(
        SaibaSelloutDB.friendProfessions.mira and ns.bnetWhy("MIRA-RPPvP") == "Battle.net friend, Tailoring",
        "a friend's share is keyed by the mail library's name form"
    )
    ns.openMailPick(entry("Linen Cloth"), nil, false)
    local found
    for _, r in ipairs(ns.mailPick.rows) do
        if r:IsShown() and r.name == "Mira" then
            found = r.why:GetText()
        end
    end
    check(found == "Battle.net friend, Tailoring", "Mail to lists Battle.net friends playing now")
    ns.mailPick:Hide()
    local names = {}
    for _, c in ipairs(ns.nameCandidates()) do
        names[c.name] = c.why
    end
    check(names.Mira == "Battle.net friend, Tailoring", "and so do the names suggested as you type")
    local function setting(key)
        for _, sec in ipairs(ns.SETTINGS) do
            for _, it in ipairs(sec.widgets or {}) do
                if it.row.check == key then
                    return it.w.check
                end
            end
        end
    end
    local realTell, tells = ns.tellFriends, 0
    ns.tellFriends = function()
        tells = tells + 1
    end
    local grey, share = setting("grayOn"), setting("shareProfessions")
    local greyWas = ns.db().opts.grayOn
    grey:SetChecked(not greyWas)
    grey:GetScript("OnClick")(grey)
    check(tells == 0, "changing another setting tells no one")
    ns.db().opts.grayOn = greyWas
    SaibaSelloutDB.shareProfessions = false
    share:SetChecked(true)
    share:GetScript("OnClick")(share)
    check(tells == 1 and SaibaSelloutDB.shareProfessions == true, "turning sharing on tells friends")
    ns.tellFriends = realTell
    local before = #sent
    local profsWas = ns.db().professions
    GetProfessions = function()
        return 1
    end
    GetProfessionInfo = function()
        return "Tailoring", nil, 50, 300, 0, 0, 197
    end
    ns.db().professions = { [197] = 50 }
    ns.recordProfessions()
    check(#sent == before, "friends are not told again while the professions are the same")
    GetProfessionInfo = function()
        return "Mining", nil, 50, 300, 0, 0, 186
    end
    ns.recordProfessions()
    check(#sent == before + 1 and sent[#sent][3] == "P1:186", "a change of professions tells friends again")
    GetProfessions, GetProfessionInfo = nil, nil
    ns.db().professions = profsWas
    BNGetNumFriends, BNSendGameData = nil, nil
    SaibaSelloutDB.friendProfessions, SaibaSelloutDB.shareProfessions = {}, nil
end

do
    local d = ns.db()
    SaibaSelloutDB.profiles.Kaz = ns.Logic.fillProfile({ professions = { [333] = 90 } })
    local realInstant, realInfo = C_Item.GetItemInfoInstant, C_Item.GetItemInfo
    C_Item.GetItemInfoInstant = function(id)
        if id == 2 then
            return 2, "Armor", "Cloth", "INVTYPE_CHEST", 0, 4, 1
        end
        return realInstant(id)
    end
    C_Item.GetItemInfo = function(id)
        if id == 2 then
            return "Robe", "|Hitem:2|h[Robe]|h", 2
        end
        return realInfo(id)
    end
    ns.openMailPick({ itemID = 2, name = "Robe", count = 1 }, nil, false)
    local first = ns.mailPick.rows[1]
    check(
        first.name == "Kaz" and first.why:GetText() == "to disenchant, your Enchanter",
        "Mail to offers your Enchanter first for gear"
    )
    local forWas, qWas = d.mailFor[2], d.queue[2]
    first:GetScript("OnClick")(first)
    check(
        ns.Logic.mailLine(ns.Logic.mailRecipients(d, 2), 1) == "Disenchant: mail to Kaz (Enchanter)",
        "picking it queues it to be disenchanted"
    )
    d.mailFor[2], d.queue[2] = forWas, qWas
    SaibaSelloutDB.disenchanter = "Dee"
    ns.openMailPick({ itemID = 2, name = "Robe", count = 1 }, nil, false)
    first = ns.mailPick.rows[1]
    first:GetScript("OnClick")(first)
    check(
        ns.Logic.mailLine(ns.Logic.mailRecipients(d, 2), 1) == "Disenchant: mail to Dee (Disenchanter)",
        "one set in Settings shows as your Disenchanter"
    )
    SaibaSelloutDB.disenchanter = nil
    d.mailFor[2], d.queue[2] = forWas, qWas
    if ns.mailPick:IsShown() then
        ns.mailPick:Hide()
    end
    C_Item.GetItemInfoInstant, C_Item.GetItemInfo = realInstant, realInfo
    SaibaSelloutDB.profiles.Kaz = nil
end

do
    local T = ns.Tooltip
    check(tipHooks[0] == T.onItem, "every item tooltip, on any tooltip frame, gets Going for a Song's lines")
    local now = time()
    local prices = { [10] = { 48, now - 3 * 86400 }, [20] = { 150, now } }
    local look = {
        now = now,
        money = ns.Logic.plainMoney,
        price = function(_, id)
            local got = prices[id]
            if got then
                return got[1], got[2]
            end
        end,
        disenchant = function(_, id)
            if id ~= 30 then
                return nil
            end
            return {
                results = {
                    {
                        materialItemId = 20,
                        materialName = "Strange Dust",
                        chancePercent = 80,
                        minQuantity = 1,
                        maxQuantity = 2,
                        averageQuantity = 1.5,
                    },
                    {
                        materialItemId = 21,
                        materialName = "Lesser Magic Essence",
                        chancePercent = 20,
                        minQuantity = 1,
                        maxQuantity = 1,
                        averageQuantity = 1,
                    },
                },
            }
        end,
    }
    local function plain(text)
        return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    end
    local lines = T.lines({ itemID = 10, count = 20, vendor = 13 }, {}, look)
    check(
        #lines == 2
            and lines[1][1] == "Vendor"
            and lines[1][2] == "13c"
            and plain(lines[2][1]) == "Auction  3 days old"
            and lines[2][2] == "48c",
        "a stack's tooltip shows one line per source with the price each, the auction age on its label once older than a day"
    )
    lines = T.lines({ itemID = 10, count = 20, vendor = 13, shift = true }, {}, look)
    check(
        #lines == 2
            and lines[1][1] == "Vendor x20"
            and lines[1][2] == "2s 60c"
            and plain(lines[2][1]) == "Auction x20  3 days old"
            and lines[2][2] == "9s 60c",
        "with Shift held the same lines show the stack total and the label gains the count, no extra lines"
    )
    check(
        T.lines({ itemID = 10, count = 1, vendor = 13, shift = true }, {}, look)[1][1] == "Vendor",
        "Shift changes nothing where there is no stack"
    )
    check(
        T.lines({ itemID = 20, count = 1, vendor = 13 }, { tipVendor = false }, look)[1][1] == "Auction",
        "a price seen within the day carries no age"
    )
    local digit = 10
    local function gaps(text)
        local n = 0
        for w in text:gmatch("Media\\blank:1:(%d+)|t") do
            n = n + tonumber(w)
        end
        return n
    end
    local function icons(text)
        local got = {}
        for name in text:gmatch("UI%-(%a+)Icon") do
            got[#got + 1] = name
        end
        return table.concat(got, " ")
    end
    local function digits(text)
        return (text:gsub("|T.-|t", ""):gsub(" ", ""))
    end
    check(
        gaps(T.column(9, digit)) == 10
            and gaps(T.column(26, digit)) == 0
            and digits(T.column(9, digit)) == "9"
            and icons(T.column(26, digit)) == "Copper",
        "a one-digit value is padded by one digit's width, so 9c and 26c take the same room"
    )
    check(
        digits(T.column(400, digit)) == "400"
            and icons(T.column(400, digit)) == "Silver Copper"
            and gaps(T.column(400, digit)) == 10,
        "below the first part every field is two digits, zero-filled: 4s 00c"
    )
    check(
        digits(T.column(1234505, digit)) == "1234505"
            and icons(T.column(1234505, digit)) == "Gold Silver Copper"
            and gaps(T.column(1234505, digit)) == 0,
        "gold, silver and copper each take their own field"
    )
    check(
        T.column(-15, digit):find("^%-15") ~= nil and T.column(-5, digit):find("|t%-5") ~= nil,
        "a loss keeps its minus beside its digits, after the padding"
    )
    lines = T.lines({ itemID = 40, count = 1, vendor = 0 }, {}, look)
    check(
        #lines == 2
            and lines[1][2] == "does not buy it"
            and lines[1][3] == "unknown"
            and lines[2][2] == "no price seen"
            and lines[2][3] == "unknown",
        "with their toggles on, the vendor and auction lines show even when the value is unknown, greyed"
    )
    lines = T.lines({ itemID = 30, count = 1, vendor = 0 }, { tipVendor = false, tipAuction = false }, look)
    check(
        #lines == 3 and lines[1][1] == "Disenchant" and lines[1][2] == "",
        "gear gets a Disenchant heading with no total on the right"
    )
    check(
        lines[2][1] == "   (80%) Strange Dust x1-2" and lines[2][2] == "1s 50c" and lines[2][3] == "material",
        "then each material with its chance before its name and its auction price each on the right"
    )
    check(
        lines[3][1] == "   (20%) Lesser Magic Essence x1"
            and lines[3][2] == "no price seen"
            and lines[3][3] == "material unknown",
        "an unpriced material is still listed and says so"
    )
    check(gaps(T.lines({ itemID = 30, count = 1, vendor = 0 }, { tipVendor = false, tipAuction = false }, {
        price = look.price,
        disenchant = look.disenchant,
        money = ns.Logic.plainMoney,
        chance = function(p)
            return "[" .. p .. "]"
        end,
    })[2][1]) == 0, "the chance field comes from the look, so the game pads it to a fixed width")
    local off = { tipVendor = false, tipAuction = false }
    check(
        #T.lines(
                { itemID = 30, count = 1, vendor = 0 },
                { tipVendor = false, tipAuction = false, tipMaterials = false },
                look
            ) == 0,
        "with the materials off the heading goes too, as it has nothing under it"
    )
    check(
        #T.lines(
                { itemID = 30, count = 1, vendor = 0 },
                { tipVendor = false, tipAuction = false, tipDisenchant = false },
                look
            ) == 0,
        "and the disenchant block"
    )
    check(
        #T.lines({ itemID = 10, count = 1, vendor = 13 }, off, look) == 0,
        "an item that cannot be disenchanted gets no Disenchant lines"
    )
    prices[20] = nil
    lines = T.lines({ itemID = 30, count = 1, vendor = 0 }, { tipVendor = false, tipAuction = false }, look)
    check(
        #lines == 3 and lines[2][2] == "no price seen" and lines[3][2] == "no price seen",
        "with no material priced, each material says so"
    )
    prices[20] = { 150, now }
    check(
        #T.lines({ itemID = 10, count = 1, vendor = 13 }, { tipVendor = false, tipAuction = false }, look) == 0,
        "and the vendor and auction lines"
    )
    check(
        T.sellPriceHidden and linePreCalls[11] == T.skipSellPrice,
        "the game's Sell Price line is skipped through its line hook"
    )
    local optsWas = ns.db().opts.tipVendor
    ns.db().opts.tipVendor = nil
    check(T.skipSellPrice() == true, "while the Vendor lines are on, so the vendor price is never shown twice")
    ns.db().opts.tipVendor = false
    check(not T.skipSellPrice(), "and the game's line comes back when they are off")
    ns.db().opts.tipVendor = optsWas
    local id = bagItems[0][1].itemID
    local added = {}
    local addWas = GameTooltip.AddDoubleLine
    local addLineWas = GameTooltip.AddLine
    GameTooltip.AddDoubleLine = function(_, left)
        added[#added + 1] = left
    end
    GameTooltip.AddLine = function(_, line)
        added[#added + 1] = line
    end
    T.onItem(GameTooltip, { id = id })
    T.onItem(GameTooltip, nil)
    T.onItem(GameTooltip, { id = "secret" })
    GameTooltip.AddDoubleLine, GameTooltip.AddLine = addWas, addLineWas
    check(
        added[1] == " " and added[2] == "Vendor",
        "a bag item's tooltip gets a gap, then its vendor line; tooltips without a usable item id are left alone"
    )
    local refreshed = 0
    local tip = {
        IsShown = function()
            return true
        end,
        RefreshData = function()
            refreshed = refreshed + 1
        end,
    }
    T.stackTip = tip
    T.onModifier("LSHIFT")
    T.onModifier("LALT")
    T.stackTip = nil
    T.onModifier("RSHIFT")
    check(refreshed == 1, "pressing or letting go of Shift redraws a stack's tooltip while it is up, and nothing else")
end

do
    local C = ns.Crafting
    local now = time()
    local auction = { [101] = { 30, now }, [102] = { 200, now - 3 * 86400 }, [200] = { 500, now } }
    local look = {
        now = now,
        auction = function(_, id)
            local got = auction[id]
            if got then
                return got[1], got[2]
            end
        end,
        vendorBuy = function(id)
            if id == 103 then
                return 10
            end
            if id == 101 then
                return 40
            end
        end,
        vendorSell = function(id)
            if id == 201 then
                return 90
            end
        end,
    }
    local money = ns.Logic.plainMoney
    local function plain(text)
        return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    end
    local s = C.summary(
        { { itemID = 101, quantity = 2 }, { itemID = 103, quantity = 3 } },
        { itemID = 200, count = 2 },
        look
    )
    check(
        s.cost == 90 and s.unpriced == 0,
        "cost to craft is each reagent's quantity times the cheaper of its auction and vendor price"
    )
    check(
        s.sells == 1000 and s.profit == 860,
        "sells for is the product's auction price times how many one craft makes; profit is after the cut"
    )
    local lines = C.lines(s, money)
    check(
        lines[1][1] == "Cost to craft" and lines[1][2] == "90c" and lines[3][3] == "good",
        "a craft with every price known shows cost, sells for and a green profit"
    )
    s = C.summary({ { itemID = 102, quantity = 1 }, { itemID = 104, quantity = 1 } }, { itemID = 201, count = 1 }, look)
    lines = C.lines(s, money)
    check(
        plain(lines[1][1]) == "Cost to craft  3 days old" and plain(lines[1][2]) == "at least 2s 0c",
        "a reagent with no price makes the cost a floor, and a price older than a day shows its age"
    )
    check(plain(lines[2][1]) == "1 reagent has no price", "and says how many reagents have no price")
    check(
        s.sells == 90 and s.profit == -110 and lines[4][3] == "bad" and plain(lines[4][2]) == "-1s 10c",
        "a product with no auction price falls back to its vendor price, with no cut; a loss shows red even with a reagent unpriced, as the cost is only a floor"
    )
    check(C.lines(s, money, function(n)
        return "loss " .. n
    end)[4][2] == "loss -110", "given its own loss format, the window's column puts the minus beside the digits")
    s = C.summary({ { itemID = 101, quantity = 1 } }, { itemID = 999, count = 1 }, look)
    check(plain(C.lines(s, money)[2][2]) == "no price seen", "a product with no price at all says so")
    local store = {}
    GetMerchantNumItems = function()
        return 2
    end
    GetMerchantItemID = function(i)
        return i == 1 and 103 or 105
    end
    local readWas = C_MerchantFrame.GetItemInfo
    C_MerchantFrame.GetItemInfo = function(i)
        if i == 1 then
            return { name = "Salt", price = 50, stackCount = 5 }
        end
        return { name = "Token", price = 0, stackCount = 1, hasExtendedCost = true }
    end
    C.recordMerchant(store, now)
    check(
        store[103] and store[103].unitPrice == 10 and not store[105],
        "a vendor's prices are kept per unit when its window opens; items bought with tokens are not"
    )
    C_MerchantFrame.GetItemInfo = function()
        return { name = "Salt" }
    end
    local bare = {}
    C.recordMerchant(bare, now)
    check(next(bare) == nil, "a vendor item with no readable price is not kept")
    C_MerchantFrame.GetItemInfo = readWas
    GetMerchantNumItems, GetMerchantItemID = nil, nil
    local form = CreateFrame("Frame")
    form.Reagents = CreateFrame("Frame")
    form.reagentSlots = {
        [0] = {
            {
                Name = {
                    GetFont = function()
                        return "Fonts\\Skin.ttf", 13, ""
                    end,
                },
            },
        },
    }
    form.Init = function() end
    form.GetRecipeInfo = function()
        return { recipeID = 7 }
    end
    C_TradeSkillUI = {
        GetRecipeSchematic = function()
            return {
                quantityMin = 1,
                outputItemID = 200,
                reagentSlotSchematics = { { reagents = { { itemID = 101 } }, quantityRequired = 2 } },
            }
        end,
    }
    ProfessionsFrame = { CraftingPage = { SchematicForm = form } }
    C.attach()
    hooked.Init()
    check(
        C.attached and C.shown == 3,
        "the professions window's recipe gets the cost, sells for and profit lines when a recipe is shown"
    )
    check(
        C.panelFont and C.panelFont[1] == "Fonts\\Skin.ttf" and C.panelFont[2] == 13,
        "the lines take the font of the window's own reagent names, so a skin's font carries over"
    )
    ns.db().opts.craftCost = false
    C.shown = nil
    hooked.Init()
    check(C.shown == nil, "and none when the setting is off")
    ns.db().opts.craftCost = nil
    ProfessionsFrame, C_TradeSkillUI = nil, nil
end

do
    local A, B = ns.activity, ns.bags
    local f = B.frame
    ns.db().activity = nil
    A.sync()
    f.GetLeft = function()
        return 100
    end
    f.GetTop = function()
        return 700
    end
    f.w, f.h = 1020, 600
    local screenWas = { UIParent.w, UIParent.h }
    UIParent.w, UIParent.h = 2560, 1440
    do
        local shownWas, whereWas = f:IsShown(), ns.where
        ns.where = function()
            return nil
        end
        f:Show()
        B.update()
        check(A.tabs:IsShown(), "away from every place, Inventory has the place tabs")
        A.state().open, A.state().view, A.state().sections.vendor = true, "vendor", "Buy"
        A.sync()
        A.paintTabs()
        B.update()
        check(
            A.banner:IsShown() and A.banner.text.text:find("^Pinned items") and ns.vendorShop.away:IsShown(),
            "away, Vendor: Buy says buying happens at a vendor, under an Away banner"
        )
        A.banner.close:GetScript("OnClick")(A.banner.close)
        check(
            ns.db().awayBannerHide and not A.banner:IsShown() and A.awaySlot.tag:IsShown() and A.awayEdge:IsShown(),
            "the banner's Close hides it for the account; the Away tag by the place list still marks the place"
        )
        local bankSec
        for _, sec in ipairs(ns.SETTINGS) do
            if sec.title == "Bank" then
                bankSec = sec
            end
        end
        local row = bankSec and bankSec.rows[1]
        check(
            row and row.check == "awayBannerHide" and row.invert and row.account and row.label == "Show Away Banner",
            "Settings, Bank has a Show Away Banner tick, kept for the whole account"
        )
        ns.db().awayBannerHide = nil
        row.onChange(true)
        check(A.banner:IsShown() and not A.awaySlot.tag:IsShown(), "ticking it brings the banner back")
        local sec
        for _, b in ipairs(A.secTabs) do
            if b.name == "Buyback" then
                sec = b
            end
        end
        check(sec and sec.alpha == 0.45, "the Buyback tab is greyed away, as it only works at a vendor")
        local d = ns.db()
        local e1 = ns.entries and ns.entries[1]
        d.queue[e1.itemID] = "vendor"
        B.update()
        check(
            B.footCounts.vendor and B.footCounts.vendor.queued > 0,
            "away, Inventory still counts what is queued to sell"
        )
        B.unqueue({ e = e1 }, "gfas:vendor")
        check(d.queue[e1.itemID] == nil and not d.auto[e1.itemID], "Remove from queue takes it off, and off Auto-Sell")

        A.state().open = false
        A.sync()
        ns.where = whereWas
        if not shownWas then
            f:Hide()
        end
    end
    local cp = A.tabs and (rawget(A.tabs, "anchors") or {})[1]
    local order = {}
    for i, t in ipairs(A.tabs.buttons) do
        order[i] = t.place .. "=" .. t.tipTitle
    end
    check(
        A.tabs:IsShown()
            and cp
            and cp.point == "TOPLEFT"
            and cp.rel == f
            and cp.relPoint == "TOPRIGHT"
            and cp.x == 6
            and table.concat(order, ",") == "auction=Auction House,mail=Mailbox,vendor=Vendor,bank=Bank,guild=Guild Bank"
            and B.gutter == nil,
        "with the Activity window closed, five place tabs stand just off Inventory's right edge: Auction House, Mailbox, Vendor, Bank, Guild Bank"
    )
    check(
        A.tabs.buttons[1]:GetWidth() == ns.BagShared.ITEM_ICON
            and A.tabs.buttons[1]:GetHeight() == ns.BagShared.ITEM_ICON
            and A.tabs:GetParent() == f
            and rawget(A.tabs.buttons[1].glyph, "texture")
                == "Interface\\AddOns\\GoingForASong\\Media\\Places\\auction.png",
        "each place tab is a painted icon the size of an Inventory item icon, scaled with Inventory"
    )
    do
        local kept, factionWas = A.tabs, _G.UnitFactionGroup
        A.tabs, _G.UnitFactionGroup = nil, function()
            return "Horde"
        end
        A.buildTabs()
        check(
            rawget(A.tabs.buttons[5].glyph, "texture") == "Interface\\AddOns\\GoingForASong\\Media\\Places\\guild_h.png",
            "a Horde character's Guild Bank tab shows the Horde guild chest"
        )
        A.tabs:Hide()
        A.tabs, _G.UnitFactionGroup = kept, factionWas
    end
    check(
        not (B.search and (rawget(B.search, "anchors") or {})[1].rel == A.tabs),
        "Inventory's title bar has no Activity button"
    )
    local bankTab = A.tabs.buttons[4]
    bankTab:GetScript("OnClick")(bankTab)
    local s = A.state()
    check(
        s.open
            and s.view == "bank"
            and A.frame:IsShown()
            and A.tabs:IsShown()
            and A.tabs.lit == "bank"
            and A.tabs.buttons[4].lit:IsShown()
            and not A.tabs.buttons[1].lit:IsShown(),
        "clicking the Bank tab opens the Activity window on the bank, the column stays and only Bank is lit"
    )
    do
        local tp = (rawget(A.tabs, "anchors") or {})[1]
        check(
            tp
                and tp.point == "TOPLEFT"
                and tp.rel == A.frame
                and tp.relPoint == "TOPRIGHT"
                and tp.x == 6
                and A.tabs.on == "panel",
            "docked right and open, the place tabs hang on the panel's outer right edge"
        )
        A.frame.GetRight = function()
            return 1400
        end
        UIParent.GetRight = function()
            return 1410
        end
        A.placeTabs()
        tp = (rawget(A.tabs, "anchors") or {})[1]
        check(
            tp and tp.point == "TOPRIGHT" and tp.rel == A.frame and tp.relPoint == "TOPRIGHT" and A.tabs.tucked,
            "with no room past the panel's right edge, the place tabs tuck inside it"
        )
        A.frame.GetRight, UIParent.GetRight = nil, nil
        local sideWas = s.side
        s.side = "left"
        A.apply()
        tp = (rawget(A.tabs, "anchors") or {})[1]
        check(
            tp and tp.point == "TOPRIGHT" and tp.rel == A.frame and tp.relPoint == "TOPLEFT" and tp.x == -6,
            "docked left and open, the place tabs hang on the panel's outer left edge"
        )
        local la = A.frame.anchors and A.frame.anchors[1]
        check(
            la and la.point == "TOPRIGHT" and la.relPoint == "TOPLEFT" and la.rel == f and la.x == 0,
            "and the panel docks flush against Inventory, with no lane between"
        )
        A.tabs.buttons[4]:GetScript("OnClick")(A.tabs.buttons[4])
        check(s.open and s.view == "bank", "clicking the lit tab leaves the panel open")
        A.toggle()
        tp = (rawget(A.tabs, "anchors") or {})[1]
        check(
            tp and tp.point == "TOPRIGHT" and tp.rel == f and tp.relPoint == "TOPLEFT" and A.tabs.on == "inventory",
            "closed with a left dock, the tabs drop back beside Inventory on its left"
        )
        A.toggle()
        s.side = "top"
        A.apply()
        tp = (rawget(A.tabs, "anchors") or {})[1]
        check(
            tp and tp.rel == A.frame and tp.relPoint == "TOPRIGHT" and A.tabs.side == "right",
            "docked on top and open, the tabs hang on the panel's right edge"
        )
        s.side = sideWas
        A.apply()
    end
    local anchor = A.frame.anchors and A.frame.anchors[1]
    check(
        A.frame:IsShown()
            and s.docked
            and s.side == "right"
            and anchor
            and anchor.point == "TOPLEFT"
            and anchor.rel == f
            and anchor.relPoint == "TOPRIGHT"
            and A.frame.anchors[2]
            and A.frame.anchors[2].point == "BOTTOMLEFT"
            and A.frame.anchors[2].relPoint == "BOTTOMRIGHT",
        "the button opens the Activity panel docked on the right of Inventory the first time, sharing its top and bottom edges"
    )
    check(
        A.tabs:IsShown() and anchor.x == 0 and A.tabs.on == "panel",
        "while the Activity window is open the place tabs stay, on the panel's outer edge"
    )
    A.show("vendor")
    check(A.tabs.lit == "vendor" and A.tabs.side == "right", "switching place lights the new tab")
    A.frame.GetLeft = function()
        return 1400
    end
    A.frame.GetTop = function()
        return 900
    end
    A.frame.w, A.frame.h = 800, 600
    local top = A.frame.anchors and nil
    for _, child in ipairs(frames) do
        if child.parent == A.frame and child.scripts.OnDragStart then
            top = child
        end
    end
    top.scripts.OnDragStart(top, "RightButton")
    check(not s.docked and A.moving == "activity", "a right-drag on its title separates the panel")
    top.scripts.OnDragStop(top)
    check(
        not s.docked and s.pos and s.pos.left == 1400,
        "let go away from Inventory, it stays separated where it was put"
    )
    top.scripts.OnDragStart(top, "LeftButton")
    A.frame.GetLeft = function()
        return 1130
    end
    A.frame.GetTop = function()
        return 700
    end
    top.scripts.OnDragStop(top)
    check(s.docked and s.side == "right", "brought within 20 units of Inventory's edge, it snaps back docked")
    A.toggle()
    check(not A.frame:IsShown() and A.tabs:IsShown(), "closing the Activity window brings the place tabs back")
    A.state().view = "auction"
    A.state().sections.auction = "History"
    A.toggle()
    check(
        A.bodyTitle.text == "Auction House: History" and A.secRow:IsShown() and ns.auctionHistory.list.source ~= nil,
        "History opens from the clock icon, as a section of its place"
    )
    do
        local d = ns.db()
        local soldWas, postsWas, boughtWas = d.sold, GoingRate.API.GetPosts, d.bought
        d.bought = {}
        d.sold = { { t = time() - 60, itemID = 5, name = "Broken Fang", count = 5, total = 85, back = time() - 30 } }
        GoingRate.API.GetPosts = function()
            return {
                {
                    auctionId = 1,
                    itemId = 7,
                    itemName = "Copper Bar",
                    quantity = 18,
                    deposit = 60,
                    postedAt = time() - 90,
                },
            }
        end
        local invShown2 = f:IsShown()
        f:Show()
        A.state().sections.auction = "History"
        A.paintTabs()
        B.update()
        check(
            ns.auctionHistory.empty:IsShown(),
            "Auction: History shows no row for a posting until it sells, expires or is cancelled"
        )
        A.state().view, A.state().sections.vendor = "vendor", "History"
        A.paintTabs()
        B.update()
        local vrows = ns.vendorHistory.list.data or {}
        check(
            #vrows == 3
                and vrows[1].group
                and vrows[2].name:find("Broken Fang bought back", 1, true)
                and vrows[2].cells.profit == ns.Icons.cost(85)
                and vrows[3].cells.profit == ns.Icons.gain(85)
                and vrows[3].cells.count == "x5",
            "Vendor: History has the sale and its buyback as two lines"
        )
        local function heads(t, resizedWhileDrawing)
            if resizedWhileDrawing then
                local fired = false
                t.list.GetWidth = function(self)
                    if not fired then
                        fired = true
                        self:GetScript("OnSizeChanged")(self)
                    end
                    return Frame.GetWidth(self)
                end
            end
            t.data = t.data or {}
            B.drawInto(t)
            t.list.GetWidth = nil
            local out = {}
            for c, h in pairs(t.heads or {}) do
                out[#out + 1] = c .. "=" .. tostring(rawget(h, "text")) .. "@" .. tostring(rawget(h, "w"))
            end
            table.sort(out)
            return table.concat(out, " ")
        end
        for _, t in ipairs(B.targets) do
            local first = heads(t, true)
            check(
                first == heads(t),
                t.area .. ": a list laid out while it first draws gets its own columns, as on later draws"
            )
        end
        local countHead
        for _, h in pairs(ns.vendorHistory.list.heads or {}) do
            if rawget(h, "text") == "Count" then
                countHead = h
            end
        end
        check(
            countHead and rawget(countHead, "text") == "Count" and rawget(countHead, "w") >= 56,
            "History's Count header has room for its word"
        )
        local function runeRow()
            for _, r in ipairs(ns.vendorHistory.list.data or {}) do
                if r.itemID == 5 then
                    return r
                end
            end
        end
        local infoWas = C_Item.GetItemInfo
        C_Item.GetItemInfo = function(x)
            if tonumber(tostring(x):match("%d+")) == 5 then
                return nil
            end
            return infoWas(x)
        end
        B.update()
        C_Item.GetItemInfo = infoWas
        check(
            runeRow() and runeRow().icon == 133784 and ns.missingInfo,
            "a History row whose item info is not loaded yet is noted"
        )
        fire("GET_ITEM_INFO_RECEIVED")
        check(
            runeRow() and runeRow().icon ~= 133784 and runeRow().quality == 3,
            "and its icon and colour come in when the info arrives"
        )
        B.state().area = "gfas:history"
        B.update()
        local seen = {}
        for _, r in ipairs(B.data or {}) do
            if r.kind == "log" then
                seen[r.event and r.event.place or "none"] = true
            end
        end
        check(
            seen.vendor and seen.auction and seen.mail and not seen.none,
            "and Inventory's History shows every place's events together"
        )
        B.state().area = nil
        A.state().view = "auction"
        d.sold, GoingRate.API.GetPosts, d.bought = soldWas, postsWas, boughtWas
        if not invShown2 then
            f:Hide()
        end
    end
    do
        local H, GR = ns.auctionHistory, GoingRate.API
        local postsWas, buysWas = GR.GetPosts, GR.GetPurchases
        local posts, buys = {}, {}
        GR.GetPosts = function()
            return posts
        end
        GR.GetPurchases = function()
            return buys
        end
        local shownWas = f:IsShown()
        f:Show()
        A.state().view, A.state().sections.auction = "auction", "History"
        A.paintTabs()
        ns.updateBags()
        local D1 = "screen: History: The very first time: nothing recorded yet | "
        check(H.empty:IsShown() and H.empty.head:GetText() == "No history yet", D1 .. "says there is no history yet")
        check(H.empty.line:GetText() == "What you buy and sell here shows on this screen.", D1 .. "and what will show")
        do
            local _, seen = screenRules(D1 .. "rules")
            check(seen.screen.tab == "History" and seen.screen.state == "empty", D1 .. "readout says History, empty")
        end
        local now = time()
        posts[1] = {
            auctionId = 11,
            itemId = 7,
            itemName = "Iron Ore",
            quantity = 40,
            deposit = 20,
            postedAt = now - 3600,
            outcome = "sold",
            endedAt = now - 60,
            amountReceived = 3800,
        }
        posts[2] = {
            auctionId = 12,
            itemId = 1,
            itemName = "Sage's Sash",
            quantity = 1,
            deposit = 50,
            postedAt = now - 7200,
            outcome = "expired",
            endedAt = now - 120,
        }
        posts[3] = {
            auctionId = 13,
            itemId = 7,
            itemName = "Copper Bar",
            quantity = 5,
            deposit = 30,
            postedAt = now - 2 * 86400 - 100,
            outcome = "cancelled",
            endedAt = now - 2 * 86400,
        }
        buys[1] = {
            purchaseId = 1,
            itemId = 5,
            itemName = "Light Leather",
            quantity = 20,
            totalPaid = 600,
            purchasedAt = now - 300,
        }
        ns.updateBags()
        local D2 = "screen: History: Click the clock icon at the auction house: days are folded except today | "
        local data = H.list.data or {}
        check(
            data[1] and data[1].group and data[1].name == "Today" and not data[1].folded,
            D2 .. "today is open, first"
        )
        check(data[5] and data[5].group and data[5].folded and #data == 5, D2 .. "older days are folded")
        check(data[1].cells.profit == ns.Icons.gain(3800 - 50 - 600), D2 .. "each day shows its net")
        check(data[1].icon == false, D2 .. "a day row has no envelope icon")
        do
            local H2 = ns.auctionHistory
            local mark
            for _, r in ipairs(H2.list.rows or {}) do
                if r.rec == data[1] then
                    mark = rawget(r, "foldMark")
                end
            end
            check(
                mark and mark.dir == "down" and not data[1].name:find("^[%+%-] "),
                D2 .. "an open day shows the chevron pointing down, no typed plus or minus"
            )
        end
        check(
            data[2].name:find("Iron Ore sold", 1, true)
                and not data[2].name:find("Arrow", 1, true)
                and data[2].cells.count == "x40"
                and data[2].cells.profit == ns.Icons.gain(3800),
            D2 .. "a sale says sold, with its count and a green gain, no arrow"
        )
        check(
            data[3].name:find("Sage's Sash did not sell", 1, true) and data[3].cells.profit == ns.Icons.cost(50),
            D2 .. "an auction that did not sell costs its deposit"
        )
        check(
            data[4].name:find(" bought", 1, true) and data[4].cells.profit == ns.Icons.cost(600),
            D2 .. "a purchase says bought, with a red cost"
        )
        check(H.top.sums[1]:GetText() == "Sold  " .. ns.Icons.gain(3800), D2 .. "Sold total")
        check(H.top.sums[2]:GetText() == "Bought  " .. ns.Icons.cost(600), D2 .. "Bought total")
        check(
            H.top.sums[3]:GetText() == "Deposits not returned  " .. ns.Icons.cost(80),
            D2 .. "Deposits not returned counts expired and cancelled auctions"
        )
        do
            local rows, seen = screenRules(D2 .. "rules")
            local picks = {}
            for _, e in ipairs(rows) do
                if e.kind == "pick" then
                    picks[e.action or ""] = true
                end
            end
            check(
                seen.screen.state == "days" and picks.kind and picks.period,
                D2 .. "readout has the kind and period pick lists"
            )
        end
        check(
            H.kindPick.items[5] and H.kindPick.items[5].text and true,
            "the kind list has All Activity and four kinds"
        )
        H.kindPick.items[3]:GetScript("OnClick")(H.kindPick.items[3])
        ns.updateBags()
        check(
            #H.list.data == 2 and H.list.data[2].name:find("did not sell", 1, true),
            "the kind pick list shows only that kind"
        )
        H.kindPick.items[1]:GetScript("OnClick")(H.kindPick.items[1])
        H.filter:SetText("iron")
        ns.updateBags()
        check(#H.list.data == 2 and H.list.data[2].name:find("Iron Ore", 1, true), "the filter finds an item")
        H.filter:SetText("")
        local vendorSums = ns.vendorHistory.cfg.sumLines({}, 0)
        check(
            vendorSums[1] == "Sold  0" and #vendorSums == 2,
            "Vendor totals are Sold and Bought; no placeholder line for repairs"
        )
        ns.db().histFolded = nil
        GR.GetPosts, GR.GetPurchases = postsWas, buysWas
        if not shownWas then
            f:Hide()
        end
    end
    local invShown = f:IsShown()
    f:Show()
    A.state().sections.auction = "Buy"
    A.paintTabs()
    ns.buy.showStart()
    check(
        not A.bodyTitle:IsShown() and ns.buy.panel and ns.buy.start:IsVisible() and not ns.buy.list.frame:IsVisible(),
        "Auction: Buy opens on its start screen, not an empty results list"
    )
    do
        local b = ns.buy.box
        local _, rel, _, x = b:GetPoint(1)
        check(
            b:GetNumPoints() == 1 and b.hint:IsShown() and b.hint:GetText() ~= "" and rel == ns.buy.top and x == 0,
            "Buy's search box starts at the left edge with a hint"
        )
    end
    do
        local found = ns.buy.matchTypes("leath")
        check(
            found[1] == "Armor, Leather" and ns.buy.typeOf("Armor, Leather")[3] == 2,
            "Type is one flat list you can type into"
        )
        check(
            ns.buy.priceCoins[1].coin.texture == "Interface\\MoneyFrame\\UI-GoldIcon"
                and ns.buy.priceCoins[3].coin.texture == "Interface\\MoneyFrame\\UI-CopperIcon",
            "the price filter shows gold, silver and copper coins"
        )
    end
    do
        local ls = {
            { kind = "commodity", itemId = 7, quantity = 5, unitPrice = 48 },
            { kind = "commodity", itemId = 7, quantity = 30, unitPrice = 52, ownedQuantity = 10 },
        }
        local total, topPrice, got = ns.buy.cost(ls, 20)
        check(
            total == 5 * 48 + 15 * 52 and topPrice == 52 and got == 20,
            "buying 20 takes the cheapest first and skips your own listings"
        )
        local _, _, most = ns.buy.cost(ls, 99)
        check(most == 25, "and stops at what others have up")
        local below, units, low = ns.auctions.undercut({
            { unitPrice = 40, quantity = 3, listingCount = 2 },
            { unitPrice = 41, isMine = true, quantity = 1 },
            { unitPrice = 10, isBait = true, quantity = 1 },
            { unitPrice = 60, quantity = 9 },
        }, 47)
        check(below == 2 and units == 3 and low == 40, "an undercut counts listings under yours, not your own or bait")
        check(
            ns.auctions.timeLeft({ postedAt = 1000, durationHours = 8 }, 1000 + 3 * 3600) == "about 5 hours"
                and ns.auctions.timeLeft({ postedAt = 1000, durationHours = 2 }, 1000 + 3 * 3600)
                    == "ended or about to",
            "time left counts down from the post"
        )
        do
            local realAH = C_AuctionHouse
            C_AuctionHouse = {
                GetNumOwnedAuctions = function()
                    return 2
                end,
                GetOwnedAuctionInfo = function(i)
                    return i == 1 and { auctionID = 501, timeLeftSeconds = 7200 } or { auctionID = 502, timeLeft = 3 }
                end,
            }
            ns.auctions.readGameTimes(1000)
            C_AuctionHouse = realAH
            check(
                ns.auctions.timeLeft({ auctionId = 501 }, 1000 + 1800) == "about 1 hour"
                    and ns.auctions.timeLeft({ auctionId = 502 }, 1000) == "over 12 hours"
                    and ns.auctions.timeLeft({ auctionId = 503 }, 1000) == "not known yet",
                "time left comes from the game's own auctions when Going Rate has no duration"
            )
        end
        local api = GoingRate.API
        local was = { api.GetMyAuctions, api.GetLatestListings }
        api.GetMyAuctions = function()
            return {
                {
                    auctionId = 9,
                    itemId = 7,
                    itemName = "Linen Cloth",
                    quantity = 40,
                    unitPrice = 47,
                    postedAt = time() - 3600,
                    durationHours = 8,
                },
            }
        end
        api.GetLatestListings = function()
            return { observedAt = time() - 60, tiers = { { unitPrice = 44, quantity = 45, listingCount = 3 } } }
        end
        A.state().sections.auction = "Auctions"
        A.paintTabs()
        B.update()
        local rows = ns.auctions.list.data or {}
        local ahTop = ns.auctions.top
        local D = "screen: Auction House: Auctions, Click the Auctions tab | "
        check(#rows == 1 and rows[1].cells.profit == ns.Icons.cost(3), D .. "undercut is one red amount with a minus")
        check(rows[1].tipLine == "Lowest: " .. ns.Icons.coins(44), D .. "the lowest price is in the row tooltip")
        check(rows[1].icon ~= nil and rows[1].cells.vendor == ns.Icons.coins(47), D .. "item icon and coin prices")
        check(rows[1].button.icon == "cancel" and not rows[1].button.enabled, D .. "Cancel is an icon, greyed away")
        do
            local hit
            for _, h in pairs(ns.auctions.list.headHits or {}) do
                hit = hit or h
            end
            if hit then
                hit:GetScript("OnEnter")(hit)
            end
            check(
                hit and table.concat(tipLines, " "):find("A tick means nobody is below you", 1, true),
                D .. "the Undercut header explains the tick and not checked"
            )
        end
        check(
            ahTop.head:GetText() == "1 auction up, worth " .. ns.Icons.coins(1786) .. " after the auction house cut"
                and ahTop.checked:GetText():find("1 of 1 undercut", 1, true),
            D .. "totals line and checked line"
        )
        check(
            ahTop.cancelNext.main
                and ahTop.cancelNext.count:GetText() == "1"
                and ahTop.cancelNext.tipTitle == "Cancel Next Undercut (1 Left)",
            D .. "Cancel Next Undercut is the main button with how many are left"
        )
        check(
            ahTop.check.alpha == 0.45 and ahTop.check.why == "At the auction house.",
            D .. "Check Undercuts greyed away"
        )
        check(
            ns.auctions.foot:GetText() == "Cancelled items come back by mail.",
            D .. "footer says where cancelled items go"
        )
        ns.auctions.filter:SetText("zzz")
        ns.auctions.filter:GetScript("OnTextChanged")(ns.auctions.filter)
        check(#(ns.auctions.list.data or {}) == 0, D .. "the filter narrows the list")
        ns.auctions.filter:SetText("")
        ns.auctions.filter:GetScript("OnTextChanged")(ns.auctions.filter)
        api.GetLatestListings = function()
            return { observedAt = time() - 60, tiers = { { unitPrice = 50, quantity = 5, listingCount = 1 } } }
        end
        B.update()
        check(
            (ns.auctions.list.data or {})[1].cells.profit == ns.Icons.CHECK,
            D .. "a green check when yours is lowest"
        )
        api.GetMyAuctions = function()
            return {}
        end
        B.update()
        check(
            ns.auctions.emptyHead:IsShown()
                and ns.auctions.emptyHead:GetText() == "No auctions up"
                and ns.auctions.emptyLine:GetText() == "Post from the Sell tab."
                and not ns.auctions.top:IsShown(),
            "screen: Auction House: Auctions, The very first time, or with nothing posted | headline and one line"
        )
        api.GetMyAuctions, api.GetLatestListings = was[1], was[2]
        A.state().sections.auction = "Buy"
        A.paintTabs()
        local asked
        api.FindStored = function(q, fn)
            asked = q
            fn({
                {
                    item = 7,
                    itemId = 7,
                    itemName = "Linen Cloth",
                    itemString = "item:7",
                    lowestUnitPrice = 50,
                    observedAt = time() - 7200,
                },
            }, { matchCount = 3, unnamedCount = 2 })
            return true
        end
        local BY = ns.buy
        local F = "screen: Auction House: Buy, "
        SaibaSelloutDB.buyRecent, SaibaSelloutDB.buyLists = {}, {}
        BY.box:SetText("")
        BY.showStart()
        local D1 = F .. "The very first time: no recent searches and no lists yet | "
        check(
            BY.start:IsVisible()
                and BY.start.title:GetText() == "Search the auction house"
                and BY.start.firstRecent:IsShown()
                and BY.start.firstRecent:GetText() == "Type a name and press Enter. Your searches will show here to run again."
                and BY.start.firstLists:IsShown()
                and BY.start.firstLists:GetText() == "No lists yet. Save a search to keep it.",
            D1 .. "headline, first-time line and no-lists line"
        )
        check(not BY.filters:IsShown() and not BY.listsBtn:IsShown(), D1 .. "no filters and no Lists icon yet")
        do
            local seenRows, seenIcons = screenRules(D1 .. "rules")
            check(
                seenIcons.screen.state == "empty"
                    and seenIcons.screen.place == "AuctionHouse"
                    and seenIcons.screen.tab == "Buy",
                D1 .. "readout says place, tab and state empty"
            )
            check(#seenRows > 10 and (seenIcons.buy or seenIcons.newList), D1 .. "the screen dump reads the Buy screen")
        end
        BY.search()
        check(
            asked == nil and BY.status:GetText() == "Type a name or pick a type." and BY.start:IsShown(),
            "away, an empty search stays on the start screen and asks for words or a type"
        )
        BY.box:SetText("lin")
        BY.search()
        local st = BY.status:GetText()
        local D3 = F
            .. "Type a search and press Enter: filters stay visible, results fill the height, click a row to buy on the right | "
        check(
            asked
                and asked.text == "lin"
                and #BY.results == 1
                and BY.results[1].cells.ah[2] == "seen 2h 0m ago"
                and st:find("Prices from the last scan, 2h 0m ago. 1 of 3 shown", 1, true)
                and st:find("no name yet", 1, true),
            "away, Buy reads Going Rate's stored prices, with their age, a count and the unnamed note"
        )
        check(
            BY.filters:IsShown() and BY.listsBtn:IsShown() and BY.saveBtn:IsShown() and not BY.start:IsShown(),
            D3 .. "filters, Lists and Save To List show after a search"
        )
        check(
            BY.results[1].icon ~= nil and BY.results[1].cells.ah[1] == ns.Icons.coins(50),
            D3 .. "item icon and coin price on each row"
        )
        B.update()
        check(BY.list.frame:IsVisible() and BY.list.labels.ah == "Price Each", D3 .. "full-height results list")
        BY.results[1].onClick(BY.results[1])
        check(
            BY.panel.head:GetText():find("2h 0m ago", 1, true)
                and BY.panel.buyBtn.alpha == 0.45
                and BY.panel.buyBtn.main
                and BY.panel.buyBtn.why == "At the auction house.",
            D3 .. "a pick shows that price, the Buy icon is the main button, greyed away"
        )
        do
            local seenRows, seenIcons = screenRules(D3 .. "rules")
            check(
                seenIcons.screen.state == "results"
                    and seenIcons.screen.place == "AuctionHouse"
                    and seenIcons.screen.tab == "Buy",
                D3 .. "readout says place, tab and state results"
            )
            check(#seenRows > 10 and (seenIcons.buy or seenIcons.newList), D3 .. "the screen dump reads the Buy screen")
        end
        check(BY.recent()[1].text == "lin", "a search is remembered in Recent searches")
        BY.box:SetText("")
        BY.box:GetScript("OnTextChanged")(BY.box, true)
        local D2 = F .. "Arrive at the auction house: Buy opens on its start screen | "
        check(BY.start:IsShown() and not BY.filters:IsShown(), "clearing the search box goes back to the start screen")
        check(
            BY.start.recentHead:IsShown()
                and BY.start.chips[1]:IsShown()
                and BY.start.chips[1].text:GetText() == "lin"
                and not BY.start.firstRecent:IsShown(),
            D2 .. "recent searches are listed to run again"
        )
        for i = 1, 40 do
            BY.remember({ text = "s" .. i })
        end
        check(#BY.recent() == 30, D2 .. "recent searches keep the last 30")
        SaibaSelloutDB.buyRecent = { { text = "lin" } }
        BY.start.newList:GetScript("OnClick")()
        local D5 = F .. "Open a saved list, or click New List and name it in place | "
        check(
            BY.start.naming:IsShown() and BY.start.naming.hint:GetText() == "Enter to save",
            D5 .. "New List names in place"
        )
        BY.start.naming:SetText("Cooking")
        BY.start.naming:GetScript("OnEnterPressed")(BY.start.naming)
        local cooking = BY.lists()[1]
        check(cooking and cooking.name == "Cooking" and not BY.start.naming:IsShown(), D5 .. "Enter saves the list")
        BY.apply({ text = "Giant Egg", exact = true })
        check(BY.addToList(cooking, BY.current()), "Save To List adds the search with its filters")
        BY.apply({ text = "Zesty Clam Meat", exact = true, maxPrice = 120 })
        BY.addToList(cooking, BY.current())
        BY.apply({ text = "cheese", typeKey = "Consumables, Food" })
        BY.addToList(cooking, BY.current())
        check(not BY.addToList(cooking, BY.current()), "the same search is not saved twice")
        BY.box:SetText("")
        BY.showStart()
        BY.openList = cooking
        BY.paintStart()
        check(
            BY.start.rows[1].text:GetText() == "Cooking"
                and BY.start.rows[1].sub:GetText() == "3 searches"
                and BY.start.rows[2].sub:GetText() == "exact"
                and BY.start.rows[3].sub:GetText() == "exact, up to " .. ns.Icons.coins(120)
                and BY.start.rows[4].sub:GetText() == "Consumables, Food"
                and BY.start.searchAll:IsShown(),
            D5 .. "an open list shows each search and what narrows it, with Search All"
        )
        do
            local seenRows, seenIcons = screenRules(D5 .. "rules")
            check(
                seenIcons.screen.state == "list"
                    and seenIcons.screen.place == "AuctionHouse"
                    and seenIcons.screen.tab == "Buy",
                D5 .. "readout says place, tab and state list"
            )
            check(#seenRows > 10 and (seenIcons.buy or seenIcons.newList), D5 .. "the screen dump reads the Buy screen")
        end
        local whereWas, searchWas, listWas = ns.where, api.Search, api.GetListings
        ns.where = function()
            return "auction"
        end
        asked = nil
        local queries = {}
        api.Search = function(q, fn)
            asked = q
            queries[#queries + 1] = q
            fn({
                { item = 7, itemId = 7, itemName = "Linen Cloth", quantity = 35, lowestUnitPrice = 48, itemLevel = 5 },
                { item = 8, itemId = 8, itemName = "Dear Cloth", quantity = 1, lowestUnitPrice = 500, itemLevel = 5 },
            }, true)
            return true
        end
        api.GetListings = function(_, fn)
            fn(ls, "ready")
            return true
        end
        A.onUpdate()
        check(
            BY.mode == "start",
            F .. "Arrive at the auction house: Buy opens on its start screen | arriving opens the start screen"
        )
        BY.apply({ text = "linen", typeKey = "Trade Goods", maxPrice = 100 })
        BY.search()
        local res = BY.results
        check(
            asked
                and asked.text == "linen"
                and asked.categories[1].classId == 7
                and #res == 1
                and res[1].cells.count == "35",
            "at the auction house, Search asks Going Rate with the words and type, and the price limit trims the rows"
        )
        res[1].onClick(res[1])
        BY.panel.qty:SetValue(20)
        check(
            BY.order
                and BY.order.kind == "commodity"
                and BY.order.quantity == 20
                and BY.order.top == 52
                and BY.panel.buyBtn.alpha == 1,
            "picking one reads its listings, and Buy is ready for 20 at up to 52c each"
        )
        check(
            BY.panel.tiers[1].takes:GetText() == "5 of 5"
                and BY.panel.tiers[2].takes:GetText() == "15 of 20"
                and BY.panel.tiers[1].price:GetText() == ns.Icons.coins(48)
                and BY.panel.total:GetText() == "Total " .. ns.Icons.coins(5 * 48 + 15 * 52),
            D3 .. "the Buy column shows the price tiers it takes from and the total"
        )
        BY.picked.requiredLevel = 99
        BY.paintPanel()
        check(
            BY.panel.req:GetText():find("Requires level 99 (you are", 1, true),
            D3 .. "the Buy column says the level needed"
        )
        check(
            BY.panel.buyBtn.tipTitle == "Buy" and not BY.panel.bidBtn:IsShown(),
            D3 .. "Buy is an icon; no Bid for a commodity"
        )
        local popped
        local popWas = StaticPopup_Show
        StaticPopup_Show = function(which, text)
            popped = which .. ":" .. tostring(text)
        end
        StaticPopupDialogs = StaticPopupDialogs or {}
        BY.askBuy()
        check(
            popped and popped:find("GOINGFORASONG_BUY:Buy 20 Linen Cloth for", 1, true),
            "Buy asks once before paying"
        )
        StaticPopup_Show = popWas
        BY.setBid(12345)
        check(
            BY.bidAmount() == 12345
                and BY.panel.coins[1].eb.text == "1"
                and BY.panel.coins[2].eb.text == "23"
                and BY.panel.coins[3].eb.text == "45",
            "a bid is three coin steppers: gold, silver and copper"
        )
        local D4 = F .. "Right-click an item in Inventory while on Buy: it is searched by exact name | "
        BY.searchItem({ name = "Silk Cloth" })
        check(
            asked.text == "Silk Cloth"
                and asked.exactMatch == true
                and BY.exactTick:GetChecked()
                and not asked.categories,
            D4 .. "Exact Name is ticked by itself and the filters are cleared"
        )
        queries = {}
        api.Search = function(q, fn)
            queries[#queries + 1] = q
            if #queries == 2 then
                BY.stop()
            end
            fn({ { item = 7, itemId = 7, itemName = q.text, quantity = 3, lowestUnitPrice = 10 } }, true)
            return true
        end
        local D6 = F .. "Click Search All on a list: results come grouped by search | "
        BY.searchAll(cooking)
        check(
            #queries == 2 and BY.results[1].group and BY.results[1].name == "Giant Egg" and BY.results[3].group,
            D6 .. "Stop keeps the results so far, grouped under each search"
        )
        check(BY.listTitle:GetText() == "Cooking" and not BY.saveBtn:IsShown(), D6 .. "the list name heads the results")
        queries = {}
        api.Search = function(q, fn)
            queries[#queries + 1] = q
            if #queries == 2 then
                check(
                    BY.stopBtn:IsShown() and BY.status:GetText() == "Searching 2 of 3.",
                    D6 .. "Stop shows while searches run, with how far along"
                )
            end
            fn({ { item = 7, itemId = 7, itemName = q.text, quantity = 3, lowestUnitPrice = 10 } }, true)
            return true
        end
        BY.searchAll(cooking)
        check(#queries == 3 and #BY.results == 6 and not BY.stopBtn:IsShown(), D6 .. "every search in the list runs")
        do
            local seenRows, seenIcons = screenRules(D6 .. "rules")
            check(
                seenIcons.screen.state == "list"
                    and seenIcons.screen.place == "AuctionHouse"
                    and seenIcons.screen.tab == "Buy",
                D6 .. "readout says place, tab and state list"
            )
            check(#seenRows > 10 and (seenIcons.buy or seenIcons.newList), D6 .. "the screen dump reads the Buy screen")
        end
        ns.where, api.Search, api.GetListings = whereWas, searchWas, listWas
        A.state().sections.auction = "Buy"
    end
    do
        A.state().view, A.state().sections.vendor = "vendor", "Settings"
        A.paintTabs()
        local v = A.settings.vendor
        local sec = v.sections[1]
        check(
            #v.sections == 2
                and sec.title == "Selling"
                and v.sections[2].title == "History"
                and v.frame:IsVisible()
                and not A.bodyTitle:IsShown(),
            "Vendor: Settings holds the Selling and History settings"
        )
        local gray
        for _, it in ipairs(sec.widgets) do
            if it.row.check == "grayOn" then
                gray = it.w.check
            end
        end
        ns.db().opts.grayOn = true
        v.paint()
        check(gray and gray.checked, "with the same rows as the cog, showing what is set")
        do
            local F = "screen: Settings: Click the gear icon at the auction house: only this place's settings | "
            A.state().view, A.state().sections.auction = "auction", "Settings"
            A.paintTabs()
            local av = A.settings.auction
            local titles = {}
            for i, sc in ipairs(av.sections) do
                titles[i] = sc.title
            end
            check(
                table.concat(titles, ", ") == "Posting, Recommendations, Bait Listings, History"
                    and av.frame:IsVisible(),
                F .. "only this place's boxes, in order"
            )
            local bait = av.sections[3]
            check(
                not bait.body:IsShown()
                    and bait.summary:IsShown()
                    and bait.summary:GetText() == "4 settings, folded"
                    and bait.head.text:GetText():find("advanced", 1, true),
                F .. "Bait Listings starts folded and is marked advanced"
            )
            bait.head:GetScript("OnClick")(bait.head)
            check(bait.body:IsShown() and not bait.summary:IsShown(), F .. "a click on its title unfolds it")
            bait.head:GetScript("OnClick")(bait.head)
            local clear
            for _, it in ipairs(av.sections[4].widgets) do
                if it.row.clear == "auction" then
                    clear = it.w
                end
            end
            local API = GoingRate.API
            local previewWas, clearWas = API.PreviewClear, API.Clear
            local cleared = {}
            API.PreviewClear = function(o)
                return o.kind == "own" and { ownAuctions = 2 } or { purchases = 1, bids = 0 }
            end
            API.Clear = function(o)
                cleared[#cleared + 1] = o.kind .. ":" .. tostring(o.character)
            end
            check(
                clear and clear.label:GetText() == "Clear auction history",
                F .. "Clear History is a trash icon in the History box"
            )
            clear.clear:GetScript("OnClick")(clear.clear)
            check(
                #cleared == 0 and clear.label:GetText() == "Clear 2 auctions and 1 purchase? Click again",
                F .. "the first click asks in place, saying what goes"
            )
            clear.clear:GetScript("OnClick")(clear.clear)
            check(
                #cleared == 2
                    and cleared[1]:find("^own:")
                    and cleared[2]:find("^purchases:")
                    and not cleared[1]:find("nil"),
                F .. "the second click clears this character's auctions and purchases"
            )
            check(clear.label:GetText() == "Clear auction history", F .. "and the row reads as before")
            API.PreviewClear, API.Clear = previewWas, clearWas
            do
                local _, seen = screenRules(F .. "rules")
                check(
                    seen.screen.tab == "Settings" and seen.clearHistory and seen.allSettings,
                    F .. "readout has the trash and All Settings icons"
                )
            end
            av.all:GetScript("OnClick")(av.all)
            check(ns.settingsPanel and ns.settingsPanel:IsShown(), F .. "All Settings opens the full list")
            ns.settingsPanel:Hide()
            local vclear
            for _, it in ipairs(v.sections[2].widgets) do
                if it.row.clear == "vendor" then
                    vclear = it.w
                end
            end
            local wipeWas, wiped = ns.bags.clearHistory, false
            ns.bags.clearHistory = function()
                wiped = true
            end
            vclear.clear:GetScript("OnClick")(vclear.clear)
            check(
                vclear.label:GetText():find("^Clear %d+ sales? and %d+ purchases?%? Click again$") and not wiped,
                "vendor Clear History asks once too"
            )
            vclear.clear:GetScript("OnClick")(vclear.clear)
            check(wiped, "and clears the vendor history on the second click")
            ns.bags.clearHistory = wipeWas
            A.state().view, A.state().sections.vendor = "vendor", "Settings"
            A.paintTabs()
        end
        local cog = ns.settingsPanelBuild()
        cog.layout()
        local heads, reset = {}, nil
        for _, sc in ipairs(ns.SETTINGS) do
            heads[sc.title] = sc.head:IsShown()
            for _, it in ipairs(sc.widgets) do
                if it.w.button then
                    reset = it.w.button
                end
            end
        end
        check(
            heads.Selling == false
                and heads.Posting == false
                and heads.Mail == false
                and heads.Window ~= false
                and reset,
            "the cog keeps Inventory, window and general settings, and gains Reset Window Layout"
        )
        local st = A.state()
        st.docked, st.side, st.size = false, "left", { w = 900, h = 700 }
        reset.scripts.OnClick(reset)
        check(
            st.docked and st.size == nil and st.pos == nil and st.side ~= "left",
            "Reset Window Layout docks the Activity panel beside Inventory again at its first size"
        )
        A.state().view, A.state().sections.mail = "mail", "Inbox"
        A.paintTabs()
        ns.updateBags()
        local ibTop = ns.inbox.top
        check(
            (
                ns.inbox.empty:IsShown()
                or (ibTop:IsVisible() and ibTop.collectAll.alpha == 0.45 and ibTop.collectAll.why == "At the mailbox.")
            ) and A.banner.text.text:find("^Your mail as last seen"),
            "away, the Inbox is the mail as last seen, with Collect All greyed"
        )
        check(A.banner.when.text == "never seen on this character", "an inbox never read says so")
        ssd.inboxAt = time() - 3 * 3600
        A.paintTabs()
        check(A.banner.when.text == "as last seen 3h 0m ago", "and one read before is dated by that read")
        ssd.inboxAt = nil
    end
    if not invShown then
        f:Hide()
    end
    A.state().view = "bank"
    A.toggle()
    A.toggle()
    check(A.bodyTitle.text == "Bank" and not A.secRow:IsShown(), "and the bank has none")
    local bank = ns.bank.frame
    check(
        bank
            and ns.bank.hosted
            and bank.parent == ns.bank.hosted
            and bank.parent.parent == A.body
            and bank:IsShown()
            and not A.bodyTitle:IsShown(),
        "today's Bank window fills the Bank tab, opened as last seen when away"
    )
    do
        local K, G = ns.bank, ns.guild
        local sideAt = (rawget(K.side, "anchors") or {})[1]
        local searchAt = (rawget(K.search, "anchors") or {})[1]
        local sortAt = (rawget(K.sortBtn, "anchors") or {})[1]
        check(
            K.titleTop:GetParent() == A.header
                and not K.closeButton:IsShown()
                and not K.titleLine:IsShown()
                and not K.titleText:IsShown()
                and searchAt
                and searchAt.rel == K.titleTop
                and searchAt.relPoint == "RIGHT"
                and K.search:GetWidth() == 150
                and sideAt
                and sideAt.y == -1,
            "in the Activity window the bank's controls join the top row: no second title row, no second Close, no name for your own bank"
        )
        check(
            sortAt and sortAt.rel == (K.bagBtn or K.search),
            "left to right: Switch Character, Sort Items, Bags, search"
        )
        check(
            G.titleTop and G.titleTop:GetParent() == A.header and G.freeText:GetParent() == G.guildFoot,
            "the guild bank's controls join the top row too, and its slot line goes to the footer"
        )
    end
    do
        local K = ns.bank
        local function nameRoom(width)
            K.fitColumns(width)
            local taken, shown = 0, {}
            for _, col in ipairs(K.COLS) do
                local w = K.colW(col)
                taken = taken + w
                if w > 0 then
                    shown[#shown + 1] = col[1]
                    check(w >= col[3], "in the Activity window the bank's " .. col[1] .. " column keeps its full width")
                end
            end
            return width - taken, table.concat(shown, ",")
        end
        local room, shown = nameRoom(410)
        check(
            room >= 170 and not shown:find("tags", 1, true),
            "in the Activity window the bank list keeps room for item names, dropping Tags first (shows "
                .. shown
                .. ")"
        )
        room, shown = nameRoom(900)
        check(room >= 170 and shown:find("tags", 1, true), "with room to spare every bank column shows")
    end
    A.toggle()
    bank:Hide()
    do
        local whereWas, shownWas = ns.where, f:IsShown()
        f:Show()
        ns.where = function()
            return "vendor"
        end
        B.update()
        local s2 = A.state()
        check(
            s2.open
                and A.autoOpened
                and A.frame:IsShown()
                and s2.view == "vendor"
                and s2.sections.vendor == "Buy"
                and not A.bodyTitle:IsShown()
                and not B.sideButtons[1].name:find("Vendor"),
            "arriving at a vendor opens the Activity panel on Vendor: Buy, and Inventory stays the bag list"
        )
        s2.sections.vendor = "Buyback"
        A.paintTabs()
        check(ns.vendorReturns.top:IsVisible() and not A.bodyTitle:IsShown(), "Buyback shows when that tab is picked")
        B.update()
        check(s2.sections.vendor == "Buyback", "a repaint at the vendor keeps the section picked")
        ns.where = function()
            return nil
        end
        B.update()
        check(not s2.open and not A.frame:IsShown(), "leaving the vendor closes the panel it opened")
        ns.where = whereWas
        if not shownWas then
            f:Hide()
        end
    end
    local shownWas = f:IsShown()
    f:Show()
    B.update()
    check(
        B.viewPick and B.viewPick:IsShown() and B.viewPick.text.text == "All Items" and B.viewPick.arrow.dir == "down",
        "Inventory's sidebar starts with the View pick list, its name alone and the column's arrow"
    )
    local rowNames = {}
    for _, b in ipairs(B.sideButtons or {}) do
        if b:IsShown() then
            rowNames[b.name] = true
        end
    end
    check(
        not rowNames["All Items"]
            and not rowNames["Recent Items"]
            and not rowNames["Auto-Sell"]
            and not rowNames["History"]
            and rowNames["Categories"],
        "its views and the old pinned areas leave the rows; Categories follow"
    )
    check(B.historyBtn == nil, "Inventory's footer has no History button; History is in the Activity window")
    for _, it in ipairs(B.viewPick.items) do
        if it.text.text == "Cheapest" then
            it.scripts.OnClick(it)
        end
    end
    local mr = B.makeRoomPanel
    check(
        B.state().area == "gfas:cheapest"
            and mr
            and mr:IsShown()
            and mr.title.text == "Cheapest"
            and mr.parent == B.frame,
        "Cheapest is a View: the destroy-first list fills the item list"
    )
    B.state().area = nil
    B.update()
    check(not mr:IsShown(), "leaving Cheapest gives the list back")
    if B.foldAll and B.foldAll:IsShown() then
        local dir = B.foldAll.chev.dir
        B.foldAll.scripts.OnClick(B.foldAll)
        check(B.foldAll.chev.dir ~= dir, "one arrow folds or unfolds every category with sub-categories")
        B.foldAll.scripts.OnClick(B.foldAll)
    end
    do
        local st = B.state()
        local keep = { size = st.size, rail = st.rail, hidden = st.hiddenCols, opened = st.newDesignOpened }
        st.size, st.rail, st.hiddenCols, st.newDesignOpened = nil, nil, nil, nil
        UIParent.w = 1365
        ns.db().activity = nil
        A.applied = nil
        A.sync()
        A.toggle()
        check(
            st.size
                and st.size.w == 600
                and st.size.h == 560
                and st.rail
                and st.hiddenCols.tags
                and st.hiddenCols.profit
                and not st.hiddenCols.vendor,
            "the first time on a screen too narrow for both at full size, Inventory opens compact with the sidebar as a rail"
        )
        check(A.state().size and A.state().size.h == 560, "and the Activity panel beside it 560 high")
        A.toggle()
        st.size, st.rail, st.hiddenCols, st.newDesignOpened = keep.size, keep.rail, keep.hidden, keep.opened
        B.compactOpen = nil
        UIParent.w = 2560
    end
    if not shownWas then
        f:Hide()
    end
    f.GetLeft, f.GetTop = nil, nil
    UIParent.w, UIParent.h = screenWas[1], screenWas[2]
    ns.db().activity = nil
end

do
    local B, A, f = ns.bags, ns.activity, ns.bags.frame
    local whereWas, shownWas = ns.where, f:IsShown()
    local here
    ns.where = function()
        return here
    end
    f:Show()
    B.update()
    local st = B.state()
    st.area = "gfas:recent"
    here = "auction"
    B.update()
    check(st.area == "gfas:auction", "at the auction house Inventory shows its Auction view")
    local names = {}
    for _, it in ipairs(B.viewPick.items or {}) do
        names[#names + 1] = it.text and it.text.text or ""
    end
    check(table.concat(names, ","):find("Auction", 1, true), "the View list offers Auction")
    here = nil
    B.update()
    check(st.area == "gfas:recent", "leaving puts back the view from before")
    here = "auction"
    B.update()
    st.area = "gfas:protected"
    here = nil
    B.update()
    check(st.area == "gfas:protected", "a view picked during the visit is left alone")
    here = "auction"
    B.update()
    local s = A.state()
    s.open, s.view, s.sections.auction = true, "auction", "Sell"
    st.area = "gfas:recent"
    A.sync()
    A.paintTabs()
    check(
        A.bodyTitle:IsShown()
            and A.bodyTitle:GetText() == "Nothing Queued For Auction"
            and A.bodyNote:GetText() == "Click an item in Inventory, or its auction button, to load it here.",
        "screen: Auction House: Sell, Click the Sell tab with nothing queued | gold headline and one line"
    )
    here = nil
    B.update()
    ns.where = whereWas
    st.area = nil
    if not shownWas then
        f:Hide()
    end
end

do
    local A, o = ns.activity, ns.db().opts
    local openWas = A.state().open
    check(o.hideGameAuction == true, "Hide the game's auction window is on by default")
    local row
    for _, sec in ipairs(ns.SETTINGS) do
        for _, r in ipairs(sec.rows) do
            if r.check == "hideGameAuction" then
                row = r
                row.place = sec.place
            end
        end
    end
    check(
        row and row.place == "auction" and row.label == "Hide the game's auction window",
        "its setting is with the auction settings"
    )
    fire("AUCTION_HOUSE_SHOW")
    check(
        AuctionHouseFrame:IsShown() and rawget(AuctionHouseFrame, "alpha") == 0,
        "the game's auction window is made invisible, still open"
    )
    check(ns.where() == "auction", "and the auction house still counts as open")
    A.state().open = true
    A.state().view = "auction"
    A.sync()
    A.gameButton:GetScript("OnClick")(A.gameButton)
    check(
        rawget(AuctionHouseFrame, "alpha") == 1 and not A.frame:IsShown(),
        "Show the game's window brings the game's auction window back"
    )
    fire("AUCTION_HOUSE_CLOSED")
    check(rawget(AuctionHouseFrame, "alpha") == 1 and A.gameVisit == nil, "closing puts it back to normal")
    o.hideGameAuction = false
    fire("AUCTION_HOUSE_SHOW")
    check(rawget(AuctionHouseFrame, "alpha") == 1, "with its setting off the game's window shows")
    o.hideGameAuction = true
    A.applyGames()
    check(rawget(AuctionHouseFrame, "alpha") == 0, "turning it on hides the open window")
    local api, started, state = GoingRate.API, {}, nil
    api.StartScan = function(kind)
        started[#started + 1] = kind
        if #started > 1 then
            return false, "a full scan is allowed in 15 minutes", 900
        end
        state = { kind = kind, doneCount = 0, totalCount = 200 }
        return true
    end
    api.GetScanState = function()
        return state
    end
    api.GetLastScan = function()
        return { fullAt = time() }
    end
    A.state().view, A.state().sections.auction = "auction", "Buy"
    A.paintTabs()
    local scan = A.scanButton
    check(
        scan:IsShown() and scan.iconKey == "fullScan" and scan.progress:GetText() == "",
        "at the auction house the header has the Full Scan icon"
    )
    local hidden, hideWas = 0, GameTooltip.Hide
    GameTooltip.Hide = function()
        hidden = hidden + 1
    end
    scan:GetScript("OnClick")(scan)
    GameTooltip.Hide = hideWas
    check(hidden == 1, "starting a full scan takes its tooltip down")
    check(
        started[1] == "full" and scan.progress:GetText() == "0%" and rawget(scan, "enabled") == false,
        "Full scan starts Going Rate's full scan and shows its progress"
    )
    state.doneCount = 100
    for _, fn in ipairs(gr.listeners) do
        fn()
    end
    check(scan.progress:GetText() == "50%", "progress follows Going Rate")
    state = nil
    for _, fn in ipairs(gr.listeners) do
        fn()
    end
    check(scan.progress:GetText() == "" and rawget(scan, "enabled") == true, "and it is ready again when the scan ends")
    scan:GetScript("OnClick")(scan)
    check(
        scan.why == "Not started: a full scan is allowed in 15 minutes.",
        "a refused scan keeps Going Rate's reason for the tooltip"
    )
    A.state().sections.auction = "Sell"
    A.paintTabs()
    check(scan:IsShown(), "Full scan is on every Auction tab, not only Buy")
    fire("AUCTION_HOUSE_CLOSED")
    A.paintTabs()
    check(not scan:IsShown() and rawget(scan, "why") == false, "away from the auction house it is gone")
    api.StartScan, api.GetScanState, api.GetLastScan = nil, nil, nil
    A.state().open = openWas
    A.sync()
end

do
    fire("AUCTION_HOUSE_SHOW")
    ns.scan()
    local before = #ns.entries
    local infoWas = C_Item.GetItemInfo
    C_Item.GetItemInfo = function(x)
        if tonumber(tostring(x):match("%d+")) == 1 then
            return nil
        end
        return infoWas(x)
    end
    ns.scan()
    C_Item.GetItemInfo = infoWas
    local robe
    for _, e in ipairs(ns.entries) do
        if e.itemID == 1 then
            robe = e
        end
    end
    check(
        #ns.entries == before and robe and robe.vendorUnit == 13,
        "an item whose info is loading again keeps its last entry, so the list does not go partial"
    )

    local e = ns.readSlot(0, 1)
    gr.looks["1"] = {
        itemID = 1,
        state = "ready",
        attempt = 1,
        observedAt = time(),
        tiers = { { unitPrice = 90, quantity = 1, isMine = false } },
    }
    grNotify()
    local unit, rec = ns.readSlot(0, 1).liveUnit, ns.recommendation(ns.readSlot(0, 1))
    check(unit ~= nil, "a checked item is grouped by its price")
    for _, state in ipairs({ "checking", "waiting", "failed", "checking" }) do
        gr.looks["1"] = { itemID = 1, state = state, attempt = 1 }
        grNotify()
        local again = ns.readSlot(0, 1)
        check(
            again.liveUnit == unit and ns.recommendation(again) == rec,
            "while its check is " .. state .. " an item keeps its last price and its group"
        )
    end

    local api, scanState, refreshes = GoingRate.API, { kind = "full", doneCount = 0, totalCount = 10 }, 0
    local changedWas = ns.priceChanged
    ns.priceChanged = function()
        refreshes = refreshes + 1
    end
    api.GetScanState = function()
        return scanState
    end
    local checksBefore = #(gr.checks or {})
    ns.checkPrice(e, true)
    check(#(gr.checks or {}) == checksBefore, "no price check is forced while a full scan runs")
    grNotify()
    grNotify()
    check(refreshes == 0, "price answers during a full scan do not redraw Inventory")
    scanState = nil
    ns.priceTick()
    check(refreshes == 1, "one redraw follows once the scan ends")
    ns.priceTick()
    check(refreshes == 1, "and only one")
    ns.priceChanged, api.GetScanState = changedWas, nil
    gr.looks["1"] = nil
    fire("AUCTION_HOUSE_CLOSED")
end

do
    local saved = {}
    for line in io.lines("GoingForASong.toc") do
        for name in (line:match("^## SavedVariables[%w]*: (.+)") or ""):gmatch("[%w_]+") do
            saved[name] = true
        end
    end
    local surface = {}
    for k in pairs(_G) do
        local ours = type(k) == "string" and (k:find("^GoingForASong") or k:find("GOINGFORASONG") or saved[k])
        if ours and not globalsBeforeLoad[k] then
            surface[k] = true
        end
    end
    for k in pairs(GoingForASongDebug or {}) do
        surface["GoingForASongDebug." .. k] = true
    end
    for k in pairs(SlashCmdList) do
        surface["SlashCmdList." .. k] = true
    end
    for fn in io.open("Bindings.xml"):read("*a"):gmatch("([%w_]+)%(%)") do
        check(type(_G[fn]) == "function", "the key binding's " .. fn .. " is a global function")
    end
    local listed = {}
    for line in io.lines("tests/public_surface.txt") do
        listed[line] = true
        check(surface[line], "public name " .. line .. " is still there")
    end
    for k in pairs(surface) do
        check(listed[k], "new public name " .. k .. " is listed in tests/public_surface.txt")
    end
end

local function compareSnapshot(path, lines)
    if os.getenv("GFAS_WRITE_SNAPSHOT") then
        local out = io.open(path, "w")
        out:write(table.concat(lines, "\n"), "\n")
        out:close()
        return
    end
    local want = {}
    for line in io.lines(path) do
        want[#want + 1] = line
    end
    local shown = 0
    for i = 1, math.max(#want, #lines) do
        if want[i] ~= lines[i] and shown < 5 then
            shown = shown + 1
            check(false, path .. " line " .. i .. ": want " .. tostring(want[i]) .. " got " .. tostring(lines[i]))
        end
    end
end

if ns.bags.state().area ~= "gfas:protected" then
    ns.bags.state().area = "gfas:protected"
    ns.bags.update()
end
if ns.bags.viewPick then
    ns.bags.viewPick:SetValue(ns.bags.state().area)
end

do
    local function holder(f)
        return rawget(f, "parent") or rawget(f, "owner")
    end
    local function windowOf(f, roots)
        local depth = 0
        while f do
            if roots[f] then
                return roots[f], depth
            end
            f, depth = holder(f), depth + 1
        end
    end
    local function plain(v)
        if type(v) == "string" then
            return (v:gsub("%d", "#"):gsub("\n", "/"))
        end
        if type(v) == "number" or type(v) == "boolean" or v == nil then
            return tostring(v)
        end
        return type(v)
    end
    local function brief(f)
        if not f then
            return "-"
        end
        return tostring(rawget(f, "kind") or "region") .. ":" .. plain(rawget(f, "text"))
    end
    local function describe(f, window, depth)
        local anchors = {}
        for _, a in ipairs(rawget(f, "anchors") or {}) do
            anchors[#anchors + 1] = table.concat({
                tostring(a.point),
                type(a.rel) == "table" and brief(a.rel) or tostring(a.rel),
                tostring(a.relPoint),
                plain(a.x),
                plain(a.y),
            }, ",")
        end
        local scripts = {}
        for k in pairs(rawget(f, "scripts") or {}) do
            scripts[#scripts + 1] = k
        end
        table.sort(scripts)
        return table.concat({
            window,
            depth,
            tostring(rawget(f, "kind") or "region"),
            tostring(rawget(f, "template") or ""),
            tostring(rawget(f, "w")) .. "x" .. tostring(rawget(f, "h")),
            plain(rawget(f, "text")),
            plain(rawget(f, "texture")),
            table.concat(anchors, ";"),
            table.concat(scripts, ","),
        }, " | ")
    end
    local roots = {}
    for _, name in ipairs({
        "GoingForASongBags",
        "GoingForASongBank",
        "GoingForASongGuildBank",
        "GoingForASongActivity",
        "GoingForASongActivityButton",
        "GoingForASongSettingsPanel",
    }) do
        if _G[name] then
            roots[_G[name]] = name
        end
    end
    local byFile = { inventory = {}, activity = {}, settings = {} }
    for _, f in ipairs(frames) do
        local window, depth = windowOf(f, roots)
        if window then
            local lines = window:find("^GoingForASongActivity") and byFile.activity
                or window == "GoingForASongSettingsPanel" and byFile.settings
                or byFile.inventory
            lines[#lines + 1] = describe(f, window, depth)
        end
    end
    for _, lines in pairs(byFile) do
        table.sort(lines)
    end
    compareSnapshot("tests/windows_snapshot.txt", byFile.inventory)
    compareSnapshot("tests/activity_snapshot.txt", byFile.activity)
    compareSnapshot("tests/settings_snapshot.txt", byFile.settings)
end

do
    local A = ns.activity
    local s = A.state()
    local openWas, viewWas, secWas = s.open, s.view, s.sections.auction
    local bagsWas = ns.bags.frame:IsShown()
    ns.setBagsShown(true)
    fire("AUCTION_HOUSE_SHOW")
    A.show("auction", "Buy")
    local shownRows, seen = screenRules("screen: The window and the panel")
    do
        local R = ns.Readout
        local W = "screen: The window and the panel | "
        check(R.encode("a;b=c%") == "a%3Bb%3Dc%25", "readout percent-encodes ; = and %")
        check(
            R.money(ns.Icons.cost(12345)) == -12345 and select(2, R.money(ns.Icons.gain(5))) == "gain",
            "readout reads signed copper from money text"
        )
        check(
            R.placesLine()
                :find("^places: AuctionHouse=built; Mailbox=built; Vendor=built; Bank=built; GuildBank=built", 1)
                and R.placesLine():find("Frame=built", 1, true)
                and R.placesLine():find("History=built; Settings=built", 1, true),
            "the places line says which places are built"
        )
        local tabRow, pickRow, headerRow
        for _, e in ipairs(shownRows) do
            if e.action == "tab:Sell" then
                tabRow = e
            elseif e.action == "place" then
                pickRow = e
            elseif e.action == "history" then
                headerRow = e
            end
        end
        check(
            tabRow and tabRow.kind == "button" and tabRow.name == "Tab2",
            W .. "tab buttons carry tab:<Tab> and a stable name"
        )
        check(pickRow == nil and A.placePick == nil, W .. "the top row has no place pick list; the tabs pick the place")
        check(headerRow and headerRow.name == "HeaderHistory", W .. "header icons have stable names")
        GoingForASongFrames[tabRow.name]:GetScript("OnClick")(GoingForASongFrames[tabRow.name])
        check(s.sections.auction == "Sell", W .. "a tab button switches tabs when clicked from code")
        A.show("auction", "Buy")
        local lines = R.screen()
        check(lines[1]:find("^build: commit=dev; designVersion=1798879138%-6a8b"), "the build line comes first")
        local openInv = R.inventory()
        s.open = false
        A.sync()
        local inv = R.inventory()
        s.open = true
        A.sync()
        check(
            lines[2]:find(
                "placeTabsShown=yes; placeTabLit=AuctionHouse; placeTabsSide=right; placeTabsTucked=no; placeTabsOn=panel",
                1,
                true
            ),
            "the screen line says the tabs show with the panel, which is lit and which side they are on"
        )
        check(
            lines[2]:find("; minWidth=%d+; minHeight=%d+;"),
            "the screen line says the place's minimum width and height"
        )
        local openTabs = 0
        for _, l in ipairs(openInv) do
            if l:find("action=open", 1, true) then
                openTabs = openTabs + 1
            end
        end
        check(openTabs == 5, "with the Activity window open, the inventory readout still has the place tabs")
        local tabs = 0
        for _, l in ipairs(inv) do
            if l:find("action=open", 1, true) then
                tabs = tabs + 1
            end
        end
        check(
            tabs == 5 and inv[#inv]:find("^end: elements=%d+$") and lines[2]:find("placeTabsShown=", 1, true),
            "the inventory readout has the five place tabs and an end line; the screen line says if they show"
        )
        local printed = {}
        local printWas = print
        print = function(l)
            printed[#printed + 1] = l
        end
        SlashCmdList.GOINGFORASONG("debug places")
        print = printWas
        check(#printed == 1 and printed[1]:find("places: ", 1, true), "/gfas debug places prints one line")
    end
    for _, key in ipairs({ "history", "settings", "gameWindow", "close" }) do
        check(seen[key], "screen: The window and the panel | header has the " .. key .. " icon")
    end
    local labels = {}
    for _, c in ipairs(A.PLACES) do
        labels[#labels + 1] = c[2]
    end
    check(
        table.concat(labels, ",") == "Auction House,Mailbox,Vendor,Bank,Guild Bank",
        "screen: The window and the panel | place pick list offers the places"
    )
    local wide = A.frame:GetWidth()
    A.show("auction", "Sell")
    local narrow, sellMin = A.frame:GetWidth(), A.minSize()
    A.show("auction", "Auctions")
    check(
        narrow < wide and narrow == math.max(300, sellMin) and wide == 640 and A.frame:GetWidth() == wide,
        "screen: The window and the panel | narrow on Sell, one wide width elsewhere"
    )
    A.show("mail", "Inbox")
    check(A.frame:GetWidth() == wide, "screen: The window and the panel | the mailbox uses the same wide width")
    A.show("auction", "Buy")
    A.historyButton:GetScript("OnClick")(A.historyButton)
    check(
        s.sections.auction == "History" and A.historyButton.lit:IsShown(),
        "screen: The window and the panel | the clock opens History and lights"
    )
    A.historyButton:GetScript("OnClick")(A.historyButton)
    check(
        s.sections.auction == "Buy" and not A.historyButton.lit:IsShown(),
        "screen: The window and the panel | a second click goes back to the tab"
    )
    A.settingsButton:GetScript("OnClick")(A.settingsButton)
    check(
        s.sections.auction == "Settings" and A.settingsButton.lit:IsShown(),
        "screen: The window and the panel | the gear opens Settings"
    )
    A.settingsButton:GetScript("OnClick")(A.settingsButton)
    A.closeButton:GetScript("OnClick")(A.closeButton)
    check(not A.frame:IsShown() and not s.open, "screen: The window and the panel | the X closes the panel")
    local textures = {}
    for key, def in pairs(ns.Icons.LIST) do
        check(
            not textures[def[1]],
            "one icon, one action: " .. key .. " shares its texture with " .. tostring(textures[def[1]])
        )
        textures[def[1]] = key
    end
    fire("AUCTION_HOUSE_CLOSED")
    s.open, s.view, s.sections.auction = openWas, viewWas, secWas
    ns.setBagsShown(bagsWas)
    A.sync()
end

do
    local A, B = ns.activity, ns.bags
    local s = A.state()
    local openWas, viewWas, secWas = s.open, s.view, s.sections.auction
    local bagsWas = B.frame:IsShown()
    ns.setBagsShown(true)
    fire("AUCTION_HOUSE_SHOW")
    local e = ns.entries[1]
    local d = ns.db()
    local queueWas = ns.Logic.queueOf(d, e.itemID)
    ns.Logic.setQueue(d, e.itemID, "auction")
    A.show("auction", "Sell")
    B.update()
    ns.postRefresh()
    local D = "screen: Auction House: Sell, Click an item in Inventory while on Sell | "
    local p = ns.PostPanel and ns.Post.current and ns.Post.current() and A.frame
    check(p ~= nil, D .. "an item is loaded to post")
    screenRules("screen: Auction House: Sell, Click an item in Inventory while on Sell")
    local keys = {}
    for _, f in ipairs(frames) do
        if rawget(f, "iconKey") and f:IsVisible() then
            keys[f.iconKey] = f
        end
    end
    check(
        keys.skip and keys.vendor and keys.mail and keys.max and keys.checkAgain,
        D .. "Skip, Vendor, Mail, Max and Check Again are icons"
    )
    check(
        keys.post and keys.post.text:GetText() == "Post" and keys.post.main and keys.post.glyph,
        D .. "Post keeps its word with the gavel and is the main button"
    )
    check(
        A.frame:GetWidth() == math.max(300, (A.minSize())),
        D .. "the panel is narrow on Sell, as narrow as its top row allows"
    )
    ns.Logic.setQueue(d, e.itemID, queueWas)
    fire("AUCTION_HOUSE_CLOSED")
    s.open, s.view, s.sections.auction = openWas, viewWas, secWas
    ns.setBagsShown(bagsWas)
    A.sync()
end

do
    local F = "screen: Icons and their tooltips: "
    local DRAWN = {
        "Collect AllTakes everything that can be collected. Cash on Delivery is left alone.",
        "CollectTakes everything in this group.",
        "Collect MatchingTakes only the mail the filter shows.",
        "PayPays the amount asked and takes the items. Asks once before paying.",
        "ReturnSends this mail back to the sender.",
        "StopStops after the current mail. Nothing already done is undone.",
        "ContinueCarries on from where it stopped.",
        "Send AllSends every person's mail. Items with no person are skipped.",
        "SendSends this person's mail only.",
        "New MailStarts a mail to a new person.",
        "ListsBack to your saved lists and recent searches.",
        "New ListStarts a list. Name it in place.",
        "Save To ListAdds this search, with its filters, to a list.",
        "Search AllRuns every search in this list.",
        "BuyBuys the amount shown from the cheapest listings. Asks once before paying.",
        "Check UndercutsAsks the auction house whether anyone is below your prices.",
        "Cancel Next UndercutCancels your next undercut auction. The number is how many are left.",
        "Full ScanReads every auction for prices. Inventory holds still while it runs.",
        "PostPuts this item up at the price and quantity above.",
        "MaxSets the quantity to everything above the amount you keep.",
        "PinKeeps this item at the top at every vendor that sells it.",
        "UnpinTakes this item out of Pinned.",
        "RefillBuys every pinned item up to its Keep On Hand amount.",
        "Refill On OpeningWhen on, the refill happens by itself each time a vendor opens, within your spending limit.",
        "Repair For AuctionRepairs the damaged items you have queued to auction. Asks once before paying.",
        "Buy BackBuys this item back for what the vendor paid you.",
        "Check AgainAsks the auction house for this item's listings now.",
        "SkipLeaves this item queued and loads the next.",
        "VendorTakes this item off the auction queue and queues it to sell at the next vendor.",
        "MailTakes this item off the auction queue and queues it to mail at the next mailbox.",
        "Edit LetterOpens the subject, message and gold or Cash on Delivery for that mail, in place.",
        "HistoryShows what happened at this place, by day.",
        "SettingsShows the settings for this place.",
        "All SettingsOpens the full settings list.",
        "Clear HistoryDeletes the recorded history. Asks once in place.",
    }
    local built = {}
    for _, def in pairs(ns.Icons.LIST) do
        built[def[2] .. def[3]] = true
    end
    for _, line in ipairs(DRAWN) do
        check(built[line], F .. "Every icon, its header and its description | " .. line)
    end
    local b = ns.Icons.button(UIParent, "collectAll")
    tipLines = {}
    b:GetScript("OnEnter")(b)
    check(
        tipLines[1] == "Collect All"
            and tipLines[2] == "Takes everything that can be collected. Cash on Delivery is left alone.",
        F
            .. "Hover an icon: the header is its name, the description says what pressing it does | header then description"
    )
end
do
    local found = {}
    local toc = assert(io.open("GoingForASong.toc"))
    for line in toc:lines() do
        local file = line:gsub("\r", "")
        if not file:find("^#") and file:find("%.lua$") then
            local f = assert(io.open(file))
            local n = 0
            for code in f:lines() do
                n = n + 1
                for _, pattern in ipairs({ '"([^"]*)"', "'([^']*)'", "%[%[(.-)%]%]" }) do
                    for text in code:gmatch(pattern) do
                        if text:find("%f[%w]COD%f[%W]") then
                            found[#found + 1] = file .. ":" .. n
                        end
                    end
                end
            end
            f:close()
        end
    end
    toc:close()
    check(#found == 0, "no shipped string says COD; it is Cash on Delivery: " .. table.concat(found, ", "))
end
do
    local missing = {}
    local toc = assert(io.open("GoingForASong.toc"))
    for line in toc:lines() do
        local file = line:gsub("\r", "")
        if not file:find("^#") and file:find("%.lua$") then
            local f = assert(io.open(file))
            for path in f:read("*a"):gmatch('"Interface\\\\AddOns\\\\GoingForASong\\\\([^"]+)"') do
                local rel = path:gsub("\\\\", "/")
                local found = io.open(rel) or io.open(rel .. ".tga") or io.open(rel .. ".blp")
                if found then
                    found:close()
                else
                    missing[#missing + 1] = file .. ": " .. rel
                end
            end
            f:close()
        end
    end
    toc:close()
    check(#missing == 0, "every texture the addon names is in the addon: " .. table.concat(missing, ", "))
end
do
    local byLower, clashes = {}, {}
    local list = assert(io.popen("git ls-files"))
    for path in list:lines() do
        local dir = ""
        for part in path:gmatch("[^/]+") do
            dir = dir == "" and part or (dir .. "/" .. part)
            local key = dir:lower()
            if byLower[key] and byLower[key] ~= dir then
                clashes[#clashes + 1] = byLower[key] .. " / " .. dir
            end
            byLower[key] = byLower[key] or dir
        end
    end
    list:close()
    check(#clashes == 0, "no two paths differ only by letter case: " .. table.concat(clashes, ", "))
end
do
    local A = ns.activity
    local seen, dupes = {}, {}
    for _, b in ipairs({ A.historyButton, A.settingsButton, A.gameButton, A.scanButton }) do
        local t = rawget(b.glyph, "texture")
        if seen[t] then
            dupes[#dupes + 1] = b.tipTitle
        end
        seen[t] = true
        check(b.tipBelow, "the " .. b.tipTitle .. " tooltip opens just under its icon")
    end
    check(#dupes == 0, "History, Settings, Show The Game's Window and Full Scan each have their own icon")
    local close = A.closeButton
    check(
        close.label and close.label.text == "\195\151" and close.tipTitle == "Close" and close.tipBelow,
        "the top row's Close is the same plain X as Inventory's, with its tooltip"
    )
    close:GetScript("OnEnter")(close)
    local ownerAnchor = rawget(GameTooltip, "owner")
    check(
        ownerAnchor == nil or ownerAnchor == "ANCHOR_NONE",
        "and its tooltip is placed by the icon, not the game's default"
    )
end
do
    local A, B = ns.activity, ns.bags
    local s = A.state()
    local keep = { s.docked, s.side, s.view, s.open, s.sizes, s.sections.auction, B.resizeTo }
    local f = A.frame
    local sizer
    for _, child in ipairs(frames) do
        if child.parent == f and child.scripts.OnMouseUp and child.scripts.OnDoubleClick then
            sizer = child
        end
    end
    local resized
    B.resizeTo = function(w, h)
        resized = { w = w, h = h }
    end
    local function drag(w, h)
        f.w, f.h, resized = w, h, nil
        sizer.scripts.OnMouseUp(sizer)
    end
    s.docked, s.side, s.view, s.open, s.sizes = false, nil, "bank", true, nil
    A.sync()
    drag(800, 650)
    check(
        s.sizes.bank.w == 800 and s.sizes.bank.h == 650 and ns.db().activity.sizes.bank.w == 800,
        "undocked, a dragged size is saved for the place, in the saved variables, so it comes back after a reload"
    )
    s.view = "vendor"
    A.apply()
    check(f:GetWidth() == 640, "a wide Bank does not make the Vendor wide: the Vendor keeps its own 640 default")
    s.view = "bank"
    A.apply()
    check(f:GetWidth() == 800 and f:GetHeight() == 650, "going back to the Bank restores its size")
    drag(200, 650)
    check(
        s.sizes.bank.w == ns.bags.frame.minW + 2,
        "the narrowest the Bank goes is what the hosted bank window needs, inside the panel's border"
    )
    s.view, s.sections.auction = "auction", "Sell"
    drag(200, 600)
    check(
        s.sizes["auction:Sell"].w == math.max(300, (A.minSize())),
        "Sell keeps its own width, no narrower than its top row needs"
    )
    s.view, s.docked, s.side = "bank", true, "right"
    drag(900, 500)
    check(
        resized and resized.h == 500 and s.sizes.bank.w == 900 and s.sizes.bank.h == 650,
        "docked beside Inventory, dragging the height resizes Inventory to match; the width stays the place's own"
    )
    s.side = "top"
    drag(1000, 420)
    check(
        resized and resized.w == 1000 and s.sizes.bank.w == 900 and s.sizes.bank.h == 420,
        "docked above or below, dragging the width resizes Inventory to match; the height stays the place's own"
    )
    local line = ns.Readout.screenLine()
    check(
        line:find("savedSizes=", 1, true) and line:find("sizeKey=bank", 1, true),
        "the readout reports the size key and the saved sizes"
    )
    sizer.scripts.OnDoubleClick(sizer)
    check(s.sizes.bank == nil, "double-clicking the grip resets the place's size")
    s.docked, s.side, s.view, s.open, s.sizes, s.sections.auction, B.resizeTo =
        keep[1], keep[2], keep[3], keep[4], keep[5], keep[6], keep[7]
    A.sync()
end
do
    local A, B = ns.activity, ns.bags
    local closes = { A.closeButton, B.closeButton, ns.settingsPanel and ns.settingsPanel.close }
    local sameClose = #closes == 3
    for _, c in ipairs(closes) do
        sameClose = sameClose and c:GetWidth() >= 24 and c:GetHeight() >= 24 and rawget(c, "label") ~= nil
    end
    check(sameClose, "every window's close is the same plain cross with a 24px click area")
    local boxes = {
        ns.auctionHistory.filter,
        ns.vendorHistory.filter,
        ns.mailPage.filter,
        ns.inbox.filter,
        ns.auctions.filter,
        ns.vendorShop.sale.filter,
        ns.buy.box,
        B.search,
    }
    local sameBox, hints = true, {}
    for _, b in ipairs(boxes) do
        local hint = b and b.hint:GetText() or ""
        hints[#hints + 1] = hint
        sameBox = sameBox and rawget(b, "clear") ~= nil and hint ~= "" and not hint:find("%.")
    end
    check(
        sameBox,
        "every search box has the same look, a clear cross and a hint with no dots: " .. table.concat(hints, " | ")
    )
    local f = ns.auctions.filter
    f:SetText("Linen")
    check(f:GetText() == "Linen" and not rawget(f, "numeric"), "the Auctions filter takes letters, not only digits")
    f:SetText("")
    local pick = ns.auctionHistory.kindPick
    check(pick.arrow and pick.arrow.dir == "down" and pick.arrow.Point, "a dropdown shows the chevron, not a letter")
    local lines = {}
    local realAdd = GameTooltip.AddLine
    GameTooltip.AddLine = function(self, t, ...)
        lines[#lines + 1] = t
        return realAdd(self, t, ...)
    end
    B.closeButton:GetScript("OnEnter")(B.closeButton)
    GameTooltip.AddLine = realAdd
    check(lines[1] == "Close" and lines[2] and lines[2] ~= "", "a tooltip has a header and a description")
end
do
    local A = ns.activity
    local s = A.state()
    local keep = { s.view, s.open, s.sections.auction }
    local function leftOf(b)
        local _, rel = b:GetPoint(1)
        return rel
    end
    check(
        leftOf(A.settingsButton) == A.closeButton
            and leftOf(A.historyButton) == A.settingsButton
            and leftOf(A.gameButton) == A.historyButton,
        "header icons from the right: Close, Settings, History, then place-only icons"
    )
    s.open, s.view = true, "bank"
    A.sync()
    A.paintTabs()
    check(
        rawget(A.historyButton, "shown") ~= false and rawget(A.historyButton, "alpha") == 0.45 and A.historyButton.why,
        "where History does not apply it is dimmed with the reason, not removed"
    )
    s.view, s.sections.auction = "auction", "Buy"
    A.sync()
    local on, off
    for _, b in ipairs(A.secTabs) do
        if b.name == "Buy" then
            on = b
        elseif b.name then
            off = b
        end
    end
    check(
        on and on.active:IsShown() and rawget(on.active, "h") == 2 and off and not off.active:IsShown(),
        "the selected tab has a 2px accent line; others do not"
    )
    check(rawget(A.historyButton, "alpha") == 1, "History is lit again where it applies")
    check(
        ns.Icons.gain(5):find("^|cff78d088%+")
            and ns.Icons.gain(5):find("|r$")
            and ns.Icons.cost(5):find("^|cffe06060%-")
            and ns.Icons.cost(5):find("|r$"),
        "a gain is a green plus and green amount, a cost a red minus and red amount"
    )
    s.view, s.open, s.sections.auction = keep[1], keep[2], keep[3]
    A.sync()
end
do
    local Layout = dofile("tests/layout.lua")
    local A = ns.activity
    local s = A.state()
    local keep = { s.open, s.view, s.docked, s.sizes, s.sections.auction, s.sections.mail, s.sections.vendor }
    local function nameOf(r)
        local bits = {}
        local p = r
        for _ = 1, 4 do
            if not p or p == A.frame then
                break
            end
            local text = rawget(p, "text")
            bits[#bits + 1] = (rawget(p, "objType") or rawget(p, "kind") or "Frame")
                .. (type(text) == "string" and ("'" .. text:sub(1, 24) .. "'") or "")
            p = Frame.GetParent(p)
        end
        return table.concat(bits, " in ")
    end
    local getW, getH, getSW = Frame.GetWidth, Frame.GetHeight, Frame.GetStringWidth
    local function measured(L)
        Frame.GetWidth = function(self)
            local rc = not rawget(self, "w") and L.rect(self)
            return rawget(self, "w") or (rc and rc.right - rc.left) or 100
        end
        Frame.GetHeight = function(self)
            local rc = not rawget(self, "h") and L.rect(self)
            return rawget(self, "h") or (rc and rc.bottom - rc.top) or 400
        end
    end
    local function paintAt(w, h)
        for _ = 1, 2 do
            measured(Layout.new(A.frame, { left = 0, top = 0, right = w, bottom = h }))
            A.paintTabs()
            for _, t in ipairs(ns.bags.targets or {}) do
                ns.bags.drawInto(t)
            end
            for _, r in ipairs(Layout.shownUnder(frames, A.frame)) do
                local sized = r.scripts and rawget(r, "scripts").OnSizeChanged
                if sized then
                    sized(r, r:GetWidth(), r:GetHeight())
                end
            end
        end
        Frame.GetWidth, Frame.GetHeight = getW, getH
        return Layout.new(A.frame, { left = 0, top = 0, right = w, bottom = h })
    end
    local function topItems()
        local list = {}
        for _, b in ipairs(A.secTabs) do
            list[#list + 1] = b
        end
        for _, b in ipairs({
            A.closeButton,
            A.settingsButton,
            A.historyButton,
            A.gameButton,
            A.scanButton,
            A.awaySlot.tag,
            A.banner.tag,
            A.banner.text,
            A.banner.when,
            A.banner.close,
        }) do
            list[#list + 1] = b
        end
        return list
    end
    local function checkPlace(view, tab)
        local where = view .. (tab and (" " .. tab) or "")
        s.open, s.view, s.docked, s.sizes = true, view, false, {}
        if tab then
            s.sections[view] = tab
        end
        s.sizes[(A.sizeKey(s))] = { w = 1, h = 1 }
        A.sync()
        local w, h = A.frame:GetWidth(), A.frame:GetHeight()
        local minW, minH = A.minSize()
        check(w == minW and h == minH, "layout: " .. where .. " | a saved size below the minimum is raised to it")
        local L = paintAt(w, h)
        local shown, outside = {}, {}
        for _, r in ipairs(Layout.shownUnder(frames, A.frame)) do
            shown[r] = true
            local rc = L.rect(r)
            if rc and (rc.left < -0.5 or rc.right > w + 0.5 or rc.top < -0.5 or rc.bottom > h + 0.5) then
                outside[#outside + 1] = nameOf(r)
            end
        end
        check(
            #outside == 0,
            "layout: " .. where .. " | at its minimum size nothing reaches past the panel: " .. (outside[1] or "")
        )
        local top, hits = topItems(), {}
        for i = 1, #top do
            for j = i + 1, #top do
                local ra = shown[top[i]] and L.rect(top[i])
                local rb = shown[top[j]] and L.rect(top[j])
                if ra and rb and Layout.overlap(ra, rb) then
                    hits[#hits + 1] = nameOf(top[i]) .. " / " .. nameOf(top[j])
                end
            end
        end
        check(#hits == 0, "layout: " .. where .. " | nothing in the top row or banner overlaps: " .. (hits[1] or ""))
    end
    Frame.GetStringWidth = Layout.textWidth
    for _, v in ipairs(A.VIEWS) do
        for _, t in ipairs(v.sections or { false }) do
            checkPlace(v.key, t or nil)
        end
    end
    Frame.GetStringWidth = getSW
    check(rawget(A.frame, "clips") == true, "layout: the Activity panel clips what it holds to its own edges")
    local bounds = rawget(A.frame, "bounds")
    local minW, minH = A.minSize()
    check(
        bounds and bounds[1] == minW and bounds[2] == minH,
        "layout: the resize grip stops at the place's minimum size"
    )
    local dd
    for _, f in ipairs(frames) do
        if rawget(f, "menu") and rawget(f, "choices") then
            dd = f
        end
    end
    check(
        dd and rawget(dd.menu, "parent") == UIParent,
        "layout: dropdown menus open outside the panel so its clipping never cuts them"
    )
    s.open, s.view, s.docked, s.sizes = keep[1], keep[2], keep[3], keep[4]
    s.sections.auction, s.sections.mail, s.sections.vendor = keep[5], keep[6], keep[7]
    A.sync()
end
do
    local A, H = ns.activity, ns.Skin.HEADER
    local s = A.state()
    local keep = { s.open, s.view, s.sections.auction }
    local allowed = { [H.ICON] = true, [H.BOX] = true, [H.CLOSE] = true }
    local invIcon
    for _, f in ipairs(frames) do
        if Frame.GetParent(f) == ns.bags.titleTop and rawget(f, "icon") and rawget(f, "label") then
            invIcon = invIcon or rawget(f, "w")
        end
    end
    check(invIcon == H.ICON, "header: Inventory's header icons use the shared icon size")
    for _, v in ipairs(A.VIEWS) do
        s.open, s.view = true, v.key
        s.sections[v.key] = v.tabs and v.tabs[#v.tabs] or nil
        A.sync()
        local odd = {}
        local controls = { A.closeButton, A.settingsButton, A.historyButton, A.gameButton, A.scanButton, A.awaySlot }
        for _, b in ipairs(A.secTabs) do
            controls[#controls + 1] = b
        end
        for _, c in ipairs(controls) do
            if not allowed[rawget(c, "h")] then
                odd[#odd + 1] = tostring(rawget(c, "h"))
            end
            if rawget(c, "iconKey") and rawget(c, "iconKey") ~= "close" and rawget(c, "w") ~= H.ICON then
                odd[#odd + 1] = c.iconKey .. " is " .. tostring(rawget(c, "w"))
            end
        end
        check(
            #odd == 0,
            "header: " .. v.key .. " | every Activity top-row control has a shared header height: " .. (odd[1] or "")
        )
        check(
            rawget(A.closeButton, "w") == rawget(ns.bags.closeButton or A.closeButton, "w")
                and rawget(A.closeButton, "h") == H.CLOSE,
            "header: " .. v.key .. " | Close is the same size as Inventory's Close"
        )
    end
    local bc = A.banner.close
    check(
        rawget(bc, "label") ~= nil
            and rawget(bc, "w") == H.CLOSE
            and bc.tipTitle == "Hide Away Banner"
            and bc.tipText:find("Away tag", 1, true),
        "header: the Away banner's close is the shared plain cross, with its own tooltip"
    )
    s.open, s.view, s.sections.auction = keep[1], keep[2], keep[3]
    A.sync()
end
do
    local boxes = {
        { ns.bags.search, true, "Inventory" },
        { ns.buy.box, false, "Buy" },
        { ns.auctions.box or ns.auctions.filter, false, "Auctions" },
        { ns.auctionHistory.filter, false, "History" },
    }
    for _, b in ipairs(boxes) do
        local box, clears, name = b[1], b[2], b[3]
        if box then
            local was = box:GetText()
            box:SetText("linen")
            box:GetScript("OnEscapePressed")(box)
            check(
                (box:GetText() == "") == clears,
                "escape: "
                    .. name
                    .. (clears and " | Escape clears the search" or " | Escape keeps the text and only drops focus")
            )
            box:SetText(was)
        else
            check(false, "escape: " .. name .. " | box found")
        end
    end
end
if os.getenv("GFAS_LIST_SCREENS") then
    print("screens checked: " .. table.concat(SCREEN_RAN, "; "))
end
print(fails == 0 and "ok" or (fails .. " failures"))
os.exit(fails == 0 and 0 or 1)
