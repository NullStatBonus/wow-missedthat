# MissedThat

MissedThat is a World of Warcraft addon in progress for WoW Forever (interface 16001) and Classic Era (interface 11509).

Promise: see what you missed, and what to do about it, with less guesswork.

## Status

In progress, not released. Tested in the simulator on both clients.

- Seen in the game: capture, sender names, history kept after a reload, and the history window opening and keeping its place.
- Not yet proven in the game: the window in a fight, search, filters, rules and undo, the minimap button, settings, themes, whispers staying out, what is shown first, the game-error filter, and LibThatThat shared notices.
- `plans/missedthat.yaml` (12 short steps for both clients, passed in the simulator only, not yet run in the game) covers most of those checks.
- Dungeons, long busy chat, and protected text through LibSink and pop-ups are not tested in the game (see [docs/RESEARCH.md](docs/RESEARCH.md)).

## What it does

MissedThat keeps a local history of notices from other addons. In the history window you can:

- See an unread count and a "since you last looked" summary for what is shown in front.
- View notices by time (with login and routine lines folded out of the way) or by addon.
- Search and filter by addon, type, urgency, and category (search and filters show everything unfolded).
- Open details for any notice and set rules ("Show this": Automatic, Always, or Never; group repeats; urgency; category) for the whole addon or only lines like it, with one undo.
- Use "Show hidden" to inspect hidden command replies, muted notices, and notices hidden by your rules.
- Open the separate settings window from the gear in the history window, a right-click on the minimap button, `/missedthat settings <page>`, or the game's own AddOns settings.

The settings window is built with LibThatThat's `NewSettingsWindow`, with the same frame, page order, and themes as the sibling addons (SellThat, KeepThat, Attune Endgame). It has three groups: Setup (Home, Sources), Display (Appearance), and Addon (Advanced, About with a CLI tab). There is no Profiles page, because MissedThat has no profiles: settings and rules are for all characters. Under Sources, the switch for LibThatThat notices is listed whenever the loaded library has shared notices (including the embedded candidate). Under Display, the theme is saved for all characters as `MissedThatDB.theme` (black by default) and used by every MissedThat window.

Closing the history window, or logging out while it is open, marks everything as read. Window place and size (`window`), the minimap button (`minimapAngle`, `noMinimap`), the folding switch (`noFold`), the theme (`theme`), and account-wide familiarity numbers (saved as numbers, never as text) are saved for all characters in `MissedThatDB`.

MissedThat includes an unpublished LibThatThat release candidate for 1.0.21 (minor 21, commit `1d7d662`) for its windows, so you do not need to install LibThatThat separately. It must be replaced by the published 1.0.21 before MissedThat is released. This candidate has shared notices ([wow-libthatthat issue #110](https://github.com/NullStatBonus/wow-libthatthat/issues/110)), so the listener in `MissedThat/Sources/LibThatThat.lua` works with it and its switch is listed under Settings > Sources (tested in the simulator on both clients in `tests/test_shared_notices.lua`, not tested in the game; no released LibThatThat has shared notices yet). The first version does not include per-addon code and does not show notices twice.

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
