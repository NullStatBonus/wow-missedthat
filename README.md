# MissedThat

MissedThat is a planned World of Warcraft addon for WoW Forever (interface 16001) and Classic Era (interface 11509).

Promise: see what you missed, and what to do about it, with less guesswork.

## Status

In progress. Step A (issue #7: `MissedThat/Store.lua` and `MissedThat/Main.lua`) and Step B (issue #9: `MissedThat/Sender.lua`, `MissedThat/Capture.lua`, and `MissedThat/Sources/`) exist and are tested on both simulated clients (Step B with the real libraries), not tested in the game. Step B records from chat, error text, raid warnings, pop-ups, AceConsole, LibSink (at `Pour`, and also as an output named `MissedThat`), and LibToast, with per-source switches saved in `MissedThatDB.off[method]` (no settings page yet). An earlier capture prototype (not the Step B code) ran for about 2 minutes in the open world on WoW Forever 1.60.1 build 71619; Classic Era, dungeons, long busy chat, and protected text through LibSink and pop-ups are still not tested in the game (see [docs/RESEARCH.md](docs/RESEARCH.md)).

## What it will do

MissedThat will keep a local history of notices from other addons. You will be able to search that history, filter it, and set rules to hide notices, change urgency, set a category, or group repeats. It will also show short summaries, such as what happened since you last looked and items that still need action.

MissedThat is optional. It does not require LibThatThat (LTT), except to receive LTT notices through [wow-libthatthat issue #110](https://github.com/NullStatBonus/wow-libthatthat/issues/110). The first version will not include per-addon code and will not show notices twice.

## Privacy

- All history stays on your computer. Nothing leaves your machine.
- Player chat and whispers are never saved.
- No text of a notice is compared or searched until the next frame, when it is known that no player chat came in the same frame.
- MissedThat skips values the game marks as protected ("secret values"). It never compares, searches, or saves them.

## Documentation

- [docs/SPEC.md](docs/SPEC.md): product scope, decided behavior, proposed designs, build steps, and acceptance criteria.
- [docs/RESEARCH.md](docs/RESEARCH.md): library notes, client findings, and limits checked on 2026-12-26.
- [docs/OPEN-QUESTIONS.md](docs/OPEN-QUESTIONS.md): open questions to answer before and during implementation.
- [AGENTS.md](AGENTS.md): rules for contributors and coding agents.

## License

MIT.
