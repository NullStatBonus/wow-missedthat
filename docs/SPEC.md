# MissedThat specification

Status: in progress. Step A (issue #7: `Store.lua` and `Main.lua`), Step B (issue #9: `Sender.lua`, `Capture.lua`, and `Sources/`), Step C (issue #4: `Sources/LibThatThat.lua`), Step D (issue #11: `Window.lua`, `Minimap.lua`, and `Settings.lua`, using the embedded LibThatThat 1.0.21, minor 21), Step E (issue #6: `OnScreen.lua`), `Toasts.lua`, `Interest.lua`, and `Clues.lua` exist in `MissedThat/`. Step A, Step B, Step D, `Toasts.lua`, `Interest.lua`, and `Clues.lua` are **tested in the simulator** on both clients (Step B with the real libraries). Sorting notices into drawers (version D of `prototypes/sort-lines`, approved by the owner on 2026-12-27), toasts for captured lines (`Toasts.lua`, `tests/test_toasts.lua`), the settings window layout (940 x 620 default size, one-sentence help line on every page, check boxes for on/off settings, Classic default theme with Black kept for existing saved data), the Appearance tabs (Theme and Notices), window look options (`look`, `sharedTheme`), history text and icon opacity, and the updated chat commands are **tested in the simulator** on both clients and **not tested in the game**. Step E (`OnScreen.lua`, with per-category and per-addon look settings) is **tested in the simulator** on both clients with the embedded LibThatThat 1.0.21 and is **not tested in the game**. On 2026-12-26, `plans/missedthat.yaml` ran on both Classic Era 1.15.9 and WoW Forever 1.60.1 (71619): 11 of 12 steps passed on both clients (reload, open from minimap, what is shown first, search and filter, hide and undo, settings, theme, window in a fight, and a whisper staying out). The last step (errors) could not be judged on either client because CheckThat's list of blocked actions was full of older entries; its error and blocked lists do not mention MissedThat. The plan was changed after both runs so that a full list no longer blocks that step; the changed step has not run in the game yet. Capture, sender names (for example SellThat, KeepThat, Zygor), and the window keeping its place are also **seen in the game** on both clients. Step C is **tested in the simulator** on both clients with this embedded version (`tests/test_shared_notices.lua`). On 2026-12-26, MissedThat recorded LibThatThat shared notices from LibThatThat's own test addon on both clients: event notices with their urgency and with the results shown and cancelled (**seen in the game** for those; muted, waiting, and skipped results and notices from a normal addon are **not tested in the game**). It works with the embedded version. Five newer history-window behaviors (second click closing filter and rule menus, smaller sender icon or letter on lines in an opened group, exact local date and time in details for the last five repeats, hovering an age for the exact time, and 30-second age refresh) are **tested in the simulator** only. Not yet proven in the game: sorting notices into drawers, toasts for captured lines, the settings window layout and Classic default theme, the Appearance tabs and window look options (including history text and icon opacity), the updated chat commands, the filter for the game's own errors, muted, waiting, and skipped results or normal-addon notices in Step C, and the "On screen" settings page (Step E). The earlier capture prototype (`prototypes/capture-probe`, not the Step B code) ran briefly in the game on WoW Forever (see [docs/RESEARCH.md](RESEARCH.md)). Statements below are marked **decided**, **proposed**, **tested in the simulator**, **seen in the game**, or **not tested in the game**.

## Goals

MissedThat is a planned World of Warcraft addon for WoW Forever (interface 16001) and Classic Era (interface 11509) (**decided**).

- Promise: see what you missed, and what to do about it, with less guesswork (**decided**).
- Keep a searchable history of notices from many addons, with useful summaries (**decided**).
- Stay optional. LibThatThat (LTT, [github.com/NullStatBonus/wow-libthatthat](https://github.com/NullStatBonus/wow-libthatthat)) shows notices. Issue [#110](https://github.com/NullStatBonus/wow-libthatthat/issues/110) there defines the shared-notice bus and a history listener. The bus is part of LibThatThat 1.0.21. MissedThat depends on #110 for LTT notices only (**decided**).
- License: MIT (**decided**).

## Not in scope (decided)

- Retail client at first.
- Code of its own for each addon. The roadmap allows two exceptions: known lines as data (`Known.lua`) and the public callback of SilverDragon. Broad passive support through common libraries and shared game message areas comes first.
- LibDataBroker: it carries status, not notices.
- Replacing or moving boss alerts from DBM and BigWigs. Those stay where they are.
- LibNotify-1.0, unless an addon in use needs it.
- A second sales ledger. SellThat already tracks sales from seller mail.

## Later, not version 1 (decided, 2026-12-26)

- DBM and BigWigs details.
- Addons' own toasts.
- Game events.
- SellThat summary.
- Daily counts.
- Guessing categories from words.
- Sound and taskbar flash.

## Decided behavior (2026-12-26)

- Target clients: WoW Forever (interface 16001) and Classic Era (interface 11509) (**decided**).
- Broad passive support through common libraries and shared game message areas comes before support for single addons (**decided**).
- Passive sources write to history. An addon that uses a notice library (LibThatThat, LibSink-2.0, or LibToast-1.0) decides itself what is worth a toast, and the rubric is the fallback for all others (not offered for sources already on screen, so no notice shows twice), while the player's choice always wins (**decided** on 2026-12-27; built in `MissedThat/Toasts.lua`, `Clues.lua`, `OnScreen.lua`, and `Sources/LibSink.lua`, **tested in the simulator** on both clients, **not tested in the game**).
- Each capture source fails alone and can be turned off alone (**decided**).
- Types (**decided**; the list can still change): `event`, `question`, `error`, `status`, `update`, `reply`. Kept as a separate field from category.
- Categories (**decided**): `combat`, `group`, `loot`, `money` (sales and money), `quests`, `world` (rares and world events), `skills` (skills and reputation), `supplies` (supplies and cooldowns), `addons` (addon messages: updates, status, addon errors). A missing category is `other`. An unknown category from LibThatThat is kept as sent. These are the same names LibThatThat will use. Only player rules or the source set a category. Words are not used to guess it.
- Urgency (**decided**): use the source's own level when it gives one, otherwise a starting level from the capture method. Player rules can change it.
- Command replies are saved and go to the Replies drawer; they are no longer hidden (**decided**, **tested in the simulator**, **not tested in the game**).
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

Step B (issue #9) now implements recording from chat, error text, raid warnings, pop-ups, AceConsole, LibSink (also as an output named `MissedThat`), and LibToast in `MissedThat/Sender.lua`, `MissedThat/Capture.lua`, and `MissedThat/Sources/` (**tested in the simulator** on both clients with the real libraries; ran in the game on 2026-12-26 on Classic Era 1.15.9 (71313) and WoW Forever 1.60.1 (71619), where senders were named — for example SellThat, KeepThat, Zygor — and a whisper stayed out on both clients; the same-frame game-error filter is not yet proven in the game):

- Each source has its own check box, saved as `MissedThatDB.off[method]` for all characters and controlled in the settings window under Setup → Sources. The check box for LibThatThat notices is listed whenever the loaded library has shared notices, including the embedded LibThatThat 1.0.21 and any newer copy another addon brings (**tested in the simulator**, **not tested in the game**).
- Command replies: text from chat, AceConsole, or LibSink that a typed command prints while it runs is saved as type `reply`. Text that comes later, such as after a server answer, is not recognized as a reply. Pop-ups stay `question` (**tested in the simulator**, **not tested in the game**).
- One line shown in two chat windows in the same frame is saved as one notice (**tested in the simulator**, **not tested in the game**).
- No text of a notice is compared or searched until the next frame, when it is known that no player chat came in the same frame (**tested in the simulator**, **not tested in the game**).
- The display name comes from the addon list; an addon object's own name is used only when the folder is unknown (**tested in the simulator**, **not tested in the game**).
- Another addon that only listens to the same function (`hooksecurefunc`) does not hide the sender.
- LibSink is recorded at its `Pour` function, whatever output the player chose; when the chosen output for the addon is `ChatFrame`, the message is only in chat and carries the `notice` clue (**tested in the simulator**, **not tested in the game**).

Earlier prototype check (not the Step B code): `prototypes/capture-probe` (issue #1) ran in the game on WoW Forever 1.60.1 build 71619 for about 2 minutes in the open world: 11 of 11 self-test kinds right, 5 hooked functions still secure, 0 errors, 0 blocked actions, 21 of 23 real addon notices named from 11 addons, about 22 microseconds to read the stack and find the sender, and 0.1 microseconds to skip player chat. The owner used action bars, bags, and the map during a fight and everything opened normally. Classic Era, dungeons, long busy chat, and protected text through LibSink and pop-ups are still **not tested in the game**.

### LibThatThat shared notices (Step C, issue #4; tested in the simulator; partly seen in the game; bus unreleased)

Step C exists in `MissedThat/Sources/LibThatThat.lua`. It listens to the LibThatThat shared-notice bus (`NullStatBonus/wow-libthatthat#110`). The embedded LibThatThat 1.0.21 (minor 21, commit `2868f3500c24a45bf3325809611cee1a9c581f17`, SHA-256 `dfe099cb028ce00de70d0a030cbb705d3908d2154b1603730e9826d5950b33a7`) has shared notices, so the listener works with it and its check box is listed under Settings > Sources.

It is **tested in the simulator** on both clients with this embedded version (`tests/test_shared_notices.lua`). On 2026-12-26, MissedThat recorded event notices with their urgency and with the results `shown` and `cancelled` from LibThatThat's own test addon on both clients (**seen in the game**). Muted, waiting, and skipped results and notices from a normal addon are still **not tested in the game**.

Behavior (**tested in the simulator**; event notices with urgency and `shown` or `cancelled` results from LibThatThat's test addon **seen in the game** on both clients; muted, waiting, and skipped results and normal-addon notices **not tested in the game**):

- Registers one listener (`ObserveNotices`) once the store is ready. Does nothing when the loaded LibThatThat has no shared notices.
- Takes the addon (`origin` or `source`), display name (`originTitle` or `sourceTitle`), `by` (`sourceTitle` or `source`, when sent for another addon), `kind` (the sender's own `type`), title, detail, image, type (unknown types fall back to `event`), category (when present), urgency (`urgency` or `requested`), and count from the record. No sender detection is needed (**tested in the simulator**, **not tested in the game**).
- Keeps one entry for each notice (`id` is `<session>.<notice id>`). News about a notice (`updated`) replaces the old text and keeps its count. Later news about a deleted notice does not bring it back. The list puts alike ones on one row.
- A notice sent before MissedThat listened keeps the time it was sent (**tested in the simulator**, **not tested in the game**).
- Records whether the notice was shown (`shown`; `expired` also records `shown`, and later events do not undo `shown`), waited (`waited`), was skipped (`skipped`), muted (`muted`), or withdrawn (`cancelled`). Bus events this version does not know are ignored (**tested in the simulator**, **not tested in the game**).
- Muted notices are saved but hidden by default.
- Normal or higher urgency is shown first, also at a login. The player's urgency limit from LibThatThat applies.
- Privacy: skips protected values, text with player links, and any notice when player chat came in the frame it reached MissedThat or the frame before, because it was sent in one of those two. Chat in a later frame does not drop it. Known limit: a notice sent more than a second before MissedThat started listening is checked only for player links, not against chat at the start (**tested in the simulator** on both clients, **not tested in the game**).
- Has its own switch (`MissedThatDB.off.libthatthat`), like every other source. Notices that arrive while switched off stay out, also when their end comes later.
- A notice whose record has `temporary` set, such as a demo or sample, is never saved, also when news about it comes later (issue #24; **tested in the simulator** on both clients with the embedded LibThatThat 1.0.21, **not tested in the game**). The embedded LibThatThat 1.0.21 supports `temporary` for one notice or for a whole source. Demos that print to chat carry no flag and are still recorded.
- A notice whose record has `private` set is never saved, also when news about it comes later; private news about a saved notice leaves the saved one as it was (issue #25; **tested in the simulator** on both clients with a stand-in bus and with the embedded LibThatThat 1.0.21, **not tested in the game**). LibThatThat 1.0.21 supports `private` for one notice or for a whole source.

Still open (**not tested in the game**):

- LibThatThat 1.0.21 sends `category` on each notice, with the same category IDs as MissedThat. Each addon still chooses its own `type` names; unrecognized names fall back to `event`.
- Still open: an exact send time in the record would tell which of the two frames is the right one and lose fewer notices in a busy chat. It waits for LibThatThat.

## Entry format and rules (tested in the simulator; reload, hide and undo, theme, and minimap button seen on both clients)

History is saved per character in `SavedVariablesPerCharacter` (`MissedThatHistory`) (**seen in the game**: notices stay after a reload). Player rules, per-source check boxes (`MissedThatDB.off[method]`), the global toast choices (`noToasts`, `noAutoToasts`, `noticeTime`), the theme (`theme`: a new player starts with Classic and 100% size and opacity; a player who already had saved data without a chosen theme keeps Black, as `Store.Load` writes `"black"` once; Black stays a choice), window look overrides (`look`: what the player changed on top of the theme), the shared theme (`sharedTheme`, written by LibThatThat only), account-wide familiarity and clue counts (`session`, `known` with per-kind `seen` count tables), per-clue right and wrong counts (`judged`, including choices against the toast rubric as `toast.<reason>.wrong`, on this computer only), window place and size (`window`), and minimap button settings (`minimapAngle`, `noMinimap`) are saved for all characters in `SavedVariables` (`MissedThatDB`) (**tested in the simulator** on both clients; window place, hide rule, theme, and minimap button **seen in the game** on both clients; Classic default theme, `look`, `sharedTheme`, `noToasts`, `noAutoToasts`, `seen`, and `judged` are **not tested in the game**). No character name is stored. Damaged entries and values of a wrong type are dropped on load. Rule choices, types, and urgencies saved by a later version stay in the file (`later` on an entry) and count as the default (**tested in the simulator**, **not tested in the game**). Data from a newer version is left alone: when the account data comes from a newer version, nothing is recorded because the player's switches cannot be read, and the window and a chat line at login say so; when only the history comes from a newer version, recording goes on in an empty table that is not saved, and a chat line at login says so (**tested in the simulator**, **not tested in the game**).

Identical repeats share one entry, with a `count` and the last 20 timestamps in `times` (**tested in the simulator**, **not tested in the game**). There is no read flag on each entry and no `needs action` field: a notice arrived since the last look when its `seq` number is higher than the last one read. Only Alerts count as new in the badge, window title, summary, and marks (and not when hidden or in a grouped item/money activity row) (**tested in the simulator**, **not tested in the game**).

Player rules apply when shown, so a rule change also covers older notices (**decided**, part of the approved issue #5 mockup; **tested in the simulator**; hide rule and undo **seen in the game** on both clients; rule speed still needs to be measured in the game). A rule can change `drawer` (shown as "Where it goes": Automatic, Alerts, Errors, Replies, Chatter, or Hide), `hide`, `toast` (shown as "Also show it as a notice"), `group`, `urgency`, or `category` (**tested in the simulator**, **not tested in the game**). "Where it goes" replaces the earlier "Show this" rule, and an old saved "always show" (`hide = false`) means Alerts (**tested in the simulator**, **not tested in the game**). Rules cover either an addon, or lines like one notice. On a LibThatThat notice, "Only lines like this" is saved under addon and `kind`, not under its words; rows and familiarity still go by the words (**tested in the simulator**, **not tested in the game**). Other notices keep the text key (same addon, method, type, and title apart from numbers, linked names, and the words after a last colon), and `rules.stem` says which version of the text matching made those keys (**tested in the simulator**, **not tested in the game**). The closer rule (lines like one notice) wins over an addon rule, also for an older "always show" (`hide = false`) rule. An unknown sender can only have the second kind.

Each stored entry uses these saved field names (**tested in the simulator**, **not tested in the game**). Fields a source does not provide stay empty (a missing category is shown as `other`).

| Field | Values or notes |
| --- | --- |
| `seq` | Sequence number; a notice arrived since the last look when `seq` is higher than the last one read (only Alerts count as new) |
| `at` | Latest timestamp |
| `addon` | Addon identifier when known |
| `name` | Display name from the addon list; an addon object's own name is used only when the folder is unknown |
| `by` | Real sender when a notice is sent for another addon (**tested in the simulator**, **not tested in the game**) |
| `kind` | Sender's own notice type for a LibThatThat notice (with the real sender in front when it is sent for another addon), used for "Only lines like this" rules (**tested in the simulator**, **not tested in the game**) |
| `method` | Capture method (`chat`, `popup`, `aceconsole`, `error`, `raid`, `libsink`, `libthatthat`, `libtoast`, `api`, `game`) |
| `id` | Notice ID from a source that gives one (for LibThatThat, `<session>.<notice id>`), so each notice keeps its own entry and count |
| `sure` | Sender confidence (`known`, `likely`, `unknown`) |
| `type` | `event`, `question`, `error`, `status`, `update`, `reply` (**decided**, list can still change; separate from `category`; defaults to `event`) |
| `category` | `combat`, `group`, `loot`, `money` (sales and money), `quests`, `world` (rares and world events), `skills` (skills and reputation), `supplies` (supplies and cooldowns), `addons` (addon messages: updates, status, addon errors); missing is `other`; unknown from LibThatThat is kept as sent (**decided**, set only by source or player rule) |
| `title` | Short heading |
| `detail` | Body text |
| `image` | Icon or texture reference; a path over 260 characters is not saved (**tested in the simulator**, **not tested in the game**) |
| `urgency` | `very_low`, `low`, `normal`, `high`, `emergency` (source level when given, otherwise `high` for `raid` and `normal` otherwise; rules can change it; **decided**) |
| `result` | `shown`, `waited`, `skipped`, `muted`, `cancelled` (for LibThatThat, `expired` is stored as `shown`) |
| `count` | Number of grouped repeats, or the sender's count for a notice with an `id` |
| `times` | Up to the last 20 timestamps for identical repeats |
| `fresh` | How many repeats arrived since the last look |
| `session`, `known`, `often`, `login`, `first` | Session number, earlier sessions seen, total times seen, whether it arrived at login, and whether it was new at login for a known addon |
| `busy` | `true` when the notice arrived during a fight or while the player was away; stays set while unread (**tested in the simulator**, **not tested in the game**) |
| `front` | `true` when the notice landed in Alerts, so it stays in Alerts (reason `waits`) while unread regardless of what is learned meanwhile (**tested in the simulator**, **not tested in the game**) |
| `later` | Unknown `type` or `urgency` values saved by a later version; kept in the file while counting as the default (**tested in the simulator**, **not tested in the game**) |

## History window (tested in the simulator; seen in the game on both clients)

The owner approved the history window mockup (issue #5, `prototypes/history-window`) on 2026-12-26 (**decided**), and approved version D of `prototypes/sort-lines` on 2026-12-27 to sort notices into drawers (**decided**). Step D (issue #11: `MissedThat/Window.lua` and `MissedThat/Minimap.lua`) implements the window using the embedded LibThatThat 1.0.21 (minor 21) (**tested in the simulator** on both clients). On 2026-12-26 on both Classic Era 1.15.9 and WoW Forever 1.60.1 (71619), `plans/missedthat.yaml` passed open from minimap, what is shown first, search and filter, hide and undo, and the window in a fight. Window opening and saved place are also **seen in the game** on both clients. The newer drawer sorting and history text/icon opacity are **tested in the simulator** on both clients and **not tested in the game**.

Toasts for captured lines are chosen by a rubric by default (not offered for sources already on screen); a click on Notice in a row saves an explicit Yes or No, and Automatic is chosen in the details (**decided** on 2026-12-27; **tested in the simulator** on both clients, **not tested in the game**). Command replies are saved and go to the Replies drawer (no longer hidden), and muted addons are saved but hidden (**decided**, **tested in the simulator**, **not tested in the game**). Closing the window, or logging out while it is open, marks everything as read (**decided**, **tested in the simulator**, **not tested in the game**). Player rules apply when shown so a rule change also covers older notices (**decided**, **tested in the simulator**; hide rule and undo **seen in the game** on both clients; rule speed in the game still needs to be measured).

How to open and save (**tested in the simulator**; window opening, saved place, minimap button, settings window, and theme **seen in the game** on both clients):

- Open or close the history window with the minimap button, `/mst`, or `/missedthat`.
- Open the settings window with the gear in the history window, a right-click on the minimap button, `/mst settings` or `/mst settings <page>`, or from the game's own AddOns settings. Chat commands follow LibThatThat's `docs/COMMANDS-STANDARD.md` (there is no debug report, so there are no debug or log commands; **tested in the simulator** on both clients, **not tested in the game**): the CLI tab lists five rows in order — `/mst  Open or close the history.`, `/mst missed  Open or close what you missed.`, `/mst settings <page>  Open a settings page.`, `/mst check <addon>  For addon authors: see what MissedThat received from an addon.`, and `/mst help  List the commands.` (`/missedthat` is another spelling that keeps working and has no row). `/mst help` prints those rows to chat; an unknown command answers `"Unknown command. Type /mst help."` and opens nothing; an unknown page answers `"Unknown page. Pages: home, sources, screen, appearance, advanced, about"` and opens nothing. Every chat line of MissedThat starts with `[MissedThat]` (LibThatThat `FormatChatLine`) and is never recorded in the history.
- Window place and size (`window`), the minimap button (`minimapAngle`, `noMinimap`), the theme (`theme`: Classic for a new player; `Store.Load` writes `"black"` once for existing saved data without a chosen theme; Black stays a choice), window look overrides (`look`), and the shared theme (`sharedTheme`, written by LibThatThat only) are saved for all characters in `MissedThatDB` (**tested in the simulator** on both clients, **not tested in the game**).
- The saved window size is the one the player chose. Above 100%, LibThatThat can make the frame smaller to fit the screen; that smaller size is not saved, unless the player pulls the corner (**tested in the simulator** on both clients, **not tested in the game**).

History view (**tested in the simulator**; search, filter, hide and undo, and opening in a fight **seen in the game** on both clients; drawer sorting **not tested in the game**):

- Unread count in the window title and on the minimap button (only Alerts count as new).
- "Since you last looked" summary at the top (shown as whole sentences, for example "Last looked: 3 h ago. 5 new notices from 3 addons. Urgent: 1. Questions: 2.") and a divider in the time list.
- Drawers on the left (or in a menu when the window is narrow): **Alerts**, **Errors**, **Replies**, **Chatter**, and **Guesses** (a list of unhidden guesses across all drawers, shown when any exist) (**tested in the simulator**, **not tested in the game**). The earlier "At login" and "Routine" folds are gone.
- List by time or by addon (with collapsible addon groups). Every line of an opened group shows the sender's icon or letter, smaller than the row above (**tested in the simulator** only).
- The gear and close buttons, the button that clears the search, and the arrow of an addon group (down is open, right is closed) are the shared glyphs of LibThatThat. When another addon brings an older LibThatThat without them, the window keeps the game's gear, plus and minus pictures (**tested in the simulator** on both clients, **not tested in the game**).
- Each row shows why the notice is in its drawer (and which drawer it is in when searching, filtering, or viewing Guesses) and has a **Move** button for lines like it, with one undo (**tested in the simulator**, **not tested in the game**). When the list is at least 520 wide and toasts are offered for that notice, the row also has a **Notice on** / **Notice off** button for lines like it (clicking it saves an explicit Yes or No, while Automatic is chosen in the details), with one undo; in a narrower list, the toast choice is only in the details (**tested in the simulator**, **not tested in the game**).
- Pointing at the age in a row shows the exact time, and ages refresh every 30 seconds while the window is open (**tested in the simulator** only).
- Search, filters by addon, type, urgency, and category, and a **"While I was busy"** filter for notices that arrived during a fight or while away. Search and filters look across all drawers. A second click on a filter or rule button closes its menu (**tested in the simulator** only).
- Details drawer for any notice (with the summary line "Type: Event. Urgency: Normal. Category: ..." and why the notice is in its drawer). The details show the exact local date and time with the age in brackets, one line per repeat for the last five (**tested in the simulator** only). When a notice was sent for another addon (`by`), the details say "From X, sent by Y." (**tested in the simulator**, **not tested in the game**).
- Rules (**"Where it goes"**: Automatic, Alerts, Errors, Replies, Chatter, or Hide; **"Also show it as a notice"**: Automatic, Yes, or No, when toasts are offered for that notice; group repeats; urgency; category) for the whole addon or only lines like it, with one undo. Replaces the earlier "Show this" rule; an old saved "always show" means Alerts (**tested in the simulator**, **not tested in the game**).
- "Show hidden" toggle at the bottom for muted notices and notices hidden by rules (command replies are in Replies, no longer hidden).
- The text and pictures in the history follow the text and icon opacity (**tested in the simulator** on both clients, **not tested in the game**).
- When account data comes from a newer version, the window says that nothing is recorded until MissedThat is updated (**tested in the simulator**, **not tested in the game**).

## Settings window (tested in the simulator; seen in the game on both clients)

Settings live in their own window in `MissedThat/Settings.lua`, built with LibThatThat's `NewSettingsWindow`. It uses the same frame, page order, and themes as the sibling addons (SellThat, KeepThat, Attune Endgame). It opens in the library's default size (940 x 620), every page has a one-sentence help line and each help text is one sentence, the summary in About is at most 600 wide like the rows of the other pages, and all on/off settings are check boxes (**tested in the simulator** on both clients, **not tested in the game**). Earlier settings and theme behavior were **seen in the game** on both Classic Era 1.15.9 and WoW Forever 1.60.1 (71619) (2026-12-26).

- Opened by the gear in the history window, by a right-click on the minimap button, by `/mst settings` or `/mst settings <page>` (or `/missedthat settings` / `/missedthat settings <page>`, where `<page>` is `home`, `sources`, `screen`, `appearance`, `advanced`, or `about`), and from the game's own AddOns settings (added outside combat).
- Page order: **Home**, **Sources**, **On screen**, **Appearance**, **Advanced**, **About**.
- Sidebar groups and pages:
  - **Setup**: **Home** (unread count, button to open the history, check box for the minimap button), **Sources** (a check box for each capture source; the check box for LibThatThat notices is listed with the embedded LibThatThat 1.0.21 and whenever the loaded library has shared notices), and **On screen** (`/mst settings screen` or `/missedthat settings screen`; where and how LibThatThat shared notices show, see below; **tested in the simulator** on both clients with the embedded LibThatThat 1.0.21, **not tested in the game**).
  - **Display**: **Appearance** only (two standard LibThatThat tabs: **Theme**, then **Notices**; **tested in the simulator** on both clients, **not tested in the game**). **Theme** sets the theme, window size, background/text/icon opacity, and background color, for only this addon or shared with all compatible addons. With Classic and no look of its own, MissedThat follows the shared theme once an addon has set one; **Use its own theme** goes back. **Notices** is the only place for the main group (**Show at once**, **Stack direction**, **Size**, **Background color**, **Background opacity**, **Text opacity**, **Icon opacity**, **Move**, **Reset position**, **Default look**). Its **Show sample** button shows one sample in each group, and its **"Groups and layouts"** button opens the On screen page. With an older LibThatThat without these tabs, Appearance shows the theme list (**tested in the simulator** on both clients, **not tested in the game**). The Notices tab is hidden when settings are read-only (saved by a newer version), because it can change other addons. MissedThat joins the shared theme at login, so that the newest shared theme in its saved data reaches other addons.
  - **Addon**: **Advanced** (stored notice count, 7-day limit, and deleting this character's history after a confirmation question while rules stay; deleting also drops notices that were about to be saved, and later news about a deleted shared notice does not bring it back) and **About** (an **About** tab with version, getting started, and embedded vs. active libraries, and a **CLI** tab listing slash commands).
- Theme and look: a new player starts with Classic and 100% size and opacity. A player who already had saved data without a chosen theme keeps Black: `Store.Load` writes `"black"` once. Black stays a choice. Saved for all characters in `MissedThatDB` as `theme`, `look` (what the player changed on top of the theme), and `sharedTheme` (written by LibThatThat only), and used by every MissedThat window (**tested in the simulator** on both clients, **not tested in the game**).
- There is no Profiles page, because MissedThat has no profiles: settings and rules are for all characters.

## Drawers and what is shown first (tested in the simulator; not tested in the game)

`MissedThat/Clues.lua` and `MissedThat/Interest.lua` sort notices into four drawers — **Alerts**, **Errors**, **Replies**, and **Chatter** — plus a **Guesses** list of unhidden lines with no clear clue across them (**decided** in version D of `prototypes/sort-lines` on 2026-12-27; **tested in the simulator** on both clients, **not tested in the game**). The earlier "At login" and "Routine" folds and the settings switch for folding are gone.

- The rules look only at how and when lines of one kind arrive, never at what their words mean. Only that a game event happened is used, never its values or protected values.
- One arrival can be a coincidence, so each clue is counted per kind in `MissedThatDB.known` (`seen` count table, numbers only, never text). A counted clue applies only when at least 60% of arrivals of that kind had it.
- Game-event clues cover events within 0.5 seconds before a notice: loot, money, quests, skills, world, group, supplies, and combat. Rare enemies on the minimap (`VIGNETTE_MINIMAP_UPDATED`) are a clue on WoW Forever only.
- Order:
  1. The player's rule (`drawer`, or an older `hide = false` rule which means Alerts); a rule for lines like the notice wins over an addon rule, also for an older `hide = false` rule.
  2. Type `error` goes to Errors.
  3. Most arrivals in the error red color (line color or a red color code across several words to the end, not a single red word or red sender name) go to Errors.
  4. Command replies (`reply`) go to Replies.
  5. Short error text (`error` method) goes to Errors.
  6. Questions, raid warnings, and LibToast messages go to Alerts.
  7. High or emergency urgency goes to Alerts (also at a login).
  8. Type `status` or `update` goes to Chatter.
  9. LibThatThat notices with `normal` urgency go to Alerts (also at a login).
  10. A line that an addon has not said at a login before goes to Alerts, once the addon is known from two or more earlier logins.
  11. Lines within 20 seconds after a login or reload, when no clue counts exist yet or most arrivals of that kind came at a login, go to Chatter. A login line that comes late counts as one only within 120 seconds after the login, when at least 3 arrivals, most of them at a login, are known.
  12. Most arrivals sent through LibSink-2.0 with the `ChatFrame` output (`notice` clue, because the message is only in chat) go to Alerts.
  13. Most arrivals right after a matching game event go to Alerts.
  14. Most arrivals right after a mouse click on a window or button (not the game world) go to Replies.
  15. Lines with an item, quest, or spell link go to Alerts.
  16. A line seen in 3 or more earlier sessions and 10 or more times in all goes to Chatter (marked as a guess).
  17. Everything else stays in Alerts (marked as a guess).
- Only Alerts count as new in the minimap badge, window title, summary, and new marks. Within Alerts, item and money lines from one addon, each within a minute of the next, share one row that does not count as new. A single item line without money stays counted as new.
- An unread notice in Alerts (`front`) stays there until the player looks (reason `waits`), whatever is learned meanwhile, even when it repeats at a login. Its higher urgency stays too.
- Lines that differ only in numbers, linked names, or the words after a last colon are one kind. They share one row, which opens to show each line with its own details and rules. New and read lines never share a row. "Only lines like this" covers the same kind, except on a LibThatThat notice where it uses addon and `kind` instead of the words (**tested in the simulator**, **not tested in the game**).
- Search and filters look across all drawers.
- In the list, a title does not repeat the sender's name ("SellThat: ..." or "[SellThat] ..."). The details show the whole line.
- Familiarity and clue counts are account-wide. They are saved in `MissedThatDB.known` as numbers for each kind of line (with per-kind `seen` tables), never as text, for 30 days, up to about 4,000 kinds. Kinds are recognized by a new number, so familiarity learned before starts again. When the player moves a notice, MissedThat also counts right and wrong per clue in `MissedThatDB.judged` on this computer only (undo subtracts it); choices against the toast rubric are counted there as `toast.<reason>.wrong`.
- The rule "Where it goes" replaces "Show this" and has `Automatic`, `Alerts`, `Errors`, `Replies`, `Chatter`, and `Hide`. An old saved "always show" (`hide = false`) means Alerts.
- Planned, not built: a lookup by addon and exact shape for popular addons (**proposed**, not built).
- Known limits: how often the clues are right is not measured yet (**not tested in the game**). A private replay of 147 kinds of saved lines on 2026-12-27 (**tested in the simulator**) put 36 in Chatter by the login clue and left 85 as guesses in Alerts, because older recordings do not hold the new clues. With "List each one", all repeats of a line share the place of the newest one.

## Pause, catch up and finish (agreed in ROADMAP.md on 2026-12-31; tested in the simulator on both clients, not tested in the game)

The design is option A of `prototypes/catch-up`, with the changes that its README lists.

**Fights and absences** (`Moments.lua`)
- A fight, or being away, starts a moment. What is recorded meanwhile carries its number (`moment`), so the same line before and during a fight is two entries. A new fight goes on with a moment that the player has not looked at.
- Lines from chat and notices of `MissedThat.Send` wait meanwhile. `high` and `emergency` show at once. Notices through LibThatThat follow LibThatThat, which holds only `low` and `very_low` in a fight.
- Two seconds after the fight or absence one reminder shows, in place of a row of late notices. **Remind me** (`remind`): when something matters (start value), always, or never. With never, the lines show one by one after the fight, as before.
- Something matters when it still needs the player, is a question, is `high` or `emergency`, has a clear reason (the same as for a notice), or was chosen by the player. A guess does not.
- What was urgent and already showed in the fight is not told again. After an absence it is.
- At a login, the reminder tells what is new there or urgent, and what runs out within a day.
- Whispers are only counted, in memory. Who sent them and what they say is not looked at. When the game protected a text, the panel says that something is missing.

**The reminder and the panel** (`CatchUp.lua`)
- The reminder gives the number and the notice that matters most. It stays 12 seconds times **Time on screen**, or until a click (`remindStay`). Right-click closes it.
- The panel is 320 wide, at the right or left side (`panelSide`). It opens only on a click: the reminder, Shift and the minimap button, **To do** at the left of the history, or `/mst missed`.
- On top is the To do list, then what they missed, the most urgent first. `HIGH` and `URGENT` are written, so that the color is not needed.
- **To do** (puts it on the list), **Dismiss**, **Done**, and **Open** when its addon can. **Clear all** empties the panel, and leaves the history and the To do list. **See all in history** shows that fight there.
- A new fight closes it and leaves everything new. When the player closes it, or presses Escape, what it listed is read.
- One sound (`remindSound`) and one flash of the taskbar (`remindFlash`) for everything within 5 seconds. Both are off until the player turns them on.

**To do** (`Store.lua`, `MissedThatHistory.needs`)
- Copies, apart from the history, so neither 7 days nor 5,000 notices remove them. At most 200, and 50 from one addon. What does not fit is refused, and nothing else is pushed out.
- What ran out is marked and goes a day later. What the player finished does not come back with the same key for 30 days (`finished`).
- Deleting the history deletes them too, and the question says so.
- **Seen in the game** on WoW Forever, 2027-01-01: the reminder came after a fight and opened the panel, **To do** and **Done** in the history worked, and Escape closed the panel. **Done** in the panel is **tested in the simulator** only. Classic Era is not played yet.
- Each row of the history has **To do**, or **Done** once it is on the list, when the list is at least 420 wide. A narrower list has it in the details. The line at the bottom names the notice, with one undo. **Notice on** / **Notice off** needs 520.

**The open door** (`API.lua`): [API.md](API.md) has the whole contract. An addon can only register under its own folder name.

**Moments of the game** (`Sources/Game.lua`): a summon, a resurrection (not on Hardcore), mail with something inside that runs out within 3 days, and auctions. Each has its own switch under **Sources**. Names of players, and the sender and subject of mail, are not read. Nothing answers for the player. **Not known yet**: whether the auction event comes on Classic Era or away from the auction house, and whether `CANCEL_SUMMON` also comes after the player accepts.

**Known lines** (`Known.lua`): 24 lines of 15 addons, found in their source and not yet seen in the game. [KNOWN-LINES.md](KNOWN-LINES.md) explains the format. They go to Alerts (reason `listed`), with a category and an urgency when the line has none. The player's rules win.

**SilverDragon** (`Sources/SilverDragon.lua`): rares through its public callback, without a second notice. When its own LibSink output is on, that one is recorded instead.

## Organizing LibThatThat notices on screen (Step E, issue #6, `NullStatBonus/wow-libthatthat#135`; tested in the simulator, not tested in the game)

Decided by the owner on 2026-12-26 (**decided**):

- All notices are in one display by default.
- The player can separate any category, up to one display for each category.
- Size and appearance can change for one category or for all.
- A category can be muted or get a maximum urgency.
- MissedThat is the main place to configure this.
- Without MissedThat, addons that use LibThatThat control their own notices and the player sees no category choices.
- The full structure must be in the first LibThatThat bus release, so later versions do not risk compatibility.
- The owner approved the mockup in `prototypes/notice-displays` on 2026-12-26 (matching the sibling addons).
- It is the "On screen" page under Setup in the settings window (page order: Home, Sources, On screen, Appearance, Advanced, About; `/mst settings screen` or `/missedthat settings screen`).
- Toasts for captured lines from other addons are chosen by a rubric by default, and the player's choice always wins (**decided** on 2026-12-27; built in `MissedThat/Toasts.lua`, **tested in the simulator** on both clients, **not tested in the game**).

Behavior in `MissedThat/OnScreen.lua` (**tested in the simulator** on both clients with the embedded LibThatThat 1.0.21, **not tested in the game**):

- MissedThat calls `NoticeSettings("MissedThat")` once after its data loads and never writes the library's saved tables itself.
- Order on the page: button **"Open notice settings"** (opens Appearance > Notices; hidden when settings are read-only); **Lines from chat** (check boxes "Show lines from chat as notices", saved as `noToasts` when off, and "Choose notices for me", saved as `noAutoToasts` when off, the slider "Time on screen", plus "See what I chose" to open the history filtered to chosen toasts); **Quick layouts** (**One group**, **Combat in the center**, **Quiet corner**) with **Undo the quick layout**; **By category** with a count of separate and muted categories; **By addon**.
- **Quick layouts**: change only groups. Mutes, highest levels, and the position of the main group stay. Addons with their own place return to the main group, and an addon with its own group keeps its own look through quick layouts and undo (**tested in the simulator** on both clients, **not tested in the game**). **Undo the quick layout** restores the groups from before. It goes away when the groups change in any other way, also when the player moves, recolors, resizes or locks one, or when an addon it would restore uses another profile. Quick layout cards have no small pictures, because the shared control has none.
- **By category**: every closed row has a list for its group (**With the others**, **Own group**, **With \<another category\>**) and a check box **Show on screen**. An open row has **Highest level** (**No limit**, **High**, **Normal**, **Low**, **Very low**), and when the category has its own group: **Show sample**, **Show at once** (1 to 20, 3 until chosen, never follows the main group), **Stack direction**, **Size**, **Background color**, **Background opacity**, **Text opacity**, **Icon opacity**, **Lock position** (check box), **Move**, **Reset position**, and **Default look**. Apart from **Show at once**, a group follows the main group until it gets its own value. **Default look** resets the group's look to follow the main group (and **Show at once** to 3) and does not unlock or move the group (**tested in the simulator** on both clients, **not tested in the game**).
- **Samples and moving**: giving a category a group shows a temporary sample there, **Show sample** in Appearance > Notices shows one in each group, and **Show sample** in an open category or addon group shows one in that group. Showing samples or changing groups withdraws only samples, never real toasts. Samples have the lowest urgency, so real notices go first. When the player mutes MissedThat in the library's window, the page says why samples and toasts from chat are muted. Samples and toasts from chat are sent through a temporary source (`OnScreen.Source()`), so neither is saved again, and MissedThat is not listed as an addon that sends. **Move** moves one group at a time.
- **By addon**: pick an addon, then **Show on screen** (check box), **Highest level** (**No limit**, **High**, **Normal**, **Low**, **Very low**), **Category**, **"Show in its own group"** (check box), and when that is on the same look rows and buttons as for a category. The own group belongs to the profile of that addon (so a profile saved by a newer version is read-only for its own group). A button **"More choices for each addon"** opens LibThatThat's own window. It is hidden when the loaded library does not offer `OpenSettings` (**tested in the simulator** on both clients, **not tested in the game**).
- With no addon sending shared notices, the page says so and the choices can still be made.
- With settings from a newer library, the page shows them read-only without changing them.

### Toasts for captured lines (`MissedThat/Toasts.lua`; tested in the simulator, not tested in the game)

The interface calls these notices; "toast" is only the internal name here and the name of the small style next to "Warning" in LibThatThat.

- An addon that uses a notice library decides itself what is worth a toast, and the rubric is the fallback for all others (**decided** on 2026-12-27; built in `MissedThat/Toasts.lua`, `Clues.lua`, `OnScreen.lua` (`N.Speaks`), and `Sources/LibSink.lua`, **tested in the simulator**, **not tested in the game**):
  - **LibThatThat**: notices are never judged or shown twice, and the rubric leaves the chat lines of an addon that registered with shared notices (`N.Speaks`) alone.
  - **LibSink-2.0**: when the output the player chose for the addon is `ChatFrame`, the message is only in chat, so it carries the `notice` clue, goes to Alerts, and is a clear reason for a toast. With any other output (on screen, `None`, `MissedThat`, or the default), there is no automatic toast.
  - **LibToast-1.0**: already on screen, never repeated.
  - Once an addon is seen using LibSink or LibToast in this session, the rubric leaves its other lines alone.
- For all other addons, without a choice of the player (and while **Choose notices for me** is on), a line is a toast when it is in Alerts for a clear reason: most lines of its kind came with a game event (one line of the kind is enough for loot, money, quests, skills, and world; at least two lines of the kind are needed for combat, group, and supplies, because those events come so often that one can be a coincidence), or with the `notice` clue (LibSink-2.0 set to `ChatFrame`), or its addon says it for the first time at login (it does not show automatically when it comes again later), or the player moved it to Alerts, or it was sent as urgent. Guesses, a link alone, sums of money, replies, errors, routine login lines, and what is on screen already stay quiet.
- After an automatic toast is accepted by LibThatThat (not after a toast the player chose), the same addon and reason (including `notice`) stay quiet for 5 minutes; only lines sent as urgent (`high` or `emergency`) skip the pause, not lines whose urgency the player raised.
- A choice of the player (**Automatic**, **Yes**, or **No** in the details, for lines like one notice or for a whole addon; clicking **Notice on** / **Notice off** on a row when the list is at least 520 wide saves an explicit Yes or No, while Automatic is chosen in the details) always wins over all of this, has no 5-minute pause, and has one undo. Choices against the rubric are counted in `MissedThatDB.judged` as `toast.<reason>.wrong`, on this computer only (undo subtracts it).
- Saved as rule field `toast` (per addon or per kind of line), `noToasts` ("Show lines from chat as notices"), `noAutoToasts` ("Choose notices for me"), and `noticeTime` ("Time on screen") on the **On screen** page.
- **Time on screen**: a line from chat stays 3 seconds at very low urgency, 3.75 at low, 4.5 at normal, 6 at high, and 7.5 at emergency. The slider changes all of them from 25% to 200% in steps of 5 (`noticeTime`, a number in percent, saved for all characters; 100% is not saved, and a damaged value counts as 100%). LibThatThat shows nothing for more than 15 seconds and adds a short fade. This does not change notices that other addons send through LibThatThat, because the library has no setting for that (**tested in the simulator** on both clients, **not tested in the game**).
- Not offered for large screen text (`raid`), LibToast (`libtoast`), pop-ups (`popup`), or LibThatThat notices (`libthatthat`), which are on screen already. Hidden lines do not show as toasts.
- Lines from one addon within half a second become one toast, showing the most urgent line of the burst (the newest on a tie, and an automatic line does not replace a line the player chose) and how many lines arrived. Urgent lines (`high` or `emergency`) are kept apart from lines that wait for the end of a fight.
- During a fight, toasts wait until combat ends unless they are urgent (`high` or `emergency`). A toast turned off while its line waits does not show.
- At a login, only lines chosen themselves, lines an addon says for the first time at login (which do not show automatically when they come again later), or urgent ones show; a whole-addon rule stays quiet at login unless urgent.
- Sent through MissedThat's temporary LibThatThat source (`OnScreen.Source()`), so they appear in the group of their category and are never saved twice. Library errors are contained and do not reach the source addon.
- In a text of the game, `||` is one written bar and starts no code. The history and the notices on screen show it as a bar (`ns.Plain`, `ns.Literal`; **tested in the simulator** on both clients, **not tested in the game**).
- MissedThat registers this source with its own icon (`ns.ICON`, also on the settings window and the minimap button). A line from a certain sender (`sure` is `known`) carries that addon as `origin`, so the mute and highest level that the player chose for it in the shared notice settings count too. A likely or unknown sender is not passed on (**tested in the simulator** on both clients, **not tested in the game**). LibThatThat draws the icon on a notice without a picture: that of a certain sender that registered one, otherwise MissedThat's.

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
- LibThatThat notices skip protected values, text with player links, and any notice when player chat came in the frame it reached MissedThat or the frame before, because it was sent in one of those two; chat in a later frame does not drop it (**tested in the simulator** on both clients, **not tested in the game**).
- The CheckThat bridge (`MissedThat/CheckThatBridge.lua`) reports only counts and choices, never notice text, names, or what the player typed; while CheckThat is installed, it looks only at whispers from the player's own character, only for the fixed test phrase "missedthat privacy check", and reports only that it came. A test plan cannot search the history for other words. Without CheckThat it does nothing (**tested in the simulator**; **seen in the game** on both Classic Era 1.15.9 and WoW Forever 1.60.1 (71619)).
- Known privacy limits: a line that an addon prints can hold a player's name as plain words (for example who won an item), and it is saved like the rest of the line; an addon that repeats a whisper later in its own words cannot be recognized; a notice sent more than a second before MissedThat started listening is checked only for player links, not against chat at the start (**tested in the simulator** on both clients, **not tested in the game**).

## Build steps (proposed)

Each step should be usable on its own (**proposed**):

- **Step A** (issue #7, **tested in the simulator** on both clients; ran in the game on 2026-12-26 on both Classic Era 1.15.9 (71313) and WoW Forever 1.60.1 (71619) — reload, hide rule, and undo passed on both): `MissedThat/Store.lua` and `MissedThat/Main.lua` — store, entry format, rules, 7-day expiry, and 5,000-entry cap, with offline simulator tests.
- **Step B** (issue #9, **tested in the simulator** on both clients with the real libraries; ran in the game on 2026-12-26 on Classic Era 1.15.9 (71313) and WoW Forever 1.60.1 (71619) — senders are named, for example SellThat, KeepThat, Zygor, and a whisper stayed out on both clients; the same-frame game-error filter is not yet proven in the game): `MissedThat/Sender.lua`, `MissedThat/Capture.lua`, and `MissedThat/Sources/` — recording from chat, error text, raid warnings, pop-ups, AceConsole, LibSink (at `Pour`, and as an output named `MissedThat`), and LibToast (last in priority), with sender detection, per-source switches (`MissedThatDB.off[method]`), same-frame chat-window deduplication, next-frame player-chat filtering, and synchronous command-reply detection.
- **Step C** (issue #4, **tested in the simulator** on both clients with the embedded LibThatThat 1.0.21 in `tests/test_shared_notices.lua`; on 2026-12-26, event notices with urgency and `shown` or `cancelled` results from LibThatThat's test addon were **seen in the game** on both clients, while muted, waiting, and skipped results and notices from a normal addon are **not tested in the game**): `MissedThat/Sources/LibThatThat.lua` — LibThatThat shared-notice listener (`wow-libthatthat#110`) with its own check box (`MissedThatDB.off.libthatthat`, listed under Settings > Sources), one entry per notice with update and result tracking, hidden muted notices, normal-or-higher urgency shown first, and privacy checks. Works with the embedded LibThatThat 1.0.21 (minor 21).
- **Step D** (issue #11, **tested in the simulator** on both clients; on 2026-12-26 on both Classic Era 1.15.9 and WoW Forever 1.60.1 (71619), `plans/missedthat.yaml` passed open from minimap, what is shown first, search and filter, hide and undo, settings, theme, and window in a fight, and window opening and saved place are **seen in the game** on both; sorting notices into drawers, the settings window layout and Classic default theme, the Appearance tabs and window look options, history text/icon opacity, the updated chat commands, and the five newer history-window behaviors above are **tested in the simulator** on both clients and **not tested in the game**): `MissedThat/Window.lua`, `MissedThat/Minimap.lua`, `MissedThat/Settings.lua`, `MissedThat/Interest.lua`, and `MissedThat/Clues.lua` (using the embedded LibThatThat 1.0.21, minor 21) — history window (with text and pictures following text and icon opacity), minimap button, unread count for Alerts only, drawers (Alerts, Errors, Replies, Chatter, and Guesses across them), "since you last looked", list by time or addon, search, filters (including "While I was busy"), details, rules ("Where it goes") with one undo, "Show hidden", and a separate settings window built with `NewSettingsWindow` (940 x 620 default size, one-sentence help line on every page, check boxes for on/off settings; Setup: Home, Sources, On screen; Display: Appearance with Theme and Notices tabs, falling back to the theme list on an older LibThatThat; Addon: Advanced, About with a CLI tab; `theme` starting at Classic for new players with `"black"` written once for existing saved data without a chosen theme, `look`, and `sharedTheme` in `MissedThatDB`; no Profiles page).
- **In-game test plan** (issue #18, **tested in the simulator** on both clients; ran on Classic Era 1.15.9 and WoW Forever 1.60.1 (71619) on 2026-12-26 with 11 of 12 steps passed on both): `plans/missedthat.yaml` (12 short steps, 10 self-checked, any character of any level, no money needed) covers history kept after a reload, the minimap button, what is shown first, search and filter, hide rule and undo, settings, theme, the history window in a fight, whispers not saved, and no Lua errors. On both clients, the last step (errors) could not be judged because CheckThat's list of blocked actions was full of older entries; its error and blocked lists do not mention MissedThat. The plan was changed after both runs so that a full list no longer blocks that step; the changed step has not run in the game yet. `make plan` checks it and writes the import text to `build/missedthat.ct`. `MissedThat/CheckThatBridge.lua` holds every CheckThat call, reports only counts and choices (never notice text, names, or what the player typed), and does nothing without CheckThat; while CheckThat is installed, it looks only at whispers from the player's own character, only for the fixed test phrase "missedthat privacy check", and reports only that it came. A test plan cannot search the history for other words.
- **On screen test plan** (issue #6, **tested in the simulator** on both clients, **not tested in the game**): a second plan, `plans/missedthat.screen.yaml`, checks on-screen notices in 4 short steps: the version, moving the sample notice from Appearance > Notices, giving Combat its own group and taking it back, and errors (not run in the game yet). `make plan` checks every plan and writes `build/missedthat.ct` and `build/missedthat.screen.ct`.
- **Step E** (issue #6, `wow-libthatthat#135`, **tested in the simulator** on both clients with the embedded LibThatThat 1.0.21, **not tested in the game**): `MissedThat/OnScreen.lua` and `MissedThat/Toasts.lua` — the "On screen" page under Setup (page order: Home, Sources, On screen, Appearance, Advanced, About; `/mst settings screen` or `/missedthat settings screen`), plus rubric-chosen toasts for captured lines (`tests/test_toasts.lua`). Calls `NoticeSettings("MissedThat")` once after data loads and never writes the library's saved tables itself. Covers the "Open notice settings" button (to Appearance > Notices, hidden when read-only), Lines from chat ("Show lines from chat as notices", "Choose notices for me", and "See what I chose"), Quick layouts (One group, Combat in the center, Quiet corner, with Undo the quick layout; an addon with its own group keeps its own look through quick layouts and undo), By category (with separate/muted count, closed row group list and Show on screen check box, and open row Highest level plus own-group Show sample, Show at once, Stack direction, Size, Background color, three opacities, Lock position, Move, Reset position, and Default look), By addon (Show on screen, Highest level, Category, "Show in its own group" with the same look rows and buttons, plus "More choices for each addon" when the library has `OpenSettings`), temporary samples and toasts from chat that are never saved twice (with MissedThat omitted from the addon list), keeping choices usable when no addon sends shared notices yet, and read-only display for settings from a newer library.
- **Later versions** (**decided** not version 1): game events, DBM and BigWigs details, addons' own toasts, SellThat summary, daily counts, sound and taskbar flash.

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
