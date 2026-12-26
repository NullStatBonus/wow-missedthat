# Open questions

Status: planning only. No addon code exists yet. None of the questions below have been tested.

## Sender detection accuracy

- **Why it matters**: Shared message areas (chat frames, error text, raid warnings, pop-ups) account for most addon notices. If stack inspection guesses the wrong addon or misses the sender often, grouping and per-sender rules lose value.
- **How to answer**: Build a small prototype hook on `AddMessage` and related calls in Step C, test it against common addons on both clients, and measure how often the detected sender matches the actual source addon.

## What WoW Forever protects outside instances

- **Why it matters**: WoW Forever inherits Retail's protected values ("secret values"). Sources describe chat protection in instances, encounters, and PvP matches, but open-world limits are not confirmed. MissedThat must skip protected values without errors.
- **How to answer**: Test protected-value checks in the open world, instances, encounters, and PvP on WoW Forever (interface 16001) before relying on any chat or event field.

## Hook cost in busy chat and memory per entry

- **Why it matters**: Hooking chat frames runs on every line printed. High CPU cost in busy channels can cause frame drops, and large entries can bloat SavedVariables and slow `/reload`.
- **How to answer**: Measure CPU time per call during heavy chat traffic and measure SavedVariables size per stored entry on both clients.

## Size cap and 90-day daily count window

- **Why it matters**: Full history is kept for 7 days per character with a size cap, plus daily counts for 90 days. Too low a cap drops useful history; too high a cap slows saves and loads.
- **How to answer**: Use the measured memory per entry and typical daily message counts from real play to pick a cap value and check whether 90 days of daily counts stays small.

## Whether hooks spread taint to protected actions

- **Why it matters**: Hooking shared frames or global functions can taint protected game actions (such as combat or secure frames). Taint breaks gameplay and must be ruled out before release.
- **How to answer**: Test all hooks in combat, with secure UI panels open, and with taint logging enabled on both clients before any release.

## Load order when a library loads after MissedThat

- **Why it matters**: Addons can embed LibToast-1.0, LibSink-2.0, or AceConsole-3.0 and load on demand or after MissedThat. If MissedThat only hooks at load time, it will miss those libraries or newly embedded addons.
- **How to answer**: Test load-on-demand addons and late library registration on both clients, and verify how `ADDON_LOADED` or LibStub checks catch late embeds.

## Which game events are reliable on each client

- **Why it matters**: Starting game events are mail, auctions, loot, skill gains, and deaths. Some lines or events are known to be unreliable (for example, the "auction sold" chat line on Classic), and WoW Forever and Classic Era can differ.
- **How to answer**: Verify each event on both WoW Forever (16001) and Classic Era (11509) with offline tests first, then in-game checks.

## Which insights are useful in daily play

- **Why it matters**: The first insights are catch-up since last look, grouped repeats, and items that still need action. Unproven assumptions can add noise instead of reducing guesswork.
- **How to answer**: Use the working history and catch-up view during real play sessions and note which summaries actually prompt action and which ones get ignored.

## CurseForge name availability

- **Why it matters**: No GitHub repository or addon named MissedThat was found on 2026-12-26, but the CurseForge page check was blocked.
- **How to answer**: Check CurseForge directly in a browser before publishing there to confirm the name is free.
