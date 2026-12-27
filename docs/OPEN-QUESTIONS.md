# Open questions

Status: in progress. Step A (issue #7: `Store.lua` and `Main.lua`), Step B (issue #9: `Sender.lua`, `Capture.lua`, and `Sources/`), Step C (issue #4: `Sources/LibThatThat.lua`), Step D (issue #11: `Window.lua`, `Minimap.lua`, and `Settings.lua`, using an unpublished embedded LibThatThat release candidate for 1.0.21, minor 21, commit `ac42ea8`, which must be replaced by the published 1.0.21 before release), Step E (issue #6: `OnScreen.lua`), and `Interest.lua` exist in `MissedThat/`. Step A, Step B, Step D (`Window.lua`, `Minimap.lua`, and `Settings.lua`), and `Interest.lua` are **tested in the simulator** on both clients (Step B with the real libraries) and ran in the game on both Classic Era 1.15.9 and WoW Forever 1.60.1 (71619) on 2026-12-26. Step E (`OnScreen.lua`) is **tested in the simulator** on both clients with the embedded LibThatThat candidate and is **not tested in the game**. `plans/missedthat.yaml` passed 11 of 12 steps on both clients (reload, open from minimap, what is shown first, search and filter, hide and undo, settings, theme, window in a fight, and a whisper staying out). The last step (errors) could not be judged on either client because CheckThat's list of blocked actions was full of older entries; its error and blocked lists do not mention MissedThat. The plan was changed after both runs so that a full list no longer blocks that step; the changed step has not run in the game yet. Step C is **tested in the simulator** on both clients with this embedded candidate (`tests/test_shared_notices.lua`). On 2026-12-26, MissedThat recorded LibThatThat shared notices from LibThatThat's own test addon on both clients: event notices with their urgency and with the results shown and cancelled (**seen in the game** for those; muted, waiting, and skipped results and notices from a normal addon are **not tested in the game**). It works with the embedded candidate; no released LibThatThat has shared notices yet. Still not proven in the game: the filter for the game's own errors, the changed errors step of `plans/missedthat.yaml`, muted, waiting, and skipped results or normal-addon notices in Step C, and the "On screen" settings page (Step E). The earlier capture prototype (`prototypes/capture-probe`, not the Step B code) ran briefly in the game on WoW Forever. Each section marks what is **decided**, **proposed**, **tested in the simulator**, **seen in the game**, or **not tested in the game**.

## Sender detection accuracy and real stack format

- **Status**: Step B code (`MissedThat/Sender.lua`, `MissedThat/Capture.lua`, issue #9) is **tested in the simulator** on both clients with the real libraries. Capture, sender names, and whispers staying out were **seen in the game** on WoW Forever 1.60.1 and Classic Era 1.15.9 (2026-12-26). Dungeons, long busy chat, and the filter for the game's own errors are still **not tested in the game**. The earlier prototype (`prototypes/capture-probe`, issue #1, not the Step B code) also ran for about 2 minutes in the open world on WoW Forever 1.60.1 build 71619.
- **What we know**: In the simulator, sender detection reads the call stack, skips library files (because a shared library lives in the folder of whichever addon loaded it), and returns `unknown` when unsure. In the 2-minute open-world prototype run on WoW Forever 1.60.1 build 71619, 11 of 11 self-test kinds were right and 21 of 23 real addon notices were named from 11 addons. Blizzard's Classic Era interface source uses the same raid-warning, error-frame, and pop-up entry points as MissedThat's hooks (see [Classic Era, from Blizzard's interface source](RESEARCH.md#classic-era-from-blizzards-interface-source)), though that does not replace an in-game check.
- **Why it still matters**: Shared message areas reach 230 of 268 surveyed addons (issue #3). Dungeons and longer play with more addons are not yet confirmed in the game.
- **How to answer**: Run the Step B addon code in the game on WoW Forever (16001) and Classic Era (11509), including dungeons and longer sessions with common addons, and compare detected senders against actual sources (`plans/missedthat.yaml` covers the whispers-not-saved check).

## What WoW Forever protects and how it behaves through LibSink and pop-ups

- **Status**: **not tested in the game** (Step B's checks are **tested in the simulator** on both clients with the real libraries).
- **Why it matters**: WoW Forever inherits Retail's protected values ("secret values"). Sources describe chat protection in instances, encounters, and PvP matches, but open-world limits and protected text passing through LibSink and pop-ups are not confirmed. MissedThat must skip protected values without errors (**decided**), and Step B avoids comparing or searching notice text until the next frame, when it is known that no player chat came in the same frame.
- **How to answer**: Test protected-value checks in the open world, instances, encounters, and PvP—including text sent through LibSink and pop-ups—on WoW Forever (interface 16001).

## Hook cost and rule speed in the game

- **Status**: Step A (`MissedThat/Store.lua`, issue #7), Step B (`MissedThat/Capture.lua`, `MissedThat/Sender.lua`, `MissedThat/Sources/`, issue #9), and Step D (`MissedThat/Window.lua`, `MissedThat/Minimap.lua`, issue #11) are **tested in the simulator**. Capture, sender names, saving, and the window opening were **seen in the game** on WoW Forever 1.60.1 and Classic Era 1.15.9. Hook cost during long busy chat, combat, and dungeons, and view-time rule speed against 5,000 entries are still **not tested in the game**. The earlier prototype (`prototypes/capture-probe`, not the Step B code) was timed briefly in the open world on WoW Forever 1.60.1 build 71619.
- **What we know**: In the 2-minute open-world prototype run on WoW Forever 1.60.1 build 71619, reading the stack and finding the sender took about 22 microseconds, and skipping player chat took 0.1 microseconds. In the Lua 5.1 load test (`prototypes/capture-probe`, issue #1, without the game's `debugstack`), naming the sender took 11 microseconds with a 5-line stack and 77 microseconds with a 45-line stack, and an entry used about 450 bytes of memory and 160 bytes saved (about 0.8 MB saved for 5,000 entries). In Lua 5.1 on a test machine (not in the game) with 5,000 entries in `MissedThat/Store.lua` (issue #7), adding a notice took up to 0.04 ms, listing took 4 ms, first search took 17 ms, later searches took 2 ms, and loading took 18 ms. Applying player rules when shown is **decided** (approved with the issue #5 mockup).
- **Why it still matters**: Long busy chat, combat, dungeons, Classic Era, Step B's own code, and filtering and sorting 5,000 entries with view-time rules have not been measured in the game yet.
- **How to answer**: Measure Step B's hook and `debugstack` cost during long busy chat, combat, and dungeons, and measure view-time rule speed against 5,000 stored entries in the game on both clients.

## Whether hooks spread taint to protected actions

- **Status**: Step B capture and opening the history window during a fight were **seen in the game** on WoW Forever 1.60.1 (71619) and Classic Era 1.15.9 on 2026-12-26 (`plans/missedthat.yaml`). The errors step could not be judged on either client because CheckThat's list of blocked actions was full of older entries; its error and blocked lists do not mention MissedThat. The plan was changed after both runs so that a full list no longer blocks that step; the changed step has not run in the game yet. Dungeons, secure panels, and taint logging are still **not tested in the game**. The earlier prototype (`prototypes/capture-probe`, not the Step B code) had a 2-minute open-world check on WoW Forever 1.60.1 build 71619: 5 hooked functions stayed secure, 0 errors, 0 blocked actions, and the owner used action bars, bags, and the map during a fight with everything opening normally.
- **Why it still matters**: Hooking shared frames or global functions can taint protected game actions (such as combat or secure frames). A short open-world prototype run does not rule out taint in the Step B code, in dungeons, on Classic Era, or during longer sessions.
- **How to answer**: Test all Step B hooks in combat, in dungeons, with secure UI panels open, and with taint logging enabled on both clients before any release (`plans/missedthat.yaml` covers the history window in a fight and no Lua errors).

## Late-loading libraries in the game

- **Status**: **tested in the simulator** (`prototypes/capture-probe`, issue #1, and Step B, issue #9, with the real libraries on both clients); **not tested in the game**.
- **What we know**: In the simulator, libraries that load late are handled by scanning again when an addon loads.
- **Why it still matters**: Load-on-demand addons and late embeds need confirmation under real client load order on both clients.
- **How to answer**: Test load-on-demand addons that embed AceConsole, LibSink, or LibToast in the game on both clients.

## Command reply detection in the game

- **Status**: **tested in the simulator** (Step B, issue #9, on both clients with the real libraries); **not tested in the game**.
- **What we know**: In Step B, text from chat, AceConsole, or LibSink that a typed command prints while it runs is saved as type `reply`. Text that comes later, such as after a server answer, is not recognized as a reply. Pop-ups stay `question`.
- **Why it still matters**: Detection depends on the real call stack when a player runs a slash command in each client.
- **How to answer**: Run slash commands from several addons in the game on WoW Forever (16001) and Classic Era (11509) and verify that synchronous replies are saved as `reply` while pop-ups stay `question`.

## LibThatThat shared-notice bus release and type mapping

- **Status**: Step C (`MissedThat/Sources/LibThatThat.lua`, issue #4) is built and **tested in the simulator** on both clients with the embedded 1.0.21 release candidate (minor 21, commit `ac42ea8`, unpublished) in `tests/test_shared_notices.lua`. On 2026-12-26, MissedThat recorded LibThatThat shared notices from LibThatThat's own test addon on both Classic Era 1.15.9 and WoW Forever 1.60.1 (71619): event notices with their urgency and with the results shown and cancelled (**seen in the game**). Muted, waiting, and skipped results and notices from a normal addon are still **not tested in the game**. It works with the embedded candidate and its switch is listed under Settings > Sources. The bus (`NullStatBonus/wow-libthatthat#110`) is **not in a LibThatThat release yet**; replace the embedded candidate with the published 1.0.21 before release.
- **Why it matters**: Muted, waiting, and skipped results and notices from a normal addon are not yet seen in the game, and no released LibThatThat has shared notices yet. `category` is planned on the LTT record (using the same IDs as MissedThat) but not yet in a release. Each addon chooses its own `type` names; unrecognized names currently fall back to `event`. Notices that LibThatThat stored before MissedThat started are only checked for player links, because the bus does not say in which frame they were sent.
- **How to answer**: Verify muted, waiting, and skipped results and notices from a normal addon in the game, replace the embedded candidate with published LibThatThat 1.0.21 before release, and decide whether any addon-chosen `type` names need mapping beyond falling back to `event`.

## On-screen display settings and `lib.NoticeSettings` (issue #6, `NullStatBonus/wow-libthatthat#135`)

- **Status**: **decided** on 2026-12-26; built in `MissedThat/OnScreen.lua` (Step E) and **tested in the simulator** on both clients with the embedded LibThatThat candidate, **not tested in the game**. The "On screen" page sits under Display (page order: Home, Sources, On screen, Appearance, Advanced, About; also `/missedthat settings screen`). MissedThat calls `NoticeSettings("MissedThat")` once after its data loads and never writes the library's saved tables itself. With no addon sending shared notices, the page says so and the choices can still be made (unlike the mockup, which showed only the message). With settings from a newer library, the page shows them without changing them.
- **Why it matters**: `lib.NoticeSettings` exists in the embedded 1.0.21 release candidate (not yet in a LibThatThat release), and `OpenSettings` (for the "More choices for each addon" button) is not in the embedded candidate yet. The page has not been tested in the game yet.
- **How to answer**: Replace the embedded candidate with published LibThatThat 1.0.21 before release, test the "On screen" page in the game on both clients, and check "More choices for each addon" once `OpenSettings` is in LibThatThat.

## History window, settings window, and minimap button in the game

- **Status**: **tested in the simulator** on both clients (Step D, issue #11: `Window.lua`, `Minimap.lua`, and `Settings.lua`, using the embedded LibThatThat release candidate for 1.0.21, minor 21, commit `ac42ea8`, unpublished). On 2026-12-26, `plans/missedthat.yaml` passed 11 of 12 steps on both Classic Era 1.15.9 and WoW Forever 1.60.1 (71619): reload, open from minimap, what is shown first, search and filter, hide and undo, settings, theme, and the window in a fight (**seen in the game**). The history window keeping its place was also **seen in the game** on both clients. Still **not tested in the game**: dragging the minimap button, opening settings from the game's AddOns settings, marking notices as read on close or logout, and the five newer history-window behaviors (second click closing menus, smaller sender icon or letter in an opened group, exact local date and time in details, hovering an age, and 30-second age refresh).
- **Why it matters**: Dragging the minimap button, the AddOns settings launcher, marking notices as read on close or logout, and the five newer history-window behaviors have not been proven in the game yet.
- **How to answer**: Test dragging the minimap button, opening settings from the game's AddOns settings, marking notices as read on close or logout, and the five newer history-window behaviors in the game on WoW Forever (16001) and Classic Era (11509).

## What is shown first in the game

- **Status**: **tested in the simulator** (`MissedThat/Interest.lua`); the initial check in `plans/missedthat.yaml` passed on both Classic Era 1.15.9 and WoW Forever 1.60.1 (71619) on 2026-12-26 (**seen in the game**). Longer play across several logins is still **not tested in the game**.
- **Why it matters**: The folding rules were tuned on 145 recorded lines from two clients and only checked once per client so far, not across longer play.
- **How to answer**: Play across several logins on WoW Forever (16001) and Classic Era (11509) and check whether useful lines stay in front while login and routine noise stays folded (`plans/missedthat.yaml` includes an initial check).

## Which insights are useful in daily play

- **Status**: **proposed**, **not tested in the game** (daily counts and SellThat summaries are **decided** for later, not version 1).
- **Why it matters**: Unproven summaries can add noise instead of reducing guesswork.
- **How to answer**: Use the working history and catch-up view during real play sessions and note which summaries actually prompt action and which ones get ignored.

## CurseForge name availability

- **Status**: **not tested**.
- **Why it matters**: No GitHub repository or addon named MissedThat was found on 2026-12-26, but the CurseForge page check was blocked.
- **How to answer**: Check CurseForge directly in a browser before publishing there to confirm the name is free.
