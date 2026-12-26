# MissedThat specification

Status: planning only. No addon code exists yet. Sections below mark each item as **decided**, **proposed**, or **not tested**.

## Goals

MissedThat is a planned World of Warcraft addon for WoW Forever and Classic Era.

- Promise: see what you missed, and what to do about it, with less guesswork.
- Keep a searchable history of notices from many addons and from the game, with useful summaries.
- Stay optional. LibThatThat (LTT, [github.com/NullStatBonus/wow-libthatthat](https://github.com/NullStatBonus/wow-libthatthat)) shows notices. Issue [#110](https://github.com/NullStatBonus/wow-libthatthat/issues/110) there defines the shared notice format, the stack, and a history listener. MissedThat depends on #110 for LTT notices only.
- License: MIT.

## Not in scope (decided)

- Retail client at first.
- Per-addon code in the first version. Broad passive support through common libraries and shared game message areas comes first.
- LibDataBroker: it carries status, not notices.
- Replacing or moving boss alerts from DBM and BigWigs. Those stay where they are.
- LibNotify-1.0, unless an addon in use needs it.
- A second sales ledger. SellThat already tracks sales from seller mail.

## Decided behavior

- Target clients: WoW Forever (interface 16001) and Classic Era (interface 11509).
- Broad passive support through common libraries and shared game message areas comes before support for single addons.
- Passive sources write to history only, so no notice shows twice.
- The player can promote a sender to toasts, set its urgency, group it, or mute it. These rules are how a player normalizes messages.
- Skip values the game marks as protected ("secret values"). Never compare, search, or save them.
- Each capture source fails alone and can be turned off alone.
- Starting game events: mail, auctions, loot, skill gains, and deaths. Whispers are off by default for privacy.
- First insights: catch-up since the player last looked, repeats grouped, and items that still need action (such as unopened mail).
- Boss alerts from DBM and BigWigs stay where they are.

## Capture sources (decided order)

1. LTT through `wow-libthatthat` issue #110.
2. LibToast-1.0 and LibSink-2.0: record without changing what they show, and register MissedThat as a LibSink output that a player can choose.
3. AceConsole-3.0 chat messages.
4. Chat frame messages, raid warnings, error text, and pop-up questions. Find the sender when possible; otherwise mark it unknown.

LibNotify-1.0 is added only when an addon in use needs it. LibDataBroker is left out because it carries status, not notices.

Each source fails alone and can be turned off alone.

## Entry format (proposed, not tested)

Each stored entry has these fields. Fields a source does not provide stay empty.

| Field | Values or notes |
| --- | --- |
| `id` | Entry identifier |
| `time` | Timestamp |
| `character key` | Character identifier |
| `source id` | Stable source identifier when known |
| `source name` | Display name of the source |
| `capture method` | `ltt`, `libtoast`, `libsink`, `aceconsole`, `chat`, `raid`, `error`, `popup`, `game` |
| `sender confidence` | `known`, `likely`, `unknown` |
| `type` | Notice category |
| `title` | Short heading |
| `detail` | Body text |
| `image` | Icon or texture reference |
| `urgency` | `very low`, `low`, `normal`, `high`, `emergency` |
| `result` | `shown`, `waited`, `skipped`, `muted`, `recorded` |
| `repeat count` | Number of grouped repeats |
| `read state` | Read or unread |
| `needs action` | Flag for items that still need player action |

## Rules and first screens (proposed, not tested)

Passive sources go to history only (decided). Rules let the player normalize messages across sources (decided).

The first UI will be built with LTT and will include:

- An unread count.
- A history list sorted by time or by addon.
- Search.
- Filters.
- A rule editor opened from any entry with actions such as "always mute", "show as toast", "set urgency", and "group".

## History (decided shape, limits not tested)

- MissedThat keeps full entries for 7 days per character with a size cap.
- MissedThat keeps small daily counts for 90 days. Weekly habits and sales trends need more than one week.
- Both the 90-day window and the size cap value need measurement (not tested).

## Insights (decided first set)

- Catch-up since the player last looked.
- Repeats grouped.
- Items that still need action, such as unopened mail.

## SellThat integration (decided boundary)

SellThat already tracks sales from seller mail. SellThat should send MissedThat a short result such as "3 sold, 2 expired". MissedThat keeps no second ledger.

## Privacy (decided)

- Nothing leaves the player's computer.
- Whispers are off by default.
- Skip protected values ("secret values"). MissedThat never compares, searches, or saves them.

## Build steps (proposed)

Each step should be usable on its own:

- **Step A**: Store, entry format, rules, expiry, and size cap, with offline tests.
- **Step B**: LibToast-1.0, LibSink-2.0, and AceConsole-3.0 capture.
- **Step C**: Shared message areas with sender detection.
- **Step D**: History screen, search, and rules.
- **Step E**: Game events and catch-up summary.
- **Step F**: LTT history listener after `wow-libthatthat` issue #110 ships. Before a release, LTT tests its shared notices through its `!LTTLatest` test addon. MissedThat can build and test its listener against that same build.
- **Step G**: SellThat summary and daily counts.

## Acceptance criteria (proposed, not tested)

- No notice shows twice.
- No error in MissedThat reaches the source addon.
- Protected values are never stored.
- Both clients (WoW Forever 16001 and Classic Era 11509) pass offline tests, then an in-game check.
- Busy chat has a measured cost.
- History survives `/reload` and login.
- Expiry and size cap work.
- Nothing leaves the player's computer.
