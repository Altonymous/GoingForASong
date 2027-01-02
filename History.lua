local _, ns = ...
local BagLogic = ns.BagLogic

local SSD = SignedSealedDelivered.API

local function mine(fullName)
    local name = (fullName or ""):gsub("%-[^%-]*$", "")
    return SSD.SameName(name, SSD.FullName("player")) or SSD.SameName(name, ns.me)
end

function ns.myMail()
    local filter = ns.mailFilter()
    local sent, received = {}, {}
    for _, m in ipairs(SSD.GetSent(filter) or {}) do
        if (m.state == nil or m.state == "sent") and mine(m.senderCharacterFullName) then
            sent[#sent + 1] = m
        end
    end
    for _, m in ipairs(SSD.GetReceived and SSD.GetReceived(filter) or {}) do
        if mine(m.receiverCharacterFullName) then
            received[#received + 1] = m
        end
    end
    return sent, received
end

function ns.historyEvents()
    local sent, received = ns.myMail()
    local GR = GoingRate.API
    local options = { seenBy = "me" }
    return BagLogic.historyEvents({
        me = ns.me,
        sold = ns.db().sold,
        bought = ns.db().bought,
        sent = sent,
        received = received,
        posts = GR.GetPosts(nil, 0, options) or {},
        purchases = GR.GetPurchases and GR.GetPurchases(nil, 0, options) or {},
        bids = GR.GetBids and GR.GetBids(nil, 0, options) or {},
    })
end
