local _, ns = ...
local Skin = ns.Skin
local Icons = {}
ns.Icons = Icons

Icons.SIZE = 28

local I = "Interface\\Icons\\"

Icons.LIST = {
    collectAll = {
        I .. "INV_Letter_18",
        "Collect All",
        "Takes everything that can be collected. Cash on Delivery is left alone.",
    },
    collect = { I .. "INV_Letter_15", "Collect", "Takes everything in this group." },
    collectMatching = { I .. "INV_Letter_16", "Collect Matching", "Takes only the mail the filter shows." },
    pay = { I .. "INV_Misc_Note_02", "Pay", "Pays the amount asked and takes the items. Asks once before paying." },
    readLetter = { I .. "INV_Letter_02", "Read Letter", "Opens this letter and shows its text under it." },
    returnMail = { I .. "INV_Letter_03", "Return", "Sends this mail back to the sender." },
    stop = {
        "Interface\\Buttons\\UI-StopButton",
        "Stop",
        "Stops after the current mail. Nothing already done is undone.",
    },
    continue = { I .. "Ability_Rogue_Sprint", "Continue", "Carries on from where it stopped." },
    sendAll = { I .. "INV_Letter_07", "Send All", "Sends every person's mail. Items with no person are skipped." },
    send = { I .. "INV_Letter_06", "Send", "Sends this person's mail only." },
    newMail = { I .. "INV_Letter_05", "New Mail", "Starts a mail to a new person." },
    choose = {
        I .. "INV_Misc_GroupNeedMore",
        "Choose Who Gets It",
        "Picks one of your characters, or a typed name, for every item in this group.",
    },
    lists = { I .. "INV_Misc_Book_09", "Lists", "Back to your saved lists and recent searches." },
    newList = { I .. "INV_Inscription_Scroll", "New List", "Starts a list. Name it in place." },
    saveToList = { I .. "INV_Scroll_05", "Save To List", "Adds this search, with its filters, to a list." },
    searchAll = { I .. "INV_Misc_Spyglass_01", "Search All", "Runs every search in this list." },
    buy = {
        I .. "INV_Misc_Bag_08",
        "Buy",
        "Buys the amount shown from the cheapest listings. Asks once before paying.",
    },
    bid = { I .. "INV_Misc_Coin_02", "Bid", "Places the bid above. If you win, the item arrives by mail." },
    checkUndercuts = {
        I .. "INV_Misc_Spyglass_03",
        "Check Undercuts",
        "Asks the auction house whether anyone is below your prices.",
    },
    cancelNextUndercut = {
        I .. "Spell_ChargeNegative",
        "Cancel Next Undercut",
        "Cancels your next undercut auction. The number is how many are left.",
    },
    fullScan = {
        I .. "INV_Misc_Spyglass_02",
        "Full Scan",
        "Reads every auction for prices. Inventory holds still while it runs.",
    },
    post = { "Interface\\Minimap\\Tracking\\Auctioneer", "Post", "Puts this item up at the price and quantity above." },
    max = { I .. "Spell_ChargePositive", "Max", "Sets the quantity to everything above the amount you keep." },
    pin = { I .. "INV_Misc_Rune_04", "Pin", "Keeps this item at the top at every vendor that sells it." },
    buyFromVendor = { I .. "INV_Misc_Coin_17", "Buy From Vendor", "Buys the Buy amount of this item from the vendor." },
    unpin = { I .. "INV_Misc_Rune_05", "Unpin", "Takes this item out of Pinned." },
    refill = { I .. "INV_Misc_Bag_10", "Refill", "Buys every pinned item up to its Keep On Hand amount." },
    refillOnOpening = {
        I .. "Spell_Holy_BorrowedTime",
        "Refill On Opening",
        "When on, the refill happens by itself each time a vendor opens, within your spending limit.",
    },
    repairForAuction = {
        I .. "Trade_BlackSmithing",
        "Repair For Auction",
        "Repairs the damaged items you have queued to auction. Asks once before paying.",
    },
    buyBack = { I .. "INV_Misc_Bag_09", "Buy Back", "Buys this item back for what the vendor paid you." },
    checkAgain = {
        "Interface\\Buttons\\UI-RefreshButton",
        "Check Again",
        "Asks the auction house for this item's listings now.",
    },
    skip = { "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up", "Skip", "Leaves this item queued and loads the next." },
    vendor = {
        "Interface\\GossipFrame\\VendorGossipIcon",
        "Vendor",
        "Takes this item off the auction queue and queues it to sell at the next vendor.",
    },
    mail = {
        "Interface\\Minimap\\Tracking\\Mailbox",
        "Mail",
        "Takes this item off the auction queue and queues it to mail at the next mailbox.",
    },
    editLetter = {
        I .. "INV_Feather_04",
        "Edit Letter",
        "Opens the subject, message and gold or Cash on Delivery for that mail, in place.",
    },
    history = { I .. "INV_Misc_Book_11", "History", "Shows what happened at this place, by day." },
    settings = { I .. "INV_Misc_Wrench_01", "Settings", "Shows the settings for this place." },
    allSettings = { I .. "INV_Misc_Gear_08", "All Settings", "Opens the full settings list." },
    clearHistory = {
        "Interface\\Buttons\\UI-GroupLoot-Pass-Up",
        "Clear History",
        "Deletes the recorded history. Asks once in place.",
    },
    gameWindow = {
        I .. "INV_Misc_Map_01",
        "Show The Game's Window",
        "Uses the game's own window here and hides this panel until you leave.",
    },
    close = { "Interface\\Buttons\\UI-Panel-MinimizeButton-Up", "Close", "Closes this panel." },
    hideAwayBanner = {
        "Interface\\FriendsFrame\\ClearBroadcastIcon",
        "Hide Away Banner",
        "Hides this banner at every place. The Away tag by the place list still shows. Bring it back in Settings, Bank.",
    },
    openBank = {
        "Interface\\AddOns\\GoingForASong\\Media\\Places\\bank.png",
        "Bank",
        "Opens the Activity window on your bank, as it is now or as last seen.",
    },
    openGuildBank = {
        "Interface\\AddOns\\GoingForASong\\Media\\Places\\guild_a.png",
        "Guild Bank",
        "Opens the Activity window on your guild bank, as it is now or as last seen.",
    },
    openMailbox = {
        "Interface\\AddOns\\GoingForASong\\Media\\Places\\mail.png",
        "Mailbox",
        "Opens the Activity window on your mail: what is waiting and what is queued to send.",
    },
    openAuctionHouse = {
        "Interface\\AddOns\\GoingForASong\\Media\\Places\\auction.png",
        "Auction House",
        "Opens the Activity window on the auction house: buying, selling and your auctions.",
    },
    openVendor = {
        "Interface\\AddOns\\GoingForASong\\Media\\Places\\vendor.png",
        "Vendor",
        "Opens the Activity window on vendors: pinned items and buyback.",
    },
    cancel = {
        "Interface\\RaidFrame\\ReadyCheck-NotReady",
        "Cancel",
        "Cancels this auction. The item comes back by mail.",
    },
    copyLink = { I .. "INV_Misc_Note_06", "Copy Link", "Shows the addon's page link, ready to copy." },
}

local function bindingText(b)
    if not b.bind then
        return nil
    end
    local key = GetBindingKey and GetBindingKey(b.bind)
    return key and ("Key: " .. key) or "Set a key in Key Bindings, Going for a Song."
end

function Icons.showTip(b)
    if b.tipBelow then
        GameTooltip:SetOwner(b, "ANCHOR_NONE")
        GameTooltip:ClearAllPoints()
        GameTooltip:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", 0, -4)
    else
        GameTooltip:SetOwner(b, "ANCHOR_TOPRIGHT")
    end
    local a = Skin.style.accent
    GameTooltip:AddLine(b.tipTitle, a[1], a[2], a[3])
    GameTooltip:AddLine(b.tipText, 1, 1, 1, true)
    local key = bindingText(b)
    if key then
        GameTooltip:AddLine(key, 0.6, 0.6, 0.6)
    end
    if b.why then
        GameTooltip:AddLine(b.why, 1, 0.4, 0.4, true)
    end
    GameTooltip:Show()
end

local function hideTip()
    GameTooltip:Hide()
end

function Icons.tip(b, key, bind)
    local def = Icons.LIST[key]
    b.iconKey, b.tipTitle, b.tipText, b.bind = key, def[2], def[3], bind or false
    b:SetScript("OnEnter", Icons.showTip)
    b:SetScript("OnLeave", hideTip)
end

function Icons.texture(b, key, size)
    local t = b:CreateTexture(nil, "ARTWORK")
    b.glyph = t
    t:SetSize(size, size)
    local path = Icons.LIST[key][1]
    t:SetTexture(path)
    if path:find(I, 1, true) == 1 then
        t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    return t
end

function Icons.closeLook(close)
    local euiClose = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("EllesmereUI")
    if not euiClose then
        close:SetSize(24, 24)
        close.label = Skin.fs(close, 22, "dim", "CENTER")
        close.label:SetAllPoints()
        close.label:SetText("\195\151")
        return false
    end
    close:SetSize(16, 16)
    close.icon = close:CreateTexture(nil, "OVERLAY")
    close.icon:SetAllPoints()
    close.icon:SetTexture("Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-close.png")
    close.icon:SetAlpha(0.7)
    close:SetScript("OnEnter", function()
        close.icon:SetAlpha(0.9)
    end)
    close:SetScript("OnLeave", function()
        close.icon:SetAlpha(0.7)
    end)
    return true
end

local function plainClose(parent)
    local b = CreateFrame("Button", nil, parent)
    local eui = Icons.closeLook(b)
    b.main, b.count, b.why = false, false, false
    if eui then
        b.glyph = b.icon
    end
    Icons.tip(b, "close")
    return b
end

function Icons.button(parent, key, opts)
    if key == "close" then
        return plainClose(parent)
    end
    opts = opts or {}
    local b = Skin.button(parent, "", Icons.SIZE, Icons.SIZE)
    b.main, b.count, b.why = false, false, false
    Icons.texture(b, key, Icons.SIZE - 6):SetPoint("CENTER")
    Icons.tip(b, key, opts.bind)
    if opts.main then
        Skin.border(b, "accent")
        b.main = true
    end
    if opts.count then
        b.count = Skin.fs(b, 11, "text", "RIGHT")
        b.count:SetPoint("BOTTOMRIGHT", -2, 2)
    end
    return b
end

function Icons.dim(b, off, why)
    b:SetEnabled(not off)
    b:SetAlpha(off and 0.45 or 1)
    if b.glyph then
        b.glyph:SetDesaturated(off and true or false)
    end
    b.why = off and why or false
end

function Icons.coins(n)
    return ns.coinTexture(n) or ns.Logic.plainMoney(n)
end

function Icons.gain(n)
    return "|cff78d088+" .. Icons.coins(math.abs(n)) .. "|r"
end

function Icons.cost(n)
    return "|cffe06060-" .. Icons.coins(math.abs(n)) .. "|r"
end

Icons.CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t"
