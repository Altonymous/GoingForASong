local _, ns = ...

local TIME_UNITS = { { "minutes", "minutes" }, { "hours", "hours" }, { "days", "days" }, { "weeks", "weeks" } }
local KEEP_UNITS = { { "hours", "hours" }, { "days", "days" }, { "weeks", "weeks" }, { "months", "months" } }

local SECTIONS = {
    {
        title = "Selling",
        place = "vendor",
        rows = {
            {
                check = "grayOn",
                label = "Sell grey items at a vendor",
                tip = "When ticked, grey items in your bags are sold each time a vendor opens.",
            },
            {
                check = "autoOnOpen",
                label = "Sell the Auto-Sell List when a vendor opens",
                tip = "When ticked, items on the Auto-Sell List are sold as soon as a vendor opens. Off, they wait until you sell them.",
            },
            {
                label = "Refill On Opening spends at most, gold",
                num = "vendorRefillLimit",
                max = 100000,
                tip = "Each visit, Refill On Opening buys only when the whole refill costs this much or less. Over it, nothing is bought.",
            },
            {
                label = "Repair prices last, minutes",
                tip = "How long an auction price is trusted when deciding whether an item is worth repairing. Older prices ask for a new scan.",
                num = "repairFreshMins",
                min = 1,
                max = 120,
            },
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
                tip = "How a new listing is priced: at the lowest price found, or undercutting it.",
                choice = { key = "postRule", wide = true, { "lowest", "Lowest found" }, { "undercut", "Undercut" } },
            },
            {
                box = function(o)
                    return o.postRule == "undercut"
                end,
                rows = {
                    {
                        label = "Undercut By",
                        tip = "How far below the lowest listing a new listing goes, as an amount or a percent.",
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
                tip = "How long new listings stay up. Longer listings cost a larger deposit.",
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
                tip = "The auction house must beat the vendor price by this much, as a percent or in copper, or the vendor wins.",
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
                        tip = "Whether the copper amount above is compared per item or per whole stack.",
                        choice = { key = "basis", { "item", "item" }, { "stack", "stack" } },
                    },
                },
            },
            {
                check = "cutOn",
                label = "Subtract the 5% auction house cut",
                tip = "When ticked, the 5% auction house cut comes off the auction price before it is compared with the vendor price.",
            },
            {
                check = "safety",
                label = "Count one lost deposit as a cost",
                tip = "As if the listing fails once and the deposit is lost.",
            },
            {
                check = "staleOn",
                label = "Say Scan when the price is old",
                tip = "When ticked, an item whose auction price is older than the age below shows Scan instead of a recommendation.",
            },
            {
                box = function(o)
                    return o.staleOn
                end,
                rows = {
                    {
                        label = "Older than",
                        tip = "How old an auction price may get before the item shows Scan.",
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
            {
                label = "Listings looked at",
                tip = "How many of the cheapest listings are checked for bait.",
                num = "baitListings",
                min = 1,
                max = 100,
            },
            {
                label = "Below the usual price, times",
                tip = "Listings priced more than this many times the middle listing are left out of the check.",
                num = "baitOutlier",
                min = 1,
                max = 20,
            },
            {
                label = "Below the next price, percent",
                tip = "How much cheaper than the next listing a low listing must be to count as bait.",
                num = "baitJump",
                max = 100,
            },
            {
                label = "Price slope, percent",
                tip = "How much that gap must grow as more of the stock sits below it.",
                num = "baitSlope",
                max = 100,
            },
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
            {
                check = "keepForever",
                label = "Keep vendor history forever",
                tip = "When ticked, vendor history is never trimmed. Off, entries older than Keep For are removed.",
            },
            {
                box = function(o)
                    return not o.keepForever
                end,
                rows = {
                    {
                        label = "Keep for",
                        tip = "How long vendor history is kept before older entries are removed.",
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
            {
                check = "auctionHistForever",
                label = "Keep auction history forever",
                tip = "When ticked, auction history is never trimmed. Off, entries older than Keep For are removed.",
            },
            {
                box = function(o)
                    return not o.auctionHistForever
                end,
                rows = {
                    {
                        label = "Keep for",
                        tip = "How long auction history is kept before older entries are removed.",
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
        title = "Item Tooltips",
        rows = {
            {
                check = "tipVendor",
                label = "Show the vendor price",
                tip = "When ticked, item tooltips show what a vendor pays for the item.",
            },
            {
                check = "tipAuction",
                label = "Show the auction price",
                tip = "When ticked, item tooltips show the item's last auction price.",
            },
            {
                check = "tipDisenchant",
                label = "Show what disenchanting it is worth",
                tip = "When ticked, item tooltips show what disenchanting the item is worth at auction prices.",
            },
            {
                box = function(o)
                    return o.tipDisenchant ~= false
                end,
                rows = {
                    {
                        check = "tipMaterials",
                        label = "List the materials it can give",
                        tip = "When ticked, item tooltips also list the materials disenchanting can give.",
                    },
                },
            },
        },
    },
    {
        title = "Professions Window",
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
            {
                check = "minimapHide",
                account = true,
                invert = true,
                label = "Show the minimap icon",
                tip = "When ticked, the Going for a Song icon shows on the minimap, for every character.",
            },
            {
                label = "Window scale",
                choice = { key = "bagScale", { 0.9, "90%" }, { 1, "100%" }, { 1.15, "115%" }, { 1.3, "130%" } },
                tip = "The size of text and icons in the bag, bank and guild bank windows. Drag a window's corner to change its area.",
            },
            {
                check = "bagsHideEmpty",
                label = "Hide empty categories",
                tip = "When ticked, categories with nothing in them are hidden from the sidebar and the bag list.",
            },
            {
                check = "keepFilter",
                label = "Keep the category filter between views",
                tip = "When ticked, the picked category stays picked when you switch views. Off, switching clears it.",
            },
            {
                check = "linkPreview",
                label = "Ctrl+Shift+click opens the chat box first",
                tip = "When ticked, Ctrl+Shift+click puts the item link in the chat box to check first. Off, it sends the link at once.",
            },
            {
                button = "Reset Window Layout",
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
