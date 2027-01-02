local _, ns = ...

-- While EllesmereUI Bags runs, this window rides along with its frame, which opens from keys, merchants and
-- mail alike. Without it, this window is the bags: the game's bag frames are parked and its bag calls open
-- this one.

local function account()
    return SaibaSelloutDB
end

local function euiBagsOn()
    return _G.EUI_Bags and _G.EUI_Bags.HookScript and true or false
end

local function follow()
    local eui = _G.EUI_Bags
    eui:HookScript("OnShow", function()
        ns.setBagsShown(true)
    end)
    eui:HookScript("OnHide", function()
        ns.setBagsShown(false)
    end)
end

local KEYRING = Enum and Enum.BagIndex and Enum.BagIndex.Keyring

-- Reparented, never hidden by hand: writing Show or Hide onto Blizzard's frames taints them.
local parked = CreateFrame("Frame")
parked:Hide()
parked:SetAllPoints(UIParent)

local function parkBlizzard()
    for i = 1, 13 do
        local f = _G["ContainerFrame" .. i]
        if f then
            f:SetParent(parked)
        end
    end
    if ContainerFrameCombinedBags then
        ContainerFrameCombinedBags:SetParent(parked)
    end
end

local function takeOver()
    parkBlizzard()
    local lastToggle
    local function toggle()
        -- one key press can reach ToggleAllBags and ToggleBackpack in the same frame
        if lastToggle == GetTime() then
            return
        end
        lastToggle = GetTime()
        ns.toggleBags()
    end
    hooksecurefunc("ToggleAllBags", toggle)
    hooksecurefunc("ToggleBackpack", toggle)
    hooksecurefunc("ToggleBag", function(id)
        if id ~= KEYRING then
            toggle()
        end
    end)
    -- The window that opened the bags (merchant, mailbox, bank) closes them again; a close naming no window
    -- counts as the opener's once the opener is gone, as MailFrame_Hide passes none.
    local opener
    hooksecurefunc("OpenAllBags", function(frame)
        local f = _G.GoingForASongBags
        if not (f and f:IsShown()) then
            opener = frame
        end
        ns.setBagsShown(true)
        parkBlizzard()
    end)
    hooksecurefunc("CloseAllBags", function(frame)
        if not frame and opener and not opener:IsShown() then
            frame = opener
        end
        if not frame or frame ~= opener then
            return
        end
        opener = nil
        ns.setBagsShown(false)
    end)
end

StaticPopupDialogs.GOINGFORASONG_TAKEOVER = {
    text = "Going for a Song can be your only bag window.\n\nTurn off EllesmereUI Bags and reload?",
    button1 = YES,
    button2 = "Not now",
    OnAccept = function()
        C_AddOns.DisableAddOn("EllesmereUIBags")
        ReloadUI()
    end,
    OnCancel = function()
        account().takeoverAsked = true
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

function ns.offerTakeover()
    if euiBagsOn() then
        StaticPopup_Show("GOINGFORASONG_TAKEOVER")
    end
end

function ns.followBags()
    if euiBagsOn() then
        follow()
        if not account().takeoverAsked then
            C_Timer.After(3, ns.offerTakeover)
        end
        return
    end
    takeOver()
end
