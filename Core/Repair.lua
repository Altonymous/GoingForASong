local _, ns = ...
local Logic = ns.Logic
local db = ns.db

local function itemName(e)
    return e.name or ("item " .. e.itemID)
end

local function repairNow(list)
    if not ns.merchantOpen or InCombatLockdown() then
        return
    end
    for _, e in ipairs(list) do
        local still = C_Container.GetContainerItemID(e.bag, e.slot) == e.itemID
        if still and GetMoney() >= e.repair then
            ShowRepairCursor()
            C_Container.PickupContainerItem(e.bag, e.slot)
            HideRepairCursor()
        end
    end
    ns.refresh()
end

StaticPopupDialogs.GOINGFORASONG_REPAIR = {
    text = "Repair these items queued for auction? Each still makes a profit at auction after its repair.\n\n%s\n\nTotal: %s",
    button1 = "Repair",
    button2 = CANCEL,
    OnAccept = function(self, data)
        repairNow(data)
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

function ns.offerRepairs()
    if not (CanMerchantRepair and CanMerchantRepair()) or InCombatLockdown() then
        return
    end
    ns.scan()
    local fresh = Logic.toRepair(ns.entries, db(), db().opts, ns.ahAge)
    if #fresh == 0 then
        return
    end
    local lines, total = {}, 0
    for _, e in ipairs(fresh) do
        lines[#lines + 1] = itemName(e)
            .. ": "
            .. Logic.money(e.repair)
            .. ", then "
            .. Logic.money(Logic.profitEa(e, db().opts) * e.count)
            .. " profit"
        total = total + e.repair
    end
    local dialog = StaticPopup_Show("GOINGFORASONG_REPAIR", table.concat(lines, "\n"), Logic.money(total))
    if dialog then
        dialog.data = fresh
    end
end
