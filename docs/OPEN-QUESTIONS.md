# Open questions

Status: in progress. Step A (issue #7) exists in `MissedThat/` (`Store.lua` and `Main.lua`), **tested in the simulator** on both clients, **not tested in the game**. Each section marks what is **decided**, **proposed**, **tested in the simulator**, or **not tested in the game**.

## Sender detection accuracy and real stack format

- **Status**: **tested in the simulator** (`prototypes/capture-probe`, issue #1, 29 tests across both clients); **not tested in the game**.
- **What we know**: In the simulator, sender detection reads the call stack, skips library files (because a shared library lives in the folder of whichever addon loaded it), and returns `unknown` when unsure.
- **Why it still matters**: Shared message areas reach 230 of 268 surveyed addons (issue #3). The real in-game stack format, stack length limits, and accuracy with live addons are not yet confirmed.
- **How to answer**: Run the capture probe in the game on WoW Forever (16001) and Classic Era (11509) with common addons and compare detected senders against actual sources.

## What WoW Forever protects and how it behaves through LibSink and pop-ups

- **Status**: **not tested in the game**.
- **Why it matters**: WoW Forever inherits Retail's protected values ("secret values"). Sources describe chat protection in instances, encounters, and PvP matches, but open-world limits and protected text passing through LibSink and pop-ups are not confirmed. MissedThat must skip protected values without errors (**decided**).
- **How to answer**: Test protected-value checks in the open world, instances, encounters, and PvP—including text sent through LibSink and pop-ups—on WoW Forever (interface 16001).

## Hook cost and rule speed in the game

- **Status**: **tested in the simulator** (Lua 5.1 without the game's `debugstack`); **not tested in the game**.
- **What we know**: In the Lua 5.1 load test (`prototypes/capture-probe`, issue #1), naming the sender took 11 microseconds with a 5-line stack and 77 microseconds with a 45-line stack, and an entry used about 450 bytes of memory and 160 bytes saved (about 0.8 MB saved for 5,000 entries). In Lua 5.1 on a test machine (not in the game) with 5,000 entries in `MissedThat/Store.lua` (issue #7), adding a notice took up to 0.04 ms, listing took 4 ms, first search took 17 ms, later searches took 2 ms, and loading took 18 ms. Applying player rules when shown is **decided** (approved with the issue #5 mockup).
- **Why it still matters**: The test-machine timing did not include the game's own `debugstack` call, live frame traffic, or in-game UI rendering. High CPU cost in busy chat, combat, instances, or filtering and sorting 5,000 entries could still cause frame drops.
- **How to answer**: Measure real hook and `debugstack` cost during busy chat, combat, and instances, and measure view-time rule speed against 5,000 stored entries in the game on both clients.

## Whether hooks spread taint to protected actions

- **Status**: **not tested in the game**.
- **Why it matters**: Hooking shared frames or global functions can taint protected game actions (such as combat or secure frames). Taint breaks gameplay and must be ruled out before release.
- **How to answer**: Test all hooks in combat, with secure UI panels open, and with taint logging enabled on both clients before any release.

## Late-loading libraries in the game

- **Status**: **tested in the simulator** (`prototypes/capture-probe`, issue #1); **not tested in the game**.
- **What we know**: In the simulator, libraries that load late are handled by scanning again when an addon loads.
- **Why it still matters**: Load-on-demand addons and late embeds need confirmation under real client load order on both clients.
- **How to answer**: Test load-on-demand addons that embed AceConsole, LibSink, or LibToast in the game on both clients.

## LibThatThat shared-notice bus release and type mapping

- **Status**: integration is **decided** for version 1 (2026-12-26), but the bus (`NullStatBonus/wow-libthatthat#110`) is **not in a LibThatThat release yet** (**not tested in the game**).
- **Why it matters**: Until the bus ships in a LibThatThat release, MissedThat can only test against a development copy. On the development branch, `category` is planned (using the same IDs as MissedThat), and `ObserveNotices` replays up to 100 stored events immediately when a listener registers, so the store must be ready first. Each addon still chooses its own `type` names, so they do not match MissedThat's **decided** types (`event`, `question`, `error`, `status`, `update`, `reply`).
- **How to answer**: Decide how unrecognized LTT `type` names map to MissedThat types (or fall back), test against a development copy of LibThatThat, and re-verify once #110 ships in a release.

## Display settings mockup and LibThatThat configuration call (issue #6, `NullStatBonus/wow-libthatthat#135`)

- **Status**: **proposed**, **not tested in the game** (organizing LibThatThat notices on screen by category is **decided**, 2026-12-26).
- **Why it matters**: The display settings UI needs its own mockup and owner approval, the full category display structure must ship in the first LibThatThat bus release, and MissedThat is **proposed** to use a supported LibThatThat call rather than writing LibThatThat's saved tables.
- **How to answer**: Finalize the supported LibThatThat call in `NullStatBonus/wow-libthatthat#135`, build and review the issue #6 mockup with the owner, and test once the LibThatThat bus is released.

## Which insights are useful in daily play

- **Status**: **proposed**, **not tested in the game** (daily counts and SellThat summaries are **decided** for later, not version 1).
- **Why it matters**: Unproven summaries can add noise instead of reducing guesswork.
- **How to answer**: Use the working history and catch-up view during real play sessions and note which summaries actually prompt action and which ones get ignored.

## CurseForge name availability

- **Status**: **not tested**.
- **Why it matters**: No GitHub repository or addon named MissedThat was found on 2026-12-26, but the CurseForge page check was blocked.
- **How to answer**: Check CurseForge directly in a browser before publishing there to confirm the name is free.
