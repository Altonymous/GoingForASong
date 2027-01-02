local _, ns = ...
local Skin, Logic = ns.Skin, ns.Logic
local guild = ns.guild

local SLOTS = 98
-- Guild slots get bag numbers no container has, so lookups of live bag slots find nothing for them.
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
    return GetCoinTextureString and GetCoinTextureString(n) or Logic.money(n)
end
local function say(msg)
    print("|cff66ccffGoing for a Song:|r " .. msg)
end

function ns.readGuild(w)
    w.offline = not ns.guildOpen
    -- away from the guild bank, as Syndicator last saw it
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

-- the tab a drop or deposit goes to: the one picked, else the first that takes deposits and has room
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

-- Moving an item needs its tab to be the guild bank's current one.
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
    -- the first stack the game has not locked, so repeated clicks take every stack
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

local function info(w)
    if w.infoText then
        return w.infoText
    end
    local fs = Skin.fs(w.list, 13, "text", "LEFT")
    fs:SetPoint("TOPLEFT", w.list, "TOPLEFT", 14, -12)
    fs:SetPoint("RIGHT", w.list, "RIGHT", -14, 0)
    fs:SetJustifyV("TOP")
    fs:SetWordWrap(true)
    w.infoText = fs
    return fs
end

function ns.paintGuildTop(w)
    local name = w.viewing and ns.characterLabel(w.viewing, "guild")
        or (GetGuildInfo and GetGuildInfo("player"))
        or "Guild"
    w.titleText:SetText((name or "Guild") .. "'s Bank")
    ns.restButton(w.tabBtn, w.offline)
    if w.offline then
        w.tabBar:Hide()
    end
    if w.viewing then
        w.freeText:SetText((w.total - w.free) .. " / " .. w.total .. " Slots")
    elseif w.offline then
        local slots = (w.total - w.free) .. " / " .. w.total .. " Slots"
        w.freeText:SetText(
            w.known and slots
                or not ns.hasSyndicator() and "|cff8898a8install Syndicator to see it here|r"
                or "|cff8898a8visit your guild bank to see it here|r"
        )
    elseif numTabs() == 0 then
        w.freeText:SetText("|cff8898a8no tabs bought yet|r")
    else
        local label = w.tab and tabInfo(w.tab).name
        w.freeText:SetText(
            (w.total - w.free) .. " / " .. w.total .. " Slots" .. (label and ("  |cff8898a8" .. label .. "|r") or "")
        )
    end
    local sel = ns.db().guild.area
    local text = info(w)
    if sel == "gfas:guildinfo" and w.offline then
        text:SetText("|cff8898a8Info, Log and Money log are only shown at the guild bank.|r")
        text:Show()
    elseif sel == "gfas:guildinfo" then
        local t = w.tab or 1
        local body = numTabs() > 0 and GetGuildBankText and GetGuildBankText(t) or nil
        text:SetText(
            numTabs() == 0 and "|cff8898a8No tabs bought yet.|r"
                or (body and body ~= "" and body)
                or "|cff8898a8This tab has no info text.|r"
        )
        text:Show()
    else
        text:Hide()
    end
    if w.tabBar and w.tabBar:IsShown() then
        w.paintTabs()
    end
end

local function tip(owner, text, sub)
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(text)
    if sub then
        GameTooltip:AddLine(sub, 1, 1, 1, true)
    end
    GameTooltip:Show()
end

local function canBuy()
    return IsGuildLeader and IsGuildLeader() and numTabs() < maxTabs() and GetGuildBankTabCost and GetGuildBankTabCost()
end

local function buy()
    local cost = canBuy()
    if not cost then
        return
    end
    if StaticPopupDialogs and StaticPopupDialogs.CONFIRM_BUY_GUILDBANK_TAB then
        StaticPopup_Show("CONFIRM_BUY_GUILDBANK_TAB")
    elseif BuyGuildBankTab then
        BuyGuildBankTab()
    end
end

local function tabSlot(bar, i, w)
    local b = CreateFrame("Button", nil, bar)
    b:SetSize(30, 30)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.edge = b:CreateTexture(nil, "BORDER")
    b.edge:SetAllPoints()
    b.edge:SetColorTexture(0.25, 0.25, 0.25, 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.on = b:CreateTexture(nil, "OVERLAY")
    b.on:SetAllPoints()
    b.on:SetColorTexture(1, 0.82, 0, 0.25)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.15)
    b:SetScript("OnClick", function(self)
        if not self.bought then
            return buy()
        end
        w.tab = w.tab ~= self.tab and self.tab or nil
        w.offset = 0
        w.update()
    end)
    b:SetScript("OnEnter", function(self)
        if self.bought then
            local inf = tabInfo(self.tab)
            local left = inf.left == -1 and "no limit"
                or ((inf.left or 0) .. " of " .. (inf.limit or 0) .. " left today")
            tip(
                self,
                inf.name or ("Tab " .. self.tab),
                (inf.viewable and ("Withdrawals: " .. left) or "Your rank cannot see this tab.")
                    .. (inf.canDeposit and "" or "\nYour rank cannot deposit here.")
                    .. "\nClick to show only this tab; again for all."
            )
        elseif canBuy() then
            local cost = GetGuildBankTabCost()
            local money = coin(cost)
            if GetMoney and GetMoney() < cost then
                money = "|cffff5555" .. money .. "|r"
            end
            tip(self, "Buy the next tab", money)
        else
            tip(self, "Not bought yet", "Only the guild master can buy tabs.")
        end
    end)
    b:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    b:SetPoint("LEFT", bar, "LEFT", 6 + (i - 1) * 34, 0)
    return b
end

function ns.buildGuildBar(top, search, w)
    local right = search
    local function place(b)
        b:SetPoint("RIGHT", right, "LEFT", -10, 0)
        right = b
    end
    local tabBtn = ns.iconButton(
        top,
        "INV_Misc_Bag_08",
        "Tabs",
        nil,
        "Shows or hides the guild bank's tabs, to pick one or buy the next."
    )
    place(tabBtn)
    ns.buildSwitch(top, w, "guild", place)
    local f = w.frame
    local bar = CreateFrame("Frame", nil, f)
    bar:SetHeight(42)
    bar:SetFrameLevel((f:GetFrameLevel() or 1) + 30)
    bar.bg = Skin.tex(bar, "BACKGROUND", "bg")
    bar.bg:SetAllPoints()
    Skin.border(bar)
    bar.slots = {}
    function w.paintTabs()
        local bought = numTabs()
        for i = 1, maxTabs() do
            local b = bar.slots[i] or tabSlot(bar, i, w)
            bar.slots[i] = b
            b.tab, b.bought = i, i <= bought
            local inf = b.bought and tabInfo(i)
            b.icon:SetTexture(inf and inf.icon or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag")
            b.icon:SetDesaturated(not b.bought or not inf.viewable)
            b.icon:SetAlpha(b.bought and 1 or 0.35)
            b.on:SetShown(w.tab == i)
            b:Show()
        end
        bar:SetWidth(12 + maxTabs() * 34 - 4)
    end
    bar:SetScript("OnShow", function(self)
        self:ClearAllPoints()
        self:SetPoint("BOTTOMRIGHT", f, "TOPLEFT", (tabBtn:GetRight() or 0) - (f:GetLeft() or 0), 2)
        w.paintTabs()
    end)
    bar:Hide()
    tabBtn:SetScript("OnClick", function()
        bar:SetShown(not bar:IsShown())
    end)
    w.tabBtn, w.tabBar = tabBtn, bar
end

local function textButton(foot, label, onClick)
    local b = CreateFrame("Button", nil, foot)
    b:SetHeight(22)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(1, 1, 1, 0.06)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.1)
    b.text = Skin.fs(b, 12, "text", "CENTER")
    b.text:SetPoint("CENTER")
    b.text:SetText(label)
    b:SetWidth(b.text:GetStringWidth() + 20)
    b:SetScript("OnClick", onClick)
    return b
end

local function popup(which)
    if StaticPopupDialogs and StaticPopupDialogs[which] then
        StaticPopup_Show(which)
    else
        ns.alert("Going for a Song: this client has no guild bank money window.")
    end
end

function ns.buildGuildFoot(foot, w)
    w.withdrawBtn = textButton(foot, "Withdraw money", function()
        popup("GUILDBANK_WITHDRAW")
    end)
    w.withdrawBtn:SetPoint("RIGHT", w.money, "LEFT", -10, 0)
    w.depositMoneyBtn = textButton(foot, "Deposit money", function()
        popup("GUILDBANK_DEPOSIT")
    end)
    w.depositMoneyBtn:SetPoint("RIGHT", w.withdrawBtn, "LEFT", -6, 0)
    w.allowText = Skin.fs(foot, 12, "dim", "LEFT")
    w.allowText:SetPoint("LEFT", foot, "LEFT", 10, 0)
end

function ns.drawGuildFoot(w)
    if w.offline then
        local money = ns.characterMoney(w.viewing, "guild")
        w.money:SetText(money and ("Guild: " .. coin(money)) or "")
        w.allowText:SetText("")
        ns.restButton(w.withdrawBtn, true)
        ns.restButton(w.depositMoneyBtn, true)
        return
    end
    ns.restButton(w.depositMoneyBtn, false)
    w.money:SetText("Guild: " .. coin(GetGuildBankMoney and GetGuildBankMoney() or 0))
    local parts = {}
    local t = w.tab or (numTabs() == 1 and 1) or nil
    if t then
        local inf = tabInfo(t)
        if inf.left == -1 then
            parts[#parts + 1] = "No Limit on items"
        elseif inf.left then
            parts[#parts + 1] = inf.left .. " of " .. (inf.limit or 0) .. " items left"
        end
    end
    local cash = GetGuildBankWithdrawMoney and GetGuildBankWithdrawMoney()
    local canCash = CanWithdrawGuildBankMoney and CanWithdrawGuildBankMoney()
    local held = GetGuildBankMoney and GetGuildBankMoney() or 0
    if cash and canCash then
        -- no limit (the guild master's) comes back as -1 or as the largest 64-bit number
        local unlimited = cash < 0 or cash >= 2 ^ 53
        if unlimited then
            parts[#parts + 1] = "No Limit"
        else
            parts[#parts + 1] = coin(math.min(cash, held)) .. " of money"
        end
    end
    if #parts == 2 and parts[1] == "No Limit on items" and parts[2] == "No Limit" then
        parts = { "No Limit" }
    elseif #parts == 2 and parts[2] == "No Limit" then
        parts[2] = "No Limit on money"
    end
    w.allowText:SetText(#parts > 0 and ("Daily Withdraw Allowance: " .. table.concat(parts, ", ")) or "")
    ns.restButton(w.withdrawBtn, not canCash or held == 0)
end

-- The game's guild bank frame stays shown, only invisible and too small to click: it loads as the vault opens,
-- and hiding or reparenting it then ends the visit and starts a broken one that never closes when you walk away.
-- /gfas debug gameguild leaves the guild bank to the game's own frame until the next reload, to compare with it.
local gameOnly = false
local hooked = false
local function conceal()
    local gb = _G.GuildBankFrame
    if not gb or gameOnly then
        return
    end
    gb:SetAlpha(0)
    gb:SetScale(0.01)
    gb:EnableMouse(false)
    if not hooked then
        hooked = true
        gb:HookScript("OnShow", conceal)
    end
end
function ns.guildGameOnly()
    gameOnly = true
    local gb = _G.GuildBankFrame
    if gb then
        gb:SetAlpha(1)
        gb:SetScale(1)
        gb:EnableMouse(true)
    end
    if guild.frame then
        guild.frame:Hide()
    end
    ns.alert("Going for a Song: the game's own guild bank is back until you reload.")
end

local closing, closed
local GUILD_BANKER = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.GuildBanker
-- the interaction type the guild bank opened with, in case this client numbers it its own way
local openedAs

function ns.guildClosedByWindow()
    if closing or not ns.guildOpen then
        return
    end
    local kind = openedAs or GUILD_BANKER
    if C_PlayerInteractionManager and C_PlayerInteractionManager.ClearInteraction and kind then
        C_PlayerInteractionManager.ClearInteraction(kind)
    end
    if _G.CloseGuildBankFrame then
        _G.CloseGuildBankFrame()
    end
    -- closing just this window leaves the bags as they are
    guild.openedBags = nil
    -- the window is gone either way; waiting for the game's event left the visit counted as open
    closed()
end

local function queryAll()
    for t = 1, numTabs() do
        if tabInfo(t).viewable then
            QueryGuildBankTab(t)
            if QueryGuildBankLog then
                QueryGuildBankLog(t)
            end
            if QueryGuildBankText then
                QueryGuildBankText(t)
            end
        end
    end
    if QueryGuildBankLog then
        QueryGuildBankLog(moneyTab())
    end
end

-- what the guild bank's events did, for /gfas debug guild
local trace = {}
local function note(event, arg)
    local talk = C_PlayerInteractionManager and C_PlayerInteractionManager.IsInteractingWithNpcOfType
    local gb = _G.GuildBankFrame
    trace[#trace + 1] = date("%H:%M:%S")
        .. " "
        .. event:gsub("PLAYER_INTERACTION_MANAGER_FRAME_", "PIM_")
        .. (arg ~= nil and (" " .. tostring(arg)) or "")
        .. " |cff8898a8talk "
        .. tostring(talk and GUILD_BANKER and talk(GUILD_BANKER))
        .. " frame "
        .. tostring(gb and gb:IsShown())
        .. " open "
        .. tostring(ns.guildOpen)
        .. "|r"
    if #trace > 20 then
        table.remove(trace, 1)
    end
end

local function opened()
    note(gameOnly and "game's open" or "our open")
    if gameOnly then
        return
    end
    ns.guildOpen = true
    guild.tab, guild.viewing = nil, nil
    conceal()
    local bagsFrame = ns.bags.frame
    guild.openedBags = not (bagsFrame and bagsFrame:IsShown())
    if guild.openedBags then
        ns.setBagsShown(true)
    end
    guild.setShown(true)
    queryAll()
    ns.noteVisit("guild")
end

function closed()
    note("our close")
    if ns.guildOpen then
        ns.noteVisit("guild")
    end
    ns.guildOpen = false
    openedAs = nil
    closing = true
    if guild.frame then
        guild.frame:Hide()
    end
    closing = false
    if guild.openedBags then
        ns.setBagsShown(false)
    end
    guild.openedBags = nil
end

function ns.debugGuild()
    say(
        "guild bank: open "
            .. tostring(ns.guildOpen)
            .. ", opened as "
            .. tostring(openedAs)
            .. ", GuildBanker "
            .. tostring(GUILD_BANKER)
            .. ", frame "
            .. tostring(_G.GuildBankFrame ~= nil)
            .. (_G.GuildBankFrame and (" shown " .. tostring(_G.GuildBankFrame:IsShown())) or "")
    )
    local talk = C_PlayerInteractionManager and C_PlayerInteractionManager.IsInteractingWithNpcOfType
    if talk and GUILD_BANKER then
        say("talking to the guild banker: " .. tostring(talk(GUILD_BANKER)))
    end
    for _, line in ipairs(trace) do
        print("  " .. line)
    end
end

local lastShown
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW")
f:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE")
f:RegisterEvent("GUILDBANKFRAME_OPENED")
f:RegisterEvent("GUILDBANKFRAME_CLOSED")
f:SetScript("OnEvent", function(_, event, arg)
    if event == "ADDON_LOADED" then
        if arg == "Blizzard_GuildBankUI" then
            conceal()
        end
        return
    end
    note(event, arg)
    if event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then
        lastShown = arg
        if arg == GUILD_BANKER then
            openedAs = arg
            if not ns.guildOpen then
                opened()
            end
        elseif ns.guildOpen and not openedAs then
            openedAs = arg
        end
    elseif event == "GUILDBANKFRAME_OPENED" then
        if not ns.guildOpen then
            openedAs = openedAs or lastShown
            opened()
        end
    elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
        if ns.guildOpen and (arg == GUILD_BANKER or arg == openedAs) then
            closed()
        end
    elseif event == "GUILDBANKFRAME_CLOSED" then
        if ns.guildOpen then
            closed()
        end
    end
end)
