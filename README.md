# MissedThat

MissedThat is a planned World of Warcraft addon for WoW Forever (interface 16001) and Classic Era (interface 11509).

Promise: see what you missed, and what to do about it, with less guesswork.

## Status

In progress. Step A (issue #7, `MissedThat/Store.lua` and `MissedThat/Main.lua`) exists and is tested on both simulated clients, not tested in the game.

## What it will do

MissedThat will keep a local history of notices from other addons and from the game. You will be able to search that history, filter it, and set rules per sender to mute it, show it as a toast, change its urgency, or group repeats. It will also show short summaries, such as what happened since you last looked and items that still need action.

MissedThat is optional. It does not require LibThatThat (LTT), except to receive LTT notices through [wow-libthatthat issue #110](https://github.com/NullStatBonus/wow-libthatthat/issues/110). The first version will not include per-addon code and will not show notices twice.

## Privacy

- All history stays on your computer. Nothing leaves your machine.
- Whispers are off by default.
- MissedThat skips values the game marks as protected ("secret values"). It never compares, searches, or saves them.

## Documentation

- [docs/SPEC.md](docs/SPEC.md): product scope, decided behavior, proposed designs, build steps, and acceptance criteria.
- [docs/RESEARCH.md](docs/RESEARCH.md): library notes, client findings, and limits checked on 2026-12-26.
- [docs/OPEN-QUESTIONS.md](docs/OPEN-QUESTIONS.md): open questions to answer before and during implementation.
- [AGENTS.md](AGENTS.md): rules for contributors and coding agents.

## License

MIT.
