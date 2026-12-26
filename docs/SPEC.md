# MissedThat specification

Status: in progress. Step A (issue #7) exists in `MissedThat/` (`Store.lua` and `Main.lua`), **tested in the simulator** on both clients, **not tested in the game**. Statements below are marked **decided**, **proposed**, **tested in the simulator**, or **not tested in the game**.

## Goals

MissedThat is a planned World of Warcraft addon for WoW Forever (interface 16001) and Classic Era (interface 11509) (**decided**).

- Promise: see what you missed, and what to do about it, with less guesswork (**decided**).
- Keep a searchable history of notices from many addons, with useful summaries (**decided**).
- Stay optional. LibThatThat (LTT, [github.com/NullStatBonus/wow-libthatthat](https://github.com/NullStatBonus/wow-libthatthat)) shows notices. Issue [#110](https://github.com/NullStatBonus/wow-libthatthat/issues/110) there defines the shared-notice bus and a history listener. The bus is not in a LibThatThat release yet. MissedThat depends on #110 for LTT notices only (**decided**).
- License: MIT (**decided**).

## Not in scope (decided)

- Retail client at first.
- Per-addon code in the first version. Broad passive support through common libraries and shared game message areas comes first.
- LibDataBroker: it carries status, not notices.
- Replacing or moving boss alerts from DBM and BigWigs. Those stay where they are.
- LibNotify-1.0, unless an addon in use needs it.
- A second sales ledger. SellThat already tracks sales from seller mail.

## Later, not version 1 (decided, 2026-12-26)

- DBM and BigWigs details.
- Addons' own toasts.
- Game events.
- Showing captured notices from other addons on screen.
- SellThat summary.
- Daily counts.
- Guessing categories from words.
- Sound and taskbar flash.

## Decided behavior (2026-12-26)

- Target clients: WoW Forever (interface 16001) and Classic Era (interface 11509) (**decided**).
- Broad passive support through common libraries and shared game message areas comes before support for single addons (**decided**).
- Passive sources write to history only, so no notice shows twice (**decided**).
- Each capture source fails alone and can be turned off alone (**decided**).
- Types (**decided**; the list can still change): `event`, `question`, `error`, `status`, `update`, `reply`. Kept as a separate field from category.
- Categories (**decided**): `combat`, `group`, `loot`, `money` (sales and money), `quests`, `world` (rares and world events), `skills` (skills and reputation), `supplies` (supplies and cooldowns), `addons` (addon messages: updates, status, addon errors). A missing category is `other`. An unknown category from LibThatThat is kept as sent. These are the same names LibThatThat will use. Only player rules or the source set a category. Words are not used to guess it.
- Urgency (**decided**): use the source's own level when it gives one, otherwise a starting level from the capture method. Player rules can change it.
- Command replies are saved but hidden by default (**decided**).
- Muted addons are saved but hidden (**decided**).
- Never saved (**decided**):
  - Player chat and whispers.
  - Values the game marks as protected ("secret values"). MissedThat never compares, searches, or saves them.
  - Lines with a chat type id.
  - Addon lines in the same frame as player chat.
  - The game's own errors and pop-ups.
  - The combat log window.
  - LibDataBroker status text.

## Capture sources in version 1 (decided, 2026-12-26)

Version 1 records these sources:

1. Addon chat lines.
2. Pop-up questions.
3. AceConsole messages.
4. Addon error text.
5. Raid warnings (higher starting urgency).
6. LibSink (record without changing what it shows, and register MissedThat as an output a player can choose).
7. LibThatThat shared notices (moved into version 1 on 2026-12-26; see below).
8. LibToast (last in priority; record without changing what it shows).

LibNotify-1.0 is added only when an addon in use needs it (**decided**). LibDataBroker status text is never saved (**decided**).

Each source fails alone and can be turned off alone (**decided**).

Capture probing, sender detection by call stack (skipping library files), and rescanning when late libraries load have been **tested in the simulator** (`prototypes/capture-probe`, issue #1), **not tested in the game**.

### LibThatThat shared notices (decided for version 1, 2026-12-26; bus unreleased)

Record notices sent through the LibThatThat shared bus (`NullStatBonus/wow-libthatthat#110`). The owner moved this into the first version on 2026-12-26 so MissedThat is ready to integrate when the bus ships (**decided**).

The bus is not in a LibThatThat release yet. Until it ships, this can only be tested against a development copy (**not tested in the game**).

Scope (**decided**):

- Register one history listener. Do nothing when the loaded LibThatThat has no bus.
- Take the addon, title, detail, image, type, category (when present), urgency, and repeat count from the record. No sender detection is needed.
- Keep one entry per notice ID in a session. Later events update that entry.
- Keep what happened on screen: `shown`, `waited`, `skipped`, `muted`, `cancelled`, or `expired`.
- Do not record the same notice twice after a reload or when an event is replayed.
- The source can be turned off alone, like every other source.

Development-branch record details (unreleased, **not tested in the game**):

- Listener signature: `callback(result, record)`.
- Record fields: `id`, `sequence`, `source`, `sourceTitle`, `type`, `key`, `title`, `detail`, `image`, `urgency`, `requested`, `at`, `count`, `result`; `category` is planned (using the same category IDs as MissedThat).
- Extra or missing fields must be treated as normal.
- A new listener receives up to 100 stored events during the `ObserveNotices` call, so MissedThat's store must be ready before registering the listener.

Open (**proposed / unresolved**):

- `category` is planned on the LTT record but not yet in a release. Each addon still chooses its own `type` names, so they do not match the MissedThat types.

## Entry format and rules (tested in the simulator, not tested in the game)

History is saved per character in `SavedVariablesPerCharacter` (`MissedThatHistory`), and player rules are saved for all characters in `SavedVariables` (`MissedThatDB`) (**tested in the simulator**, **not tested in the game**). No character name is stored. Damaged entries are dropped on load, and data from a newer version is left alone (the session uses an empty table that is not saved).

Identical repeats share one entry, with a `count` and the last 20 timestamps in `times` (**tested in the simulator**, **not tested in the game**). There is no read flag on each entry and no `needs action` field: a notice is new when its `seq` number is higher than the last one read.

Player rules apply when shown, so a rule change also covers older notices (**decided**, part of the approved issue #5 mockup; **tested in the simulator**, **not tested in the game**; rule speed still needs to be measured in the game). A rule can change `hide`, `group`, `urgency`, or `category`. Rules cover either an addon, or lines like one notice (same addon, method, type, and title apart from numbers). The closer rule (lines like one notice) wins over an addon rule. An unknown sender can only have the second kind.

Each stored entry uses these saved field names (**tested in the simulator**, **not tested in the game**). Fields a source does not provide stay empty (a missing category is shown as `other`).

| Field | Values or notes |
| --- | --- |
| `seq` | Sequence number; a notice is new when `seq` is higher than the last one read |
| `at` | Latest timestamp |
| `addon` | Addon identifier when known |
| `name` | Display name of the addon or source |
| `method` | Capture method (`chat`, `popup`, `aceconsole`, `error`, `raid`, `libsink`, `ltt`, `libtoast`) |
| `sure` | Sender confidence (`known`, `likely`, `unknown`) |
| `type` | `event`, `question`, `error`, `status`, `update`, `reply` (**decided**, list can still change; separate from `category`; defaults to `event`) |
| `category` | `combat`, `group`, `loot`, `money` (sales and money), `quests`, `world` (rares and world events), `skills` (skills and reputation), `supplies` (supplies and cooldowns), `addons` (addon messages: updates, status, addon errors); missing is `other`; unknown from LibThatThat is kept as sent (**decided**, set only by source or player rule) |
| `title` | Short heading |
| `detail` | Body text |
| `image` | Icon or texture reference |
| `urgency` | `very_low`, `low`, `normal`, `high`, `emergency` (source level when given, otherwise `high` for `raid` and `normal` otherwise; rules can change it; **decided**) |
| `result` | `shown`, `waited`, `skipped`, `muted`, `cancelled`, `expired`, `recorded` |
| `count` | Number of grouped repeats |
| `times` | Up to the last 20 timestamps for identical repeats |
| `fresh` | How many repeats arrived since the last look |

## History window (decided design, not tested in the game)

The owner approved the history window mockup (issue #5, `prototypes/history-window`) on 2026-12-26 (**decided**, **not tested in the game**).

Passive sources go to history only (**decided**). Command replies are saved but hidden by default, and muted addons are saved but hidden (**decided**). Closing the window marks everything as read (**decided**). Player rules let the player set urgency, set a category, group, or mute an addon, and apply when shown so a rule change also covers older notices (**decided**; rule speed in the game still needs to be measured).

The first window will be built with LTT and includes (**decided**, **not tested in the game**):

- An unread count.
- A history list sorted by time or by addon.
- Search.
- Filters (including toggles for hidden command replies and muted addons).
- A rule editor opened from any entry with actions such as mute, set urgency, set category, and group.

## Organizing LibThatThat notices on screen (issue #6, `NullStatBonus/wow-libthatthat#135`)

Decided by the owner on 2026-12-26 (**decided**, **not tested in the game**):

- All notices are in one display by default.
- The player can separate any category, up to one display for each category.
- Size and appearance can change for one category or for all.
- A category can be muted or get a maximum urgency.
- MissedThat is the main place to configure this.
- Without MissedThat, addons that use LibThatThat control their own notices and the player sees no category choices.
- The full structure must be in the first LibThatThat bus release, so later versions do not risk compatibility.
- Showing captured notices from other addons on screen stays **later, not version 1** (**decided**).

Proposed (**proposed**, **not tested in the game**):

- MissedThat uses a supported LibThatThat call and never writes LibThatThat's saved tables.
- This settings UI needs its own mockup and owner approval, and the LibThatThat bus must be released first.

## History limits (decided, 2026-12-26)

- MissedThat keeps at most **5,000 entries per character**; when full, the oldest entry goes first (**decided**, **tested in the simulator**, **not tested in the game**).
- Entries older than **7 days** are dropped, checked at most once a minute (**decided**, **tested in the simulator**, **not tested in the game**).
- Identical repeats share one entry, with a count and the last 20 timestamps (**tested in the simulator**, **not tested in the game**).
- Daily counts are **later, not version 1** (**decided**).
- Timing in Lua 5.1 on a test machine, not in the game, with 5,000 entries (**tested in the simulator**, **not tested in the game**): adding a notice up to 0.04 ms, listing 4 ms, first search 17 ms, later searches 2 ms, loading 18 ms.

## Insights (proposed, not tested in the game)

- Catch-up since the player last looked (**proposed**, **not tested in the game**).
- Repeats grouped (**proposed**, **not tested in the game**).
- Items that still need action (**proposed**, **not tested in the game**).

Daily counts and SellThat summaries are **later, not version 1** (**decided**).

## SellThat integration (decided boundary; later, not version 1)

SellThat already tracks sales from seller mail. In a later version, SellThat should send MissedThat a short result such as "3 sold, 2 expired". MissedThat keeps no second ledger (**decided**).

## Privacy (decided)

- Nothing leaves the player's computer (**decided**).
- Never saved: player chat and whispers, protected values ("secret values"), lines with a chat type id, addon lines in the same frame as player chat, the game's own errors and pop-ups, the combat log window, and LibDataBroker status text (**decided**).
- Protected values are never compared, searched, or saved (**decided**).
- Known privacy gap: an addon that repeats a whisper later in its own words cannot be recognized.

## Build steps (proposed)

Each step should be usable on its own (**proposed**):

- **Step A** (issue #7, **tested in the simulator** on both clients, **not tested in the game**): `MissedThat/Store.lua` and `MissedThat/Main.lua` — store, entry format, rules, 7-day expiry, and 5,000-entry cap, with offline simulator tests.
- **Step B**: Shared message areas with sender detection, AceConsole, LibSink, and LibToast (last in priority).
- **Step C**: LibThatThat shared-notice listener (`wow-libthatthat#110`), ready to integrate when the bus ships (tested against a development copy until released).
- **Step D**: History window, search, filters, and rule editor (mockup approved in issue #5).
- **Step E**: Display settings for organizing LibThatThat notices on screen (issue #6, `wow-libthatthat#135`; after mockup approval and the LibThatThat bus release).
- **Later versions** (**decided** not version 1): game events, showing captured notices from other addons on screen, DBM and BigWigs details, addons' own toasts, SellThat summary, daily counts, sound and taskbar flash.

## Acceptance criteria (proposed, not tested in the game)

- No notice shows twice.
- No error in MissedThat reaches the source addon.
- Protected values and all excluded sources are never stored.
- Both clients (WoW Forever 16001 and Classic Era 11509) pass simulator tests, then an in-game check.
- Busy chat, combat, and instances have a measured cost in the game.
- Hooks cause no taint in the game.
- History survives `/reload` and login.
- 7-day expiry and the 5,000-entry cap work.
- The LTT listener does nothing when no bus is loaded and does not record the same notice twice after a reload or replay.
- Nothing leaves the player's computer.
