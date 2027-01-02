# Going for a Song

A WoW Forever bag window that sorts every item under its category and shows what it is worth at the vendor and the auction house.

| | |
|---|---|
| Status | in development: the bag window has taken the Advisor's place; posting and mailing from the Actions column come next |
| Works with | WoW Forever, client 1.60.1, Interface 16001 |
| Depends on | Songbook 1.3 or later, for item categories; Syndicator, for your bank, guild bank and other characters away from them; Signed, Sealed, Delivered, for sending mail and the mail history; Going Rate, for auction prices, price checks, posting and the auction history; EllesmereUI or ElvUI set the look |
| License | All rights reserved, see LICENSE.txt (free to download and use from the official CurseForge page) |

## Quick start

```text
Install from CurseForge, then open your bags.
The bag window opens beside them: pick a category on the left, or search.
```

## Install

| Step | Do this |
|---|---|
| 1 | Install Going for a Song from CurseForge; the app installs Songbook, Syndicator, Signed, Sealed, Delivered and Going Rate with it. |
| 2 | Type `/reload` in game, or log in. |
| 3 | Open your bags, type `/gfas bags`, or click the minimap icon. To make this your only bag window, turn off EllesmereUI Bags (`/gfas takeover` asks). |

## Concepts

| Term | Means |
|---|---|
| Category | Where Songbook files an item; the sidebar shows each one with a count |
| Recent Items | The last 15 items you gained, newest first; logging in marks nothing |
| Needs a Scan | Items whose auction price is missing or older than the Say Scan setting; look them up at the auction house |
| History | What left your bags, grouped by day (or category, or none): sold, mailed, posted, or sold at auction, with when, how many and the gold; Clear history empties the Vendored part |
| Gear Sets | One sidebar entry per equipment set; an item keeps its own category as well |
| Profit | What the auction house pays after the 5% cut, minus what the vendor pays |
| Top bar | Hearthstone takes you home, Bags shows the bag bar, Sort Items sorts your bags, Keyring lists your keys |
| Item row | Works like a bag slot: left-click picks the item up, drag moves it, right-click uses it, and modified clicks do what they do in your bags |
| Row keys | Middle-click protects or unprotects the item; Alt+click on a row's values queues what is recommended once, Alt+right-click every visit |
| Actions | Auction, Vendor, Mail, Bank and Protect on each row; a click queues the item for that place, a right-click every visit (Vendor every visit is the Auto-Sell List); at a vendor, Vendor sells at once, and at the bank, Bank deposits |
| Queue | An item waiting for its action: left-click queues it once (a check over the dimmed icon), right-click every visit (green circling arrows), the same click again takes it off; each item waits for one action |
| Footer counts | Per action, the items queued for it, then in brackets those recommended for it, whatever you queue; a click shows just those items; hover your money for what they are worth |
| Drop here | Shows while you hold an item from outside your bags; drop it there to put it in your first free slot; with gear from your character, rows that cannot take its slot dim |
| Protected | An item the addon leaves alone, on this character, some or all of them, always or for a time (set in the Protect box): its Protect button lit and its row slightly dimmed; it cannot be traded, disenchanted or deleted from the bag window, and Auction, Vendor and Mail ask first (Yes goes through once, or with Remove Protection ticked, unprotects it) |
| Bank window | Opens at a banker in place of the game's bank: the same sidebar and columns for your bank, no Actions; each row works like a bank slot (right-click takes the item to your bags), with Bags (the bank's bag slots, and buying the next one), Sort Items and Deposit Reagents; away from the banker, the bag window's Bank icon shows it as Syndicator last saw it |
| Guild Bank window | Opens at the guild bank in place of the game's: the same sidebar and columns for the guild's tabs, no Actions; Tabs to pick or buy a tab, Log, Money log and Info in the sidebar, and the day's withdraw allowance with Deposit and Withdraw money in the footer; away from it, the bag window's Guild Bank icon shows it as Syndicator last saw it, with the time of your last visit in the footer |
| Switch character | In the bags and bank windows: shows another character's bags or bank as Syndicator last saw them, read-only, and in the guild bank window every guild bank Syndicator has seen |
| Auto-sell | Items in Songbook's Junk category, and the Auto-Sell List, sell as soon as a vendor opens and show as Vendor every visit; right-click Vendor on one to keep it; gear set items never sell this way |

## Reference

| Call | Arguments | Returns | Notes |
|---|---|---|---|
| `/gfas bags` | none | shows or hides the bag window | It also opens and closes with your existing bags |
| Bag window key binding | Key Bindings, AddOns, Going for a Song | shows or hides the bag window | No key is bound by default |
| Minimap icon | click | shows or hides the bag window | Drag it to move it |

### Examples

```text
-- see only your fishing gear: click Fishing in the sidebar
-- find an item: type part of its name in Search...
-- sort by worth: click the Vendor, Auction or Profit header; click again to reverse
-- fold a group: click its header
-- bank your herbs on the next visit: click their Bank button anywhere, then open the bank
```

## Settings

| Setting | Default | Effect |
|---|---|---|
| Sell grey items at a vendor | on | Sells what Songbook files as Junk every time a vendor opens |
| Sell the Auto-Sell List when a vendor opens | on | Sells the Auto-Sell List when a vendor opens |
| More than vendor by | 20 percent | The auction house must beat the vendor by this much, in percent or copper, to be recommended |
| Count the amount per | item | With a copper amount, whether it is counted per item or per stack |
| Subtract the 5% auction house cut | on | Profit over vendor counts what you get after the cut |
| Count one lost deposit as a cost | off | Profit over vendor counts one failed listing's deposit |
| Say Scan when the price is old | on, 3 days | Recommends a scan once the saved auction price is older than this |
| Price | Undercut by 1 copper | Posting price: the lowest found, or undercut by copper, silver, gold or percent |
| Listings last | 8 hours | Default listing duration |
| Bait rules | 15 listings, 3 times, 5 percent, slope 50 percent | How a low listing is judged bait and left out |
| Repair prices last | 15 minutes | How long a checked repair price counts as fresh |
| Auction character | none | The character who posts your auctions: at a mailbox on any other character, what you queued for Auction is ready to mail there |
| Share professions with Battle.net friends | asked once | Tells friends who use Going for a Song which professions your characters have; nothing is sent until you say yes. What friends share shows either way |
| Disenchanter | your one Enchanter | Who gear goes to for disenchanting, for every character; first in Mail to for green to epic gear |
| Open the Mail view when a mailbox opens | on | The window moves to Mail at a mailbox |
| Hide the game's mail window | on | At a mailbox only this window shows; off, the game's own mail window shows beside it |
| Keep Vendored and Auctioned history | forever | Or for a number of hours, days, weeks or months |
| Auction sales show | After the cut | In History, a sale at auction shows what it paid you, or that less the vendor price |
| Show the minimap icon | on | Shared by all your characters |
| Window scale | 100% | Text and icon size of the bag, bank and guild bank windows |
| Hide empty categories | on | Categories and gear sets with nothing in the bags stay out of the sidebar |
| Keep the category filter between views | off | The picked category stays picked when the view changes |
| Ctrl+Shift+click opens the chat box first | off | Also `/gfas preview` |

Click the cog on the top bar to change these in the Settings panel beside the window.

## Behavior and limits

| Situation | What happens |
|---|---|
| An item never seen at the auction house | No auction price, so it shows the vendor price only until the auction house is checked |
| An item's data is still loading | It sits under Loading until the game sends it |
| Selling | No confirmation; the vendor's buyback tab covers a mistake |
| Disenchanting | Disenchant gear from the game's spell; a row has no cast button, as the game allows a cast only from a secure button, which cannot be added or changed in combat |
| Settings and history | Settings and the window's place and size are kept per character; mail and auction history per ruleset and faction |

## Versioning

| Promise | Detail |
|---|---|
| Interface version | `## Interface: 16001` and `## Version` in GoingForASong.toc; the version changes with each CurseForge release |
| Breaking changes | Saved settings carry over between versions; anything removed is listed under Removed in CHANGELOG.md |

## Development

| Task | Command |
|---|---|
| Run tests | `luajit tests/test_logic.lua && luajit tests/test_bags.lua && luajit tests/smoke.lua` (LuaJIT speaks Lua 5.1, as the game does) |
| Install locally | none: this folder is the installed copy |
| Disenchant data | `python3 -I tools/gen_disenchant.py ~/Projects/personal/wow-data > DisenchantData.lua`, from ItemDisenchantLoot.1.60.1.71091.csv (wago.tools) and DisenchantResults.csv; `python3 -I -m unittest discover -s tests -p "test_gen_*.py"` tests it |
| Release | Bump `## Version` in the toc and CHANGELOG.md, tag `vX.Y`, push; CurseForge packages it with `.pkgmeta` |

## Changelog

See [CHANGELOG.md](CHANGELOG.md).
