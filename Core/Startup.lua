local _, ns = ...
local Logic = ns.Logic
local db = ns.db

local function recordOutsideSales(old)
    if not old then
        return
    end
    local now = time()
    for _, n in ipairs(Logic.newBuybacks(old, ns.buyback)) do
        if n.itemID then
            local own = Logic.findOwnSale(db(), n.itemID, n.qty, now)
            if own then
                own.claimed = true
            else
                local quality = select(3, C_Item.GetItemInfo(n.link or n.itemID))
                local category = ns.classifyForSold({ link = n.link, itemID = n.itemID })
                Logic.addSold(db(), {
                    t = now,
                    session = ns.session,
                    itemID = n.itemID,
                    link = n.link,
                    name = n.name,
                    quality = quality or 1,
                    icon = n.icon,
                    count = n.qty or 1,
                    total = n.price or 0,
                    how = "Other",
                    claimed = true,
                    category = category,
                })
            end
        end
    end
end

local function hookBuyback()
    if ns.buybackHooked or not _G.BuybackItem then
        return
    end
    ns.buybackHooked = true
    hooksecurefunc("BuybackItem", function(index)
        local rec = ns.buyback and ns.buyback[index]
        if rec and rec.itemID then
            Logic.markBuyback(db(), rec.itemID, rec.qty, time())
        end
    end)
end

local function hookBuy()
    if ns.buyHooked or not (_G.BuyMerchantItem and GetMerchantItemInfo) then
        return
    end
    ns.buyHooked = true
    hooksecurefunc("BuyMerchantItem", function(index, quantity)
        local name, _, price, stack = GetMerchantItemInfo(index)
        local itemID = GetMerchantItemID and GetMerchantItemID(index)
        if not itemID then
            return
        end
        stack = math.max(1, stack or 1)
        local count = quantity or stack
        Logic.addBought(db(), {
            t = time(),
            itemID = itemID,
            link = GetMerchantItemLink and GetMerchantItemLink(index) or nil,
            name = name,
            count = count,
            total = math.floor((price or 0) * count / stack + 0.5),
        })
    end)
end

BINDING_HEADER_GOINGFORASONG = "Going for a Song"
BINDING_NAME_GOINGFORASONG_BAGS = "Show or hide the bag window"
BINDING_NAME_GOINGFORASONG_POST = "Post the item posting next"
BINDING_NAME_GOINGFORASONG_SKIP = "Skip the item posting next"
function GoingForASong_ToggleBags()
    ns.toggleBags()
end

function ns.releaseOldKey()
    if
        GetBindingAction
        and SetBinding
        and SaveBindings
        and GetBindingAction("SHIFT-A", true) == "GOINGFORASONG_AUTO"
    then
        SetBinding("SHIFT-A")
        SaveBindings(GetCurrentBindingSet())
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("MERCHANT_SHOW")
frame:RegisterEvent("MERCHANT_CLOSED")
frame:RegisterEvent("MERCHANT_UPDATE")
frame:RegisterEvent("CHAT_MSG_WHISPER")
frame:RegisterEvent("CHAT_MSG_WHISPER_INFORM")
frame:RegisterEvent("AUCTION_HOUSE_SHOW")
frame:RegisterEvent("AUCTION_HOUSE_CLOSED")
frame:RegisterEvent("BANKFRAME_OPENED")
frame:RegisterEvent("BANKFRAME_CLOSED")
frame:RegisterEvent("BAG_UPDATE_DELAYED")
frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
frame:RegisterEvent("EQUIPMENT_SETS_CHANGED")

local refreshPending = false
local function refreshSoon()
    local open = _G.GoingForASongBags and _G.GoingForASongBags:IsShown()
    if refreshPending or not (ns.where() or open) then
        return
    end
    refreshPending = true
    C_Timer.After(0.2, function()
        refreshPending = false
        ns.refresh()
    end)
end

SignedSealedDelivered.API.RegisterCallback("MailboxOpened", refreshSoon)
SignedSealedDelivered.API.RegisterCallback("MailboxClosed", refreshSoon)

local function categoriesChanged()
    refreshSoon()
end

local function startCategories()
    local api = ns.songbook()
    if not api then
        return
    end
    ns.BagLogic.setInside(api.IsInside)
    api.AddListener(categoriesChanged)
end

local ON = {}

function ON.ADDON_LOADED(arg1)
    if arg1 ~= "GoingForASong" then
        return
    end
    ns.me = UnitName("player") or "Unknown"
    ns.migrate()
end

function ON.PLAYER_LOGIN()
    if ns.buildMinimap then
        ns.buildMinimap()
    end
    ns.releaseOldKey()
    hookBuyback()
    hookBuy()
    Logic.pruneSold(db(), time())
    startCategories()
    if ns.followBags then
        ns.followBags()
    end
    C_Timer.After(5, function()
        if ns.offerMailImport then
            ns.offerMailImport()
        end
    end)
end

function ON.MERCHANT_SHOW()
    ns.merchantOpen, ns.openedAt.vendor = true, GetTime()
    ns.snapshotBuyback()
    C_Timer.After(0.3, function()
        if not ns.merchantOpen then
            return
        end
        ns.autoSell()
        ns.refresh()
    end)
end

function ON.MERCHANT_CLOSED()
    ns.merchantOpen = false
    if StaticPopup_Hide then
        StaticPopup_Hide("GOINGFORASONG_REPAIR")
    end
    refreshSoon()
end

function ON.AUCTION_HOUSE_SHOW()
    ns.ahOpen, ns.openedAt.auction = true, GetTime()
    C_Timer.After(0, function()
        if ns.activity then
            ns.activity.applyGame("auction")
        end
    end)
    refreshSoon()
end

function ON.AUCTION_HOUSE_CLOSED()
    ns.ahOpen = false
    ns.bags.auctionClosed()
    refreshSoon()
end

function ON.BANKFRAME_OPENED()
    ns.bankOpen, ns.openedAt.bank = true, GetTime()
    C_Timer.After(0.3, function()
        if ns.bankOpen then
            ns.bankQueued()
        end
    end)
end

function ON.BANKFRAME_CLOSED()
    ns.bankOpen = false
end

function ON.CHAT_MSG_WHISPER(_, who)
    if type(who) == "string" and not (issecretvalue and issecretvalue(who)) then
        ns.noteWhisper(who)
    end
end
ON.CHAT_MSG_WHISPER_INFORM = ON.CHAT_MSG_WHISPER

function ON.MERCHANT_UPDATE()
    recordOutsideSales(ns.snapshotBuyback())
    refreshSoon()
end

function ON.GET_ITEM_INFO_RECEIVED()
    if ns.missingInfo then
        refreshSoon()
    end
end

frame:SetScript("OnEvent", function(_, event, arg1, ...)
    local handler = ON[event] or refreshSoon
    handler(arg1, ...)
end)
