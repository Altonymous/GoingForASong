local _, ns = ...
local Logic = ns.Logic
local guild = ns.guild

local SLOTS = 98
local GUILD_BAG = 2000

local function numTabs()
    return GetNumGuildBankTabs and GetNumGuildBankTabs() or 0
end
local function maxTabs()
    return MAX_BUY_GUILDBANK_TABS or 6
end
local function moneyTab()
    return (MAX_GUILDBANK_TABS or 8) + 1
end

local function tabInfo(t)
    local name, icon, viewable, canDeposit, numWithdrawals, remaining = GetGuildBankTabInfo(t)
    return {
        name = name,
        icon = icon,
        viewable = viewable,
        canDeposit = canDeposit,
        limit = numWithdrawals,
        left = remaining,
    }
end

local function coin(n)
    return ns.coinTexture(n) or Logic.money(n)
end
local function say(msg)
    print("|cff66ccffGoing for a Song:|r " .. msg)
end

function ns.readGuild(w)
    w.offline = not ns.guildOpen
    if w.offline then
        local items, free, total = ns.characterItems(nil, "guild")
        w.known = items ~= nil
        return items or {}, free or 0, total or 0
    end
    local out, free, total = {}, 0, 0
    for t = 1, numTabs() do
        local info = tabInfo(t)
        if info.viewable and (not w.tab or w.tab == t) then
            for slot = 1, SLOTS do
                total = total + 1
                local link = GetGuildBankItemLink(t, slot)
                if link then
                    local tex, count, locked, _, quality = GetGuildBankItemInfo(t, slot)
                    local itemID = C_Item.GetItemInfoInstant(link)
                    local name, _, q, ilvl, _, _, _, _, _, icon, sellPrice, classID, _, bindType =
                        C_Item.GetItemInfo(link)
                    local e = {
                        bag = GUILD_BAG + t,
                        slot = slot,
                        tab = t,
                        itemID = itemID,
                        link = link,
                        name = name,
                        quality = quality or q or 1,
                        icon = tex or icon,
                        count = count or 1,
                        ilvl = ilvl,
                        classID = classID,
                        vendorUnit = sellPrice,
                        ahUnit = ns.ahUnitPrice and ns.ahUnitPrice(link, itemID) or nil,
                        bound = false,
                        boe = bindType == 2,
                        inSet = false,
                        locked = locked,
                    }
                    e.category, e.categoryName = ns.categoryOf(link)
                    e.unusable = ns.cannotUseLink(link)
                    out[#out + 1] = e
                else
                    free = free + 1
                end
            end
        end
    end
    return out, free, total
end

local function firstFree(t)
    for slot = 1, SLOTS do
        if not GetGuildBankItemLink(t, slot) then
            return slot
        end
    end
end

function ns.guildDropTarget()
    local tabs = guild.tab and { guild.tab } or {}
    if not guild.tab then
        for t = 1, numTabs() do
            tabs[#tabs + 1] = t
        end
    end
    for _, t in ipairs(tabs) do
        local info = tabInfo(t)
        if info.viewable and info.canDeposit then
            local slot = firstFree(t)
            if slot then
                return t, slot
            end
        end
    end
end

local function onTab(t)
    if GetCurrentGuildBankTab and GetCurrentGuildBankTab() ~= t and SetCurrentGuildBankTab then
        SetCurrentGuildBankTab(t)
    end
end

function ns.guildPut(t, slot)
    onTab(t)
    PickupGuildBankItem(t, slot)
end

function ns.guildHeld(itemID)
    for t = 1, numTabs() do
        if tabInfo(t).viewable then
            for slot = 1, SLOTS do
                local link = GetGuildBankItemLink(t, slot)
                if link then
                    local _, _, locked = GetGuildBankItemInfo(t, slot)
                    if locked and C_Item.GetItemInfoInstant(link) == itemID then
                        return true
                    end
                end
            end
        end
    end
    return false
end

function ns.guildRowClick(row, button)
    local e = row.rec and row.rec.e
    if not e then
        return
    end
    local st = e
    for _, s in ipairs(e.stacks or { e }) do
        local _, _, locked = GetGuildBankItemInfo(s.tab, s.slot)
        if not locked then
            st = s
            break
        end
    end
    onTab(st.tab)
    if GetCursorInfo() then
        PickupGuildBankItem(st.tab, st.slot)
    elseif button == "RightButton" then
        AutoStoreGuildBankItem(st.tab, st.slot)
    else
        PickupGuildBankItem(st.tab, st.slot)
    end
end

function ns.guildViews()
    local views = {
        { key = "gfas:guildlog", name = "Log", icon = "Interface\\Icons\\INV_Scroll_03", items = {}, noCount = true },
        {
            key = "gfas:moneylog",
            name = "Money log",
            icon = "Interface\\Icons\\INV_Misc_Coin_02",
            items = {},
            noCount = true,
        },
        {
            key = "gfas:guildinfo",
            name = "Info",
            icon = "Interface\\Icons\\INV_Misc_Note_01",
            items = {},
            noCount = true,
        },
    }
    return views
end

local function ago(year, month, day, hour)
    return time() - ((((year or 0) * 12 + (month or 0)) * 30 + (day or 0)) * 24 + (hour or 0)) * 3600
end

local ITEM_HOW = { deposit = "Deposited by ", withdraw = "Withdrawn by ", move = "Moved by " }
local MONEY_HOW = {
    deposit = "Deposit",
    withdraw = "Withdrawal",
    repair = "Repair",
    withdrawForTab = "Tab bought",
    buyTab = "Tab bought",
    depositSummary = "Deposits",
}

function ns.guildLog(view)
    local out = {}
    if not ns.guildOpen then
        return out
    end
    if view == "gfas:moneylog" then
        for i = 1, GetNumGuildBankMoneyTransactions and GetNumGuildBankMoneyTransactions() or 0 do
            local kind, who, amount, y, mo, d, h = GetGuildBankMoneyTransaction(i)
            out[#out + 1] = {
                kind = "log",
                t = ago(y, mo, d, h),
                name = MONEY_HOW[kind] or kind or "?",
                icon = 133784,
                quality = 1,
                how = who or "",
                gold = amount,
            }
        end
    else
        for t = 1, numTabs() do
            for i = 1, GetNumGuildBankTransactions and GetNumGuildBankTransactions(t) or 0 do
                local kind, who, link, count, _, _, y, mo, d, h = GetGuildBankTransaction(t, i)
                local name, _, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(link or "")
                out[#out + 1] = {
                    kind = "log",
                    t = ago(y, mo, d, h),
                    name = name or (link and link:match("%[(.-)%]")) or "?",
                    link = link,
                    icon = icon,
                    quality = quality or 1,
                    how = (ITEM_HOW[kind] or "") .. (who or ""),
                    count = count,
                }
            end
        end
    end
    table.sort(out, function(a, b)
        return a.t > b.t
    end)
    return out
end

ns.Guild = {
    numTabs = numTabs,
    maxTabs = maxTabs,
    moneyTab = moneyTab,
    tabInfo = tabInfo,
    coin = coin,
    say = say,
}
