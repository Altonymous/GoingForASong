local _, ns = ...
local Logic = ns.Logic
local db = ns.db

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
    ns.hookBuyback()
    ns.hookBuy()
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
        ns.VendorStock.onOpen()
        ns.refresh()
    end)
end

function ON.MERCHANT_CLOSED()
    ns.merchantOpen = false
    ns.VendorStock.onClose()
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
    ns.recordOutsideSales(ns.snapshotBuyback())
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
