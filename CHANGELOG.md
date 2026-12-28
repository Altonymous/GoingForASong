# Changelog

## Unreleased

**Added**
- Drag the corner at the bottom right to resize the window; double-click it to go back to the usual size.
- Click a column header in the Advisor (Item, Tags, Vendor, AH, Profit, Recommendation) to sort inside each category; click again to reverse, a third time to reset.
- Items that keep expiring unsold are no longer recommended for the auction house, and their row is tinted yellow with "Auction record: sold 1, failed 3" in the tooltip.
- Right-click an item, then Keep an amount, to sell, post or mail only what is above that amount.
- A Reagent Bag group in the Advisor, for items in the reagent bag.
- Your EllesmereUI Bags choices are brought into Categorizor once, for the items its defaults would leave in Miscellaneous.
- A bag window (/gfas bags, or a key binding): every item under its category, with a sidebar of categories and a Gear Sets section (one entry per equipment set), search, sorting by column, foldable headers, and the vendor, AH and profit values. It also opens and closes with your existing bags.

**Changed**
- Keep an amount now holds wherever you post or mail from, whether the item is queued once, always or not at all.
- An item nobody is selling is priced from history (the last Auctionator scan, else the last price seen) instead of being blocked.
- Selling never asks for confirmation; the vendor's buyback tab covers a mistake.
- Bind-on-pickup, quest and account-bound items always count as bound, so they are never recommended for the auction house.
- Categories come from Categorizor, now a required addon, instead of EllesmereUI Bags; history keeps each sale's category through renames.

**Fixed**
- The window now closes with the mailbox, even when the game never says the mailbox closed.

**Removed**
- Post All: click an item to post it from its own window, as before.
- The Actions button (Queue All, Remove All) in the Advisor, which did nothing.
- The Ask before selling options, the "do not ask again" lists and the Warnings Off tab, since selling no longer asks.

## 2.0 (2026-12-07)

**Added**
- Four tabs: Advisor, History, Rules and Options.
- One Advisor list with a Recommendation column (Vendor, Auction or Scan), search, and All Items, Auction, Vendor and Scan sub-tabs with counts.
- Left-click sells at a vendor, opens the Mail panel at a mailbox or the Prices panel at the auction house, and queues the item anywhere else.
- Right-click opens a menu; middle-click ignores the item.
- Queue items for your next vendor, mailbox or auction house visit, once or always, with tags saying how long and where.
- A Mail panel with a quantity and a recipient, splitting off part of a stack first; Send all sends everything queued.
- A Prices panel that reads live auction listings and lets you pick price, quantity and duration before you post.
- History with Vendored, Mailed and Auctioned, each with its own search, keep time and grouping.
- Rules with the Auto-Sell, Ignored and Warnings Off lists; drag an item from your bags onto any of them.
- Ignored items can apply to one, some or all characters, for a time or some levels.
- A key binding to show or hide the window, and an option to hide the minimap icon.
- Bound and bind-on-equip marks on the item icon.

**Changed**
- Items no vendor buys now show too, and quest items show only when a vendor buys them.
- New stacks join the others instead of landing at the bottom, and a sale never moves the rows below it.
- Settings are kept per character, and mail and auction history per ruleset and faction.
- Options is reorganized into Selling, Recommendations, Auction, History, Display and Keys; keys work only over an item in the window.
- Folder tabs, a wider window, a search box with a clear button, and matching checkboxes and menus, following EllesmereUI, ElvUI or the plain look.
- ForeverMail's mailbox window is recognised.

**Removed**
- ForeverMail's Sells column.

## 1.0 (2026-12-05)

**Fixed**
- Gear shows the correct Auctionator price; gear with a suffix or higher item level used to show a much lower price and land in the Queue.

## 0.3 (date not recorded)

**Fixed**
- The window no longer covers an open profession window: it moves to its right, and back beside the vendor when there is no room.

## 0.2 (date not recorded)

**Added**
- Sales made another way (the junk button, other addons, bag right-clicks) appear on the Sold tab as "Other".

**Changed**
- The Queue tab always shows; while the queue rule is off it explains the rule and has a button to turn it on.
- Stacks of the same item sit next to each other, biggest first.

**Fixed**
- Soulbound items your character cannot use no longer ask for confirmation.
- The Group By dropdown no longer wraps onto two lines.

## 0.1 (date not recorded)

**Added**
- First public release: a vendor side panel with Sell, Queue, Sold and Options tabs.
- Click actions you can change: sell, hide, sell automatically or do nothing.
- A confirmation window for gear set, soulbound, rare and better, bind-on-equip and high-value items.
- A Queue with a percent or amount limit, the 5% AH cut, a stale price skip, a failed listing option, and Sells and Needs columns.
- Sold history with buyback marks and a keep time.
- Auto-sell for gray items and a list, never touching gear set items.
- Grouping by EllesmereUI Bags categories, and the EllesmereUI, ElvUI or plain look with a window size option.
