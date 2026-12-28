# Going for a Song

Stop guessing what your loot is worth: a WoW Forever addon that tells you whether to vendor, mail or auction each bag item, then does it in a click where you are.

| | |
|---|---|
| Status | stable, version 2.0 (unreleased changes in CHANGELOG.md; a bag-window rewrite is planned) |
| Works with | WoW Forever, client 1.60.1, Interface 16001 |
| Depends on | Categorizor, for item categories; Auctionator is optional and gives the auction prices, EllesmereUI or ElvUI set the look |
| License | All rights reserved, see LICENSE.txt (free to download and use from the official CurseForge page) |

## Quick start

```text
Install from CurseForge, then open a vendor, a mailbox or the auction house.
The window opens beside it: each bag item shows Vendor, Auction or Scan. Click an item to act.
```

## Install

| Step | Do this |
|---|---|
| 1 | Install Going for a Song from CurseForge; the app installs Categorizor with it (add Auctionator for auction prices). |
| 2 | Type `/reload` in game, or log in. |
| 3 | Open a vendor, mailbox or auction house, or click the minimap icon. |

## Concepts

| Term | Means |
|---|---|
| Recommendation | Vendor, Auction or Scan for each item, from the vendor price, the Auctionator price, the AH cut and the item's auction record |
| Scan | The AH price is missing or older than the limit in Options, so check it before deciding |
| Queue | An item marked for your next vendor, mailbox or auction house visit, once or always |
| Keep an amount | Only what is above that amount is sold, posted or mailed |
| Auto-Sell List | Items that sell as soon as a vendor opens; gear set items never sell this way |
| Ignored | Items the addon leaves alone, for one character, some or all, for a time or some levels |
| Failing at auction | An item whose record says it sells too rarely to beat the vendor; its row is tinted yellow |

## Reference

| Call | Arguments | Returns | Notes |
|---|---|---|---|
| `/gfas icons` | none | prints to chat | Shows the candidate icons for the action buttons |
| `/gfas bags` | none | shows or hides the bag window | Every item in your bags under its category |
| Key binding | Key Bindings, AddOns, Going for a Song | shows or hides the window | No key is bound by default |
| Bag window key binding | Key Bindings, AddOns, Going for a Song | shows or hides the bag window | No key is bound by default |

### Examples

```text
-- sell an item now: open a vendor, left-click its row
-- queue an item for later: left-click its row away from a vendor, mailbox or auction house
-- keep five of a stack: right-click the row, Keep an amount, 5
-- ignore an item: middle-click its row
```

## Settings

| Setting | Default | Effect |
|---|---|---|
| Sell gray items | on | Sells poor quality items every time a vendor opens |
| Sell the Auto-Sell List | on | Sells the Auto-Sell List when a vendor opens |
| Vendor limit | 20 percent | The Advisor says Vendor when the AH pays less than this much more |
| Subtract the 5% AH cut | on | Compares what you would really receive |
| Count one failed listing as a cost | off | Takes one deposit off the profit before comparing |
| Skip old AH prices | on, 3 days | Items with an older price say Scan |
| Show my queue at the mailbox and auction house | on | Opens the Advisor filtered to what you queued |
| Auction price | Undercut by 1 copper, 8 hours | How queued items are priced and listed |
| Group the Advisor by | Categories | Categorizor's categories, with Reagent Bag first; None shows one list |
| Window size | Large | Scales the whole window |
| Show the minimap icon | on | Turn off if you open the window with a key |

## Behavior and limits

| Situation | What happens |
|---|---|
| Auctionator missing | No AH prices, so items show the vendor price only |
| Nobody is selling an item | It is priced from history: the last Auctionator scan, else the last price seen |
| Bound or quest item | Never recommended for the auction house |
| Selling | No confirmation; the vendor's buyback tab covers a mistake |
| Posting | The game allows one post per click, so each item is posted from its own window |
| Settings and history | Settings are kept per character; mail and auction history per ruleset and faction |

## Versioning

| Promise | Detail |
|---|---|
| Interface version | `## Interface: 16001` and `## Version` in GoingForASong.toc; the version changes with each CurseForge release |
| Breaking changes | Saved settings carry over between versions; anything removed is listed under Removed in CHANGELOG.md |

## Development

| Task | Command |
|---|---|
| Run tests | `lua5.4 tests/test_logic.lua && lua5.4 tests/smoke.lua` |
| Install locally | none: this folder is the installed copy |
| Release | Bump `## Version` in the toc and CHANGELOG.md, tag `vX.Y`, push; CurseForge packages it with `.pkgmeta` |

## Changelog

See [CHANGELOG.md](CHANGELOG.md).
