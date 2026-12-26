# MissedThat

MissedThat is a World of Warcraft addon in progress for WoW Forever (interface 16001) and Classic Era (interface 11509).

Promise: see what you missed, and what to do about it, with less guesswork.

## Status

In progress. Step A (issue #7: `MissedThat/Store.lua` and `MissedThat/Main.lua`), Step B (issue #9: `MissedThat/Sender.lua`, `MissedThat/Capture.lua`, and `MissedThat/Sources/`), Step C (issue #4: `MissedThat/Sources/LibThatThat.lua`), Step D (issue #11: `MissedThat/Window.lua`, `MissedThat/Minimap.lua`, and `MissedThat/Settings.lua`), and `MissedThat/Interest.lua` exist. Step A, Step B, `Window.lua`, `Minimap.lua`, and `Interest.lua` are **tested in the simulator** on both clients (Step B with the real libraries) and ran in the game on 2026-12-26 on WoW Forever 1.60.1 (71619) and Classic Era 1.15.9 (71313). `Settings.lua` is **tested in the simulator** on both clients and **not tested in the game**. Step C is **tested in the simulator** on both clients with a stand-in, and once with the development copy of LibThatThat (branch `feat/shared-notices`, commit `5feb0f9`). It is **not tested in the game**.

- Seen in the game: capture, sender names (for example SellThat, KeepThat, Zygor), saving across a reload, and the window opening and keeping its place.
- Not yet proven in the game: the window during a fight, search, filters, rules and undo, the minimap button, the settings window, whispers staying out, the filter for the game's own errors, what is shown first, and Step C.
- Step B records from chat, error text, raid warnings, pop-ups, AceConsole, LibSink (at `Pour`, and also as an output named `MissedThat`), and LibToast.
- Step C adds the LibThatThat shared-notice listener (`MissedThat/Sources/LibThatThat.lua`), with its own switch. It does nothing until the loaded LibThatThat has shared notices. No released LibThatThat has them yet, and the embedded v1.0.20 does not.
- Step D adds the history window, minimap button, and a separate settings window using the embedded LibThatThat v1.0.20. Open the history with the minimap button or `/missedthat`. Open settings with the gear in the history window, a right-click on the minimap button, `/missedthat settings` or `/missedthat settings <page>`, or from the game's own AddOns settings.
- An earlier capture prototype (not the Step B code) ran for about 2 minutes in the open world on WoW Forever 1.60.1 build 71619. Dungeons, long busy chat, and protected text through LibSink and pop-ups are still **not tested in the game** (see [docs/RESEARCH.md](docs/RESEARCH.md)).

## What it does

MissedThat keeps a local history of notices from other addons. In the history window you can:

- See an unread count and a "since you last looked" summary for what is shown in front.
- View notices by time (with login and routine lines folded out of the way) or by addon.
- Search and filter by addon, type, urgency, and category (search and filters show everything unfolded).
- Open details for any notice and set rules ("Show this": Automatic, Always, or Never; group repeats; urgency; category) for the whole addon or only lines like it, with one undo.
- Use "Show hidden" to inspect hidden command replies, muted notices, and notices hidden by your rules.
- Open the separate settings window from the gear in the history window, a right-click on the minimap button, `/missedthat settings <page>`, or the game's own AddOns settings.

The settings window is built with LibThatThat's `NewSettingsWindow`, with the same frame, page order, and themes as the sibling addons (SellThat, KeepThat, Attune Endgame). It has three groups: Setup (Home, Sources), Display (Appearance), and Addon (Advanced, About with a CLI tab). There is no Profiles page, because MissedThat has no profiles: settings and rules are for all characters. Under Sources, the switch for LibThatThat notices is listed only when the loaded library has shared notices. Under Display, the theme is saved for all characters as `MissedThatDB.theme` (black by default) and used by every MissedThat window.

Closing the history window, or logging out while it is open, marks everything as read. Window place and size (`window`), the minimap button (`minimapAngle`, `noMinimap`), the folding switch (`noFold`), the theme (`theme`), and account-wide familiarity numbers (saved as numbers, never as text) are saved for all characters in `MissedThatDB`.

MissedThat includes LibThatThat v1.0.20 for its windows, so you do not need to install LibThatThat separately. The listener for shared LibThatThat notices exists in `MissedThat/Sources/LibThatThat.lua` with its own switch, but it does nothing until a LibThatThat release ships shared notices ([wow-libthatthat issue #110](https://github.com/NullStatBonus/wow-libthatthat/issues/110)). The first version does not include per-addon code and does not show notices twice.

## Privacy

- All history stays on your computer. Nothing leaves your machine.
- Player chat and whispers are never saved.
- No text of a notice is compared or searched until the next frame, when it is known that no player chat came in the same frame.
- LibThatThat notices skip protected values, text with player links, and anything that arrives in the same frame as player chat or the frame after. Known limit: notices that LibThatThat stored before MissedThat started are only checked for player links, because the bus does not say in which frame they were sent.
- MissedThat skips values the game marks as protected ("secret values"). It never compares, searches, or saves them.

## Documentation

- [docs/SPEC.md](docs/SPEC.md): product scope, decided behavior, proposed designs, build steps, and acceptance criteria.
- [docs/RESEARCH.md](docs/RESEARCH.md): library notes, client findings, and limits checked on 2026-12-26.
- [docs/OPEN-QUESTIONS.md](docs/OPEN-QUESTIONS.md): open questions to answer before and during implementation.
- [THIRD_PARTY.md](THIRD_PARTY.md): third-party libraries included in the addon and libraries only watched or downloaded for tests.
- [AGENTS.md](AGENTS.md): rules for contributors and coding agents.

## License

MIT.
