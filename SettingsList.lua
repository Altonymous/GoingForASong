local _, ns = ...

local TIME_UNITS = { { "minutes", "minutes" }, { "hours", "hours" }, { "days", "days" }, { "weeks", "weeks" } }
local KEEP_UNITS = { { "hours", "hours" }, { "days", "days" }, { "weeks", "weeks" }, { "months", "months" } }

local SECTIONS = {
    {
        title = "Selling",
        place = "vendor",
        rows = {
            { check = "grayOn", label = "Sell grey items at a vendor" },
            { check = "autoOnOpen", label = "Sell the Auto-Sell List when a vendor opens" },
            {
                label = "Refill On Opening spends at most, gold",
                num = "vendorRefillLimit",
                max = 100000,
                tip = "Each visit, Refill On Opening buys only when the whole refill costs this much or less. Over it, nothing is bought.",
            },
            { label = "Repair prices last, minutes", num = "repairFreshMins", min = 1, max = 120 },
            {
                check = "hideGameVendor",
                label = "Hide the game's merchant window",
                tip = "While the Activity window is open at a vendor, the game's own merchant window is hidden. Show The Game's Window brings it back for the visit.",
            },
        },
    },
    {
        title = "Posting",
        place = "auction",
        rows = {
            {
                label = "Price",
                choice = { key = "postRule", wide = true, { "lowest", "Lowest found" }, { "undercut", "Undercut" } },
            },
            {
                box = function(o)
                    return o.postRule == "undercut"
                end,
                rows = {
                    {
                        label = "Undercut By",
                        num = "postUndercutNum",
                        min = 1,
                        max = 999,
                        choice = {
                            key = "postUndercutUnit",
                            { "copper", "copper" },
                            { "silver", "silver" },
                            { "gold", "gold" },
                            { "percent", "percent" },
                        },
                    },
                },
            },
            {
                label = "Listings Last",
                choice = { key = "postHours", { 2, "2 hours" }, { 8, "8 hours" }, { 24, "24 hours" } },
            },
            {
                label = "Clicking An Item In Inventory",
                tip = "Right-clicking an item in Inventory at the auction house searches it on Buy or loads it on Sell.",
                choice = {
                    key = "ahClick",
                    wide = true,
                    { "follow", "Follows the tab" },
                    { "search", "Always searches" },
                    { "sell", "Always sells" },
                },
            },
            {
                check = "hideGameAuction",
                label = "Hide the game's auction window",
                tip = "The auction house is used from the Activity panel's Auction tab. Turn off to see the game's own window too.",
            },
        },
    },
    {
        title = "Recommendations",
        place = "auction",
        rows = {
            { text = "Vendor wins when the auction house earns less than:" },
            {
                label = "More than vendor by",
                num = function(o)
                    return o.limitMode == "amount" and "limitCopper" or "limitPercent"
                end,
                max = function(o)
                    return o.limitMode == "amount" and 999999 or 1000
                end,
                choice = { key = "limitMode", { "percent", "percent" }, { "amount", "copper" } },
            },
            {
                box = function(o)
                    return o.limitMode == "amount"
                end,
                rows = {
                    {
                        label = "Count the amount per",
                        choice = { key = "basis", { "item", "item" }, { "stack", "stack" } },
                    },
                },
            },
            { check = "cutOn", label = "Subtract the 5% auction house cut" },
            {
                check = "safety",
                label = "Count one lost deposit as a cost",
                tip = "As if the listing fails once and the deposit is lost.",
            },
            { check = "staleOn", label = "Say Scan when the price is old" },
            {
                box = function(o)
                    return o.staleOn
                end,
                rows = {
                    {
                        label = "Older than",
                        num = "staleNum",
                        min = 1,
                        max = 99,
                        choice = { key = "staleUnit", unpack(TIME_UNITS) },
                    },
                },
            },
        },
    },
    {
        title = "Bait Listings",
        place = "auction",
        folded = true,
        advanced = true,
        rows = {
            { text = "A low listing is left out as bait when:" },
            { label = "Listings looked at", num = "baitListings", min = 1, max = 100 },
            { label = "Below the usual price, times", num = "baitOutlier", min = 1, max = 20 },
            { label = "Below the next price, percent", num = "baitJump", max = 100 },
            { label = "Price slope, percent", num = "baitSlope", max = 100 },
        },
    },
    {
        title = "Mail",
        place = "mail",
        rows = {
            {
                label = "Auction character",
                name = "mailTo",
                tip = "The character who posts your auctions. At a mailbox on any other character, what you queued for Auction is ready to mail there. Leave empty for none.",
            },
            {
                check = "hideGameMail",
                label = "Hide the game's mail window",
                tip = "The mailbox is used from the Activity panel's Mailbox tab. Turn off to see the game's own window too.",
            },
            {
                check = "mailAutoSend",
                label = "Send every-visit mail on opening",
                tip = "For this character only. When on, items marked every visit go as soon as a mailbox opens, and Send shows what went. Off, Send All sends them.",
            },
            {
                check = "shareProfessions",
                account = true,
                label = "Share professions with Battle.net friends",
                onChange = function(on)
                    if on and ns.tellFriends then
                        ns.tellFriends()
                    end
                end,
                tip = "Tells Battle.net friends who use Going for a Song which professions your characters have, so their Mail to can suggest you. What friends share is shown either way.",
            },
            {
                label = "Disenchanter",
                name = "disenchanter",
                account = true,
                tip = "Who you mail gear to for disenchanting, for every character. Left empty, it is your one other character who is an Enchanter, if there is exactly one.",
            },
        },
    },
    {
        title = "History",
        place = "vendor",
        rows = {
            { check = "keepForever", label = "Keep vendor history forever" },
            {
                box = function(o)
                    return not o.keepForever
                end,
                rows = {
                    {
                        label = "Keep for",
                        num = "keepNum",
                        min = 1,
                        max = 999,
                        choice = { key = "keepUnit", unpack(KEEP_UNITS) },
                    },
                },
            },
            { clear = "vendor", label = "Clear vendor history" },
        },
    },
    {
        title = "History",
        place = "auction",
        rows = {
            { check = "auctionHistForever", label = "Keep auction history forever" },
            {
                box = function(o)
                    return not o.auctionHistForever
                end,
                rows = {
                    {
                        label = "Keep for",
                        num = "auctionHistNum",
                        min = 1,
                        max = 999,
                        choice = { key = "auctionHistUnit", unpack(KEEP_UNITS) },
                    },
                },
            },
            {
                label = "Auction sales show",
                choice = {
                    key = "auctionProfit",
                    wide = true,
                    { "received", "After the cut" },
                    { "gain", "Above vendor" },
                },
                tip = "After the cut: what the sale paid you. Above vendor: that less what the vendor would have paid.",
            },
            { clear = "auction", label = "Clear auction history" },
        },
    },
    {
        title = "History",
        place = "mail",
        rows = {
            { text = "Mail history is kept by the mail library, which clears it in its own settings." },
        },
    },
    {
        title = "Bank",
        rows = {
            {
                check = "awayBannerHide",
                account = true,
                invert = true,
                label = "Show Away Banner",
                tip = "The banner under the Activity window's top row that says a place is shown as last seen. Hidden, an Away tag by the place list still marks it.",
                onChange = function()
                    if ns.activity and ns.activity.frame and ns.activity.frame:IsShown() then
                        ns.activity.paintTabs()
                    end
                end,
            },
        },
    },
    {
        title = "Item tooltips",
        rows = {
            { check = "tipVendor", label = "Show the vendor price" },
            { check = "tipAuction", label = "Show the auction price" },
            { check = "tipDisenchant", label = "Show what disenchanting it is worth" },
            {
                box = function(o)
                    return o.tipDisenchant ~= false
                end,
                rows = {
                    { check = "tipMaterials", label = "List the materials it can give" },
                },
            },
        },
    },
    {
        title = "Professions window",
        rows = {
            {
                check = "craftCost",
                label = "Craft cost in the professions window",
                tip = "Under a recipe's reagents: what the reagents cost, what the result sells for and the profit after the auction house cut.",
            },
        },
    },
    {
        title = "Window",
        rows = {
            { check = "minimapHide", account = true, invert = true, label = "Show the minimap icon" },
            {
                label = "Window scale",
                choice = { key = "bagScale", { 0.9, "90%" }, { 1, "100%" }, { 1.15, "115%" }, { 1.3, "130%" } },
                tip = "The size of text and icons in the bag, bank and guild bank windows. Drag a window's corner to change its area.",
            },
            { check = "bagsHideEmpty", label = "Hide empty categories" },
            { check = "keepFilter", label = "Keep the category filter between views" },
            { check = "linkPreview", label = "Ctrl+Shift+click opens the chat box first" },
            {
                button = "Reset window layout",
                tip = "Docks the Activity panel beside Inventory again, at its first size.",
                onClick = function()
                    if ns.activity then
                        ns.activity.resetLayout()
                    end
                end,
            },
        },
    },
}
ns.SETTINGS = SECTIONS
