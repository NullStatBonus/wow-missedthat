# Open questions

Status: in progress. Step A (issue #7: `Store.lua` and `Main.lua`), Step B (issue #9: `Sender.lua`, `Capture.lua`, and `Sources/`), and Step D (issue #11: `Window.lua` and `Minimap.lua`, using embedded LibThatThat v1.0.20) exist in `MissedThat/`, **tested in the simulator** on both clients (Step B with the real libraries), **not tested in the game**. The earlier capture prototype (`prototypes/capture-probe`, not the Step B code) ran briefly in the game on WoW Forever. Each section marks what is **decided**, **proposed**, **tested in the simulator**, or **not tested in the game**.

## Sender detection accuracy and real stack format

- **Status**: Step B code (`MissedThat/Sender.lua`, `MissedThat/Capture.lua`, issue #9) is **tested in the simulator** on both clients with the real libraries, **not tested in the game**. The earlier prototype (`prototypes/capture-probe`, issue #1, not the Step B code) ran in the game for about 2 minutes in the open world on WoW Forever 1.60.1 build 71619; Classic Era, dungeons, and long busy chat are **not tested in the game**.
- **What we know**: In the simulator, sender detection reads the call stack, skips library files (because a shared library lives in the folder of whichever addon loaded it), and returns `unknown` when unsure. In the 2-minute open-world prototype run on WoW Forever 1.60.1 build 71619, 11 of 11 self-test kinds were right and 21 of 23 real addon notices were named from 11 addons.
- **Why it still matters**: Shared message areas reach 230 of 268 surveyed addons (issue #3). The Step B addon code itself, Classic Era (11509), dungeons, and longer play with more addons are not yet confirmed in the game.
- **How to answer**: Run the Step B addon code in the game on WoW Forever (16001) and Classic Era (11509), including dungeons and longer sessions with common addons, and compare detected senders against actual sources.

## What WoW Forever protects and how it behaves through LibSink and pop-ups

- **Status**: **not tested in the game** (Step B's checks are **tested in the simulator** on both clients with the real libraries).
- **Why it matters**: WoW Forever inherits Retail's protected values ("secret values"). Sources describe chat protection in instances, encounters, and PvP matches, but open-world limits and protected text passing through LibSink and pop-ups are not confirmed. MissedThat must skip protected values without errors (**decided**), and Step B avoids comparing or searching notice text until the next frame, when it is known that no player chat came in the same frame.
- **How to answer**: Test protected-value checks in the open world, instances, encounters, and PvP—including text sent through LibSink and pop-ups—on WoW Forever (interface 16001).

## Hook cost and rule speed in the game

- **Status**: Step A (`MissedThat/Store.lua`, issue #7), Step B (`MissedThat/Capture.lua`, `MissedThat/Sender.lua`, `MissedThat/Sources/`, issue #9), and Step D (`MissedThat/Window.lua`, `MissedThat/Minimap.lua`, issue #11) are **tested in the simulator**, **not tested in the game**. The earlier prototype (`prototypes/capture-probe`, not the Step B code) was timed briefly in the open world on WoW Forever 1.60.1 build 71619; Classic Era, dungeons, long busy chat, and view-time rule speed are **not tested in the game**.
- **What we know**: In the 2-minute open-world prototype run on WoW Forever 1.60.1 build 71619, reading the stack and finding the sender took about 22 microseconds, and skipping player chat took 0.1 microseconds. In the Lua 5.1 load test (`prototypes/capture-probe`, issue #1, without the game's `debugstack`), naming the sender took 11 microseconds with a 5-line stack and 77 microseconds with a 45-line stack, and an entry used about 450 bytes of memory and 160 bytes saved (about 0.8 MB saved for 5,000 entries). In Lua 5.1 on a test machine (not in the game) with 5,000 entries in `MissedThat/Store.lua` (issue #7), adding a notice took up to 0.04 ms, listing took 4 ms, first search took 17 ms, later searches took 2 ms, and loading took 18 ms. Applying player rules when shown is **decided** (approved with the issue #5 mockup).
- **Why it still matters**: Long busy chat, combat, dungeons, Classic Era, Step B's own code, and filtering and sorting 5,000 entries with view-time rules have not been measured in the game yet.
- **How to answer**: Measure Step B's hook and `debugstack` cost during long busy chat, combat, and dungeons, and measure view-time rule speed against 5,000 stored entries in the game on both clients.

## Whether hooks spread taint to protected actions

- **Status**: Step B code (issue #9) is **not tested in the game**. The earlier prototype (`prototypes/capture-probe`, not the Step B code) had a 2-minute open-world check on WoW Forever 1.60.1 build 71619: 5 hooked functions stayed secure, 0 errors, 0 blocked actions, and the owner used action bars, bags, and the map during a fight with everything opening normally. Classic Era, dungeons, and longer play are **not tested in the game**.
- **Why it still matters**: Hooking shared frames or global functions can taint protected game actions (such as combat or secure frames). A short open-world prototype run does not rule out taint in the Step B code, in dungeons, on Classic Era, or during longer sessions.
- **How to answer**: Test all Step B hooks in combat, in dungeons, with secure UI panels open, and with taint logging enabled on both clients before any release.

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

- **Status**: integration is **decided** for version 1 (2026-12-26), but the bus (`NullStatBonus/wow-libthatthat#110`) is **not in a LibThatThat release yet** (**not tested in the game**).
- **Why it matters**: Until the bus ships in a LibThatThat release, MissedThat can only test against a development copy. On the development branch, `category` is planned (using the same IDs as MissedThat), and `ObserveNotices` replays up to 100 stored events immediately when a listener registers, so the store must be ready first. Each addon still chooses its own `type` names, so they do not match MissedThat's **decided** types (`event`, `question`, `error`, `status`, `update`, `reply`).
- **How to answer**: Decide how unrecognized LTT `type` names map to MissedThat types (or fall back), test against a development copy of LibThatThat, and re-verify once #110 ships in a release.

## Display settings mockup and LibThatThat configuration call (issue #6, `NullStatBonus/wow-libthatthat#135`)

- **Status**: **proposed**, **not tested in the game** (organizing LibThatThat notices on screen by category is **decided**, 2026-12-26).
- **Why it matters**: The display settings UI needs its own mockup and owner approval, the full category display structure must ship in the first LibThatThat bus release, and MissedThat is **proposed** to use a supported LibThatThat call rather than writing LibThatThat's saved tables.
- **How to answer**: Finalize the supported LibThatThat call in `NullStatBonus/wow-libthatthat#135`, build and review the issue #6 mockup with the owner, and test once the LibThatThat bus is released.

## History window and minimap button in the game

- **Status**: **tested in the simulator** on both clients (Step D, issue #11, using embedded LibThatThat v1.0.20); **not tested in the game**.
- **Why it matters**: Window layout, resizing, minimap button dragging, saved position after `/reload`, and marking notices as read on close or logout have only run in the simulator so far.
- **How to answer**: Open and use the history window and settings view in the game on WoW Forever (16001) and Classic Era (11509), test dragging the minimap button and resizing the window, and check that position, rules, and read state survive `/reload` and logout.

## Which insights are useful in daily play

- **Status**: **proposed**, **not tested in the game** (daily counts and SellThat summaries are **decided** for later, not version 1).
- **Why it matters**: Unproven summaries can add noise instead of reducing guesswork.
- **How to answer**: Use the working history and catch-up view during real play sessions and note which summaries actually prompt action and which ones get ignored.

## CurseForge name availability

- **Status**: **not tested**.
- **Why it matters**: No GitHub repository or addon named MissedThat was found on 2026-12-26, but the CurseForge page check was blocked.
- **How to answer**: Check CurseForge directly in a browser before publishing there to confirm the name is free.
