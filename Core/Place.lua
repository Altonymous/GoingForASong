local _, ns = ...

local OPEN_GRACE = 1

ns.openedAt = {}

local function onScreen(place, flag, ...)
    if not flag then
        return false
    end
    if GetTime() - (ns.openedAt[place] or -OPEN_GRACE) < OPEN_GRACE then
        return true
    end
    local seen = false
    for _, name in ipairs({ ... }) do
        local fr = _G[name]
        if fr and fr.IsShown then
            seen = true
            if fr:IsShown() then
                return true
            end
        end
    end
    return not seen
end

function ns.where()
    if onScreen("auction", ns.ahOpen, "AuctionHouseFrame", "AuctionFrame") then
        return "auction"
    end
    if SignedSealedDelivered.API.IsMailboxOpen() then
        return "mail"
    end
    if onScreen("vendor", ns.merchantOpen, "MerchantFrame") then
        return "vendor"
    end
    if onScreen("bank", ns.bankOpen, "BankFrame") then
        return "bank"
    end
    return nil
end
