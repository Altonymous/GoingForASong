# Changelog

## 2.0

A large redesign. The window now has four tabs: Advisor, History, Rules and Options.

**Advisor**
- One Advisor list with a Recommendation column (Vendor, Auction or Scan), search, and sub-tabs for All Items, Auction, Vendor and Scan, each with a count.
- Left-click acts: it sells at a vendor, opens a Mail panel at a mailbox or a Prices panel at the auction house, and queues the item anywhere else. Right-click opens a menu. Middle-click ignores the item.
- Queue items for the next vendor, mailbox or auction house visit, once or always. Tags show how long and where. Queued only narrows the list to what you queued. Actions has Queue All and Remove All for the rows shown.
- Items that no vendor buys now show too, and quest items show only when a vendor buys them. New stacks of an item join the others instead of landing at the bottom, and a sale never moves the rows below it.
- Bound and bind-on-equip show on the item icon.

**Mail and Auction**
- A Mail panel with a quantity and who to send to. A part of a stack is split off first. Send all sends everything queued.
- A Prices panel reads the live auction house listings, with retries, and lets you pick a price, quantity and duration before you post. The game allows one post per click, so Post is the only button that posts.

**History, Rules and Options**
- History has Vendored, Mailed and Auctioned, each with its own search, keep time and grouping (day or EllesmereUI categories).
- Rules holds the Auto-Sell, Ignored and Warnings Off lists. Drag an item from your bags onto any of them.
- Ignored items can apply to one character, some, or all, and last for a time or some levels.
- Settings are kept for each character, and mail and auction history for each ruleset (PvE, PvP, RP PvE, RP PvP) and faction.
- Options is reorganized into Selling, Recommendations, Auction, History, Display and Keys. Keys for the item actions work only over an item in the window, so no game key bindings are touched.

**Look**
- Folder tabs and sub-tabs, a wider window, a search box with a clear button, and matching checkboxes and menus. The window follows EllesmereUI, ElvUI or the plain look.
- A key binding to show or hide the window (Key Bindings, AddOns, Going for a Song), and an option to hide the minimap icon.
- ForeverMail's Sells column is gone, and its mailbox window is recognised.

## 1.0

- Gear now shows the correct Auctionator price. Before, gear with a suffix or a higher item level could show a much lower AH price, which wrongly put it in the Queue.


## 0.3 (alpha)

- The window no longer covers an open profession window. It moves to the right of it, and goes back beside the vendor window when there is no room.


## 0.2 (alpha)

- The Queue tab always shows. While the queue rule is off it explains the rule and has a button to turn it on.
- Sales made another way (the game's junk button, other addons, bag right-clicks) now appear on the Sold tab as "Other".
- Soulbound items your character cannot use no longer ask for a confirmation.
- Stacks of the same item now sit next to each other in the lists, biggest stack first.
- The Group By dropdown no longer wraps onto two lines.


## 0.1 (alpha)

First public release.

- Vendor side panel with Sell, Queue, Sold and Options tabs.
- Click actions that can be changed in Options: sell, hide, sell automatically, do nothing.
- Confirmation window for gear set, soulbound, rare and better, bind-on-equip and high-value items.
- Queue with a percent or amount limit, the 5% AH cut, a stale price skip, a failed listing safety option, and Sells and Needs columns.
- Sold history with buyback marks and a keep-time setting.
- Auto-sell for gray items and a list, never touching gear set items.
- Grouping by EllesmereUI Bags categories.
- Matches EllesmereUI, ElvUI or the plain look. Window size option.
