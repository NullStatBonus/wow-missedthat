# MissedThat specification

Status: in progress. Step A (issue #7: `Store.lua` and `Main.lua`), Step B (issue #9: `Sender.lua`, `Capture.lua`, and `Sources/`), Step D (issue #11: `Window.lua` and `Minimap.lua`, using embedded LibThatThat v1.0.20), and `Interest.lua` exist in `MissedThat/`. They are **tested in the simulator** on both clients (Step B with the real libraries) and ran in the game on 2026-12-26 on WoW Forever 1.60.1 (71619) and Classic Era 1.15.9 (71313). Seen in the game: capture, sender names (for example SellThat, KeepThat, Zygor), saving across a reload, and the window opening and keeping its place. Not yet proven in the game: the window during a fight, search, filters, rules and undo, the minimap button, whispers staying out, the filter for the game's own errors, and what is shown first. The earlier capture prototype (`prototypes/capture-probe`, not the Step B code) ran briefly in the game on WoW Forever (see [docs/RESEARCH.md](RESEARCH.md)). Statements below are marked **decided**, **proposed**, **tested in the simulator**, **seen in the game**, or **not tested in the game**.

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
  - The game's own errors and pop-ups. MissedThat remembers the text of `UI_ERROR_MESSAGE`, `UI_INFO_MESSAGE`, and `SYSMSG` until the next frame. A notice with the same text in the same frame is not recorded, even when another addon shows it again (**not tested in the game**).
  - The combat log window.
  - LibDataBroker status text.

## Capture sources in version 1 (decided, 2026-12-26)

Version 1 records these sources:

1. Addon chat lines.
2. Pop-up questions.
3. AceConsole messages.
4. Addon error text.
5. Raid warnings (higher starting urgency).
6. LibSink (recorded at its `Pour` function, whatever output the player chose, without changing what it shows, and registered as an output named `MissedThat` that a player can choose).
7. LibThatThat shared notices (moved into version 1 on 2026-12-26; see below).
8. LibToast (last in priority; record without changing what it shows).

LibNotify-1.0 is added only when an addon in use needs it (**decided**). LibDataBroker status text is never saved (**decided**).

Each source fails alone and can be turned off alone (**decided**).

Step B (issue #9) now implements recording from chat, error text, raid warnings, pop-ups, AceConsole, LibSink (also as an output named `MissedThat`), and LibToast in `MissedThat/Sender.lua`, `MissedThat/Capture.lua`, and `MissedThat/Sources/` (**tested in the simulator** on both clients with the real libraries; ran in the game on 2026-12-26 on WoW Forever 1.60.1 (71619) and Classic Era 1.15.9 (71313), where senders were named — for example SellThat, KeepThat, Zygor — while whispers staying out and the same-frame game-error filter are not yet proven in the game):

- Each source has its own switch, saved as `MissedThatDB.off[method]` for all characters and controlled in the window's settings view (**tested in the simulator**, **not tested in the game**).
- Command replies: text from chat, AceConsole, or LibSink that a typed command prints while it runs is saved as type `reply`. Text that comes later, such as after a server answer, is not recognized as a reply. Pop-ups stay `question` (**tested in the simulator**, **not tested in the game**).
- One line shown in two chat windows in the same frame is saved as one notice (**tested in the simulator**, **not tested in the game**).
- No text of a notice is compared or searched until the next frame, when it is known that no player chat came in the same frame (**tested in the simulator**, **not tested in the game**).
- The display name comes from the addon list; an addon object's own name is used only when the folder is unknown (**tested in the simulator**, **not tested in the game**).
- Another addon that only listens to the same function (`hooksecurefunc`) does not hide the sender.
- LibSink is recorded at its `Pour` function, whatever output the player chose (**tested in the simulator**, **not tested in the game**).

Earlier prototype check (not the Step B code): `prototypes/capture-probe` (issue #1) ran in the game on WoW Forever 1.60.1 build 71619 for about 2 minutes in the open world: 11 of 11 self-test kinds right, 5 hooked functions still secure, 0 errors, 0 blocked actions, 21 of 23 real addon notices named from 11 addons, about 22 microseconds to read the stack and find the sender, and 0.1 microseconds to skip player chat. The owner used action bars, bags, and the map during a fight and everything opened normally. Classic Era, dungeons, long busy chat, and protected text through LibSink and pop-ups are still **not tested in the game**.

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

## Entry format and rules (tested in the simulator; notices stay after a reload in the game, rules not yet proven)

History is saved per character in `SavedVariablesPerCharacter` (`MissedThatHistory`) (**seen in the game**: notices stay after a reload). Player rules, per-source switches (`MissedThatDB.off[method]`), the folding switch (`noFold`), account-wide familiarity numbers (`session`, `known`), window place and size (`window`), and minimap button settings (`minimapAngle`, `noMinimap`) are saved for all characters in `SavedVariables` (`MissedThatDB`) (**tested in the simulator**; window place **seen in the game**; rules, folding, familiarity, and minimap button **not tested in the game**). No character name is stored. Damaged entries are dropped on load, and data from a newer version is left alone (the session uses an empty table that is not saved).

Identical repeats share one entry, with a `count` and the last 20 timestamps in `times` (**tested in the simulator**, **not tested in the game**). There is no read flag on each entry and no `needs action` field: a notice arrived since the last look when its `seq` number is higher than the last one read. It counts as new in the badge, window title, summary, and marks only when it is shown in front (not hidden or folded).

Player rules apply when shown, so a rule change also covers older notices (**decided**, part of the approved issue #5 mockup; **tested in the simulator**, **not tested in the game**; rule speed still needs to be measured in the game). A rule can change `hide` (shown as "Show this": Automatic, Always, or Never), `group`, `urgency`, or `category`. Rules cover either an addon, or lines like one notice (same addon, method, type, and title apart from numbers, linked names, and the words after a last colon). The closer rule (lines like one notice) wins over an addon rule. An unknown sender can only have the second kind.

Each stored entry uses these saved field names (**tested in the simulator**, **not tested in the game**). Fields a source does not provide stay empty (a missing category is shown as `other`).

| Field | Values or notes |
| --- | --- |
| `seq` | Sequence number; a notice arrived since the last look when `seq` is higher than the last one read (counts as new only when shown in front) |
| `at` | Latest timestamp |
| `addon` | Addon identifier when known |
| `name` | Display name from the addon list; an addon object's own name is used only when the folder is unknown |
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
| `session`, `known`, `often`, `login`, `first` | Session number, earlier sessions seen, total times seen, whether it arrived at login, and whether it was new at login for a known addon |

## History window (tested in the simulator; window opening and saved place seen in the game)

The owner approved the history window mockup (issue #5, `prototypes/history-window`) on 2026-12-26 (**decided**). Step D (issue #11: `MissedThat/Window.lua` and `MissedThat/Minimap.lua`) implements it using the embedded LibThatThat v1.0.20 (**tested in the simulator** on both clients; ran in the game on 2026-12-26 on WoW Forever 1.60.1 (71619) and Classic Era 1.15.9 (71313), where the window opens and keeps its place; the window during a fight, search, filters, rules and undo, and the minimap button are not yet proven in the game).

Passive sources go to history only (**decided**). Command replies are saved but hidden by default, and muted addons are saved but hidden (**decided**). Closing the window, or logging out while it is open, marks everything as read (**decided**, **tested in the simulator**, **not tested in the game**). Player rules apply when shown so a rule change also covers older notices (**decided**, **tested in the simulator**, **not tested in the game**; rule speed in the game still needs to be measured).

How to open and save (**tested in the simulator**; window opening and saved place **seen in the game**; minimap button **not tested in the game**):

- Open or close the window with the minimap button or `/missedthat`.
- Open settings with `/missedthat settings`, a right-click on the minimap button, or the settings button in the window header.
- Window place and size (`window`) and the minimap button (`minimapAngle`, `noMinimap`) are saved for all characters in `MissedThatDB`.

History view (**tested in the simulator**, **not tested in the game**):

- Unread count in the window title and on the minimap button (only what is shown in front).
- "Since you last looked" summary at the top and a divider in the time list.
- List by time (with "At login" and "Routine" folds) or by addon (with collapsible addon groups).
- Search, and filters by addon, type, urgency, and category.
- Details drawer for any notice.
- Rules ("Show this": Automatic, Always, or Never; group repeats; urgency; category) for the whole addon or only lines like it, with one undo.
- "Show hidden" toggle at the bottom for hidden command replies and notices hidden by rules.

Settings in the same window (**tested in the simulator**, **not tested in the game**):

- A switch for each capture source.
- A switch to fold login and routine lines.
- A switch for the minimap button.
- Deleting this character's history after a confirmation question (rules stay).

## What is shown first (tested in the simulator, not tested in the game)

`MissedThat/Interest.lua` decides what stays in front and what is folded out of the way.

- The rules look only at how and when a line arrives, never at what its words mean. There is no list of addons.
- Order:
  1. The player's rule (`Always` puts it in front; `Never` hides it).
  2. Questions, LibToast messages, and high or emergency urgency stay in front.
  3. Short error text (`error`) is routine.
  4. Lines within 20 seconds after a login or reload go into the fold "At login". One exception: a line that the addon has not said at a login before stays in front, once the addon is known from two or more earlier logins.
  5. Item and money lines from one addon within a minute share one row that is shown in the stream and does not count as new. A single item line without money stays in front and does count as new.
  6. A line seen in 3 or more earlier sessions and 10 or more times in all is routine.
  7. Everything else stays in front.
- An unread line in front stays there until the player looks, even when it repeats at a login. Its higher urgency stays too.
- Lines that differ only in numbers, linked names, or the words after a last colon are one kind. They share one row, which opens to show each line with its own details and rules. New and read lines never share a row. "Only lines like this" covers the same kind.
- The minimap badge, the window title, and the new marks count only what is in front.
- Search and filters show everything unfolded. One switch in settings turns folding off.
- In the list, a title does not repeat the sender's name ("SellThat: ..." or "[SellThat] ..."). The details show the whole line.
- Familiarity is account-wide. It is saved in `MissedThatDB` as a number for each kind of line, never as text, for 30 days, up to about 4,000 kinds.
- The rule "Show this" has `Automatic`, `Always`, and `Never`. Choosing `Always` for a whole addon also shows its command replies.
- Known limits: the rules were tuned on 145 recorded lines from two clients. Replayed in the simulator: 23 rows in front over 9 logins, 14 of them noise; of 23 useful lines, 8 were in front and 15 were in the login fold. Not yet tried in the game. With "List each one", all repeats of a line share the place of the newest one.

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

## Insights (not tested in the game)

- Catch-up since the player last looked (**tested in the simulator**, **not tested in the game**).
- Repeats grouped (**tested in the simulator**, **not tested in the game**).
- Items that still need action (**proposed**, **not tested in the game**).

Daily counts and SellThat summaries are **later, not version 1** (**decided**).

## SellThat integration (decided boundary; later, not version 1)

SellThat already tracks sales from seller mail. In a later version, SellThat should send MissedThat a short result such as "3 sold, 2 expired". MissedThat keeps no second ledger (**decided**).

## Privacy (decided)

- Nothing leaves the player's computer (**decided**).
- Never saved: player chat and whispers, protected values ("secret values"), lines with a chat type id, addon lines in the same frame as player chat, the game's own errors and pop-ups, the combat log window, and LibDataBroker status text (**decided**).
- Protected values are never compared, searched, or saved (**decided**).
- No text of a notice is compared or searched until the next frame, when it is known that no player chat came in the same frame (**tested in the simulator**, **not tested in the game**).
- Known privacy gap: an addon that repeats a whisper later in its own words cannot be recognized.

## Build steps (proposed)

Each step should be usable on its own (**proposed**):

- **Step A** (issue #7, **tested in the simulator** on both clients; ran in the game on 2026-12-26 on WoW Forever 1.60.1 (71619) and Classic Era 1.15.9 (71313) — notices stay after a reload; rules and undo not yet proven in the game): `MissedThat/Store.lua` and `MissedThat/Main.lua` — store, entry format, rules, 7-day expiry, and 5,000-entry cap, with offline simulator tests.
- **Step B** (issue #9, **tested in the simulator** on both clients with the real libraries; ran in the game on 2026-12-26 on WoW Forever 1.60.1 (71619) and Classic Era 1.15.9 (71313) — senders are named, for example SellThat, KeepThat, Zygor; whispers staying out and the same-frame game-error filter not yet proven in the game): `MissedThat/Sender.lua`, `MissedThat/Capture.lua`, and `MissedThat/Sources/` — recording from chat, error text, raid warnings, pop-ups, AceConsole, LibSink (at `Pour`, and as an output named `MissedThat`), and LibToast (last in priority), with sender detection, per-source switches (`MissedThatDB.off[method]`), same-frame chat-window deduplication, next-frame player-chat filtering, and synchronous command-reply detection.
- **Step C**: LibThatThat shared-notice listener (`wow-libthatthat#110`), ready to integrate when the bus ships (tested against a development copy until released).
- **Step D** (issue #11, **tested in the simulator** on both clients; ran in the game on 2026-12-26 on WoW Forever 1.60.1 (71619) and Classic Era 1.15.9 (71313) — window opens and keeps its place; the window during a fight, search, filters, rules and undo, the minimap button, and what is shown first not yet proven in the game): `MissedThat/Window.lua`, `MissedThat/Minimap.lua`, and `MissedThat/Interest.lua` (using embedded LibThatThat v1.0.20) — history window, minimap button, unread count for what is in front, folding login and routine lines, "since you last looked", list by time or addon, search, filters, details, rules with one undo, "Show hidden", and settings in the same window.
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
