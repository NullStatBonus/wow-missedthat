# MissedThat

![MissedThat icon](docs/images/missedthat-icon.png)

MissedThat is a World of Warcraft addon in progress for WoW Forever (interface 16001) and Classic Era (interface 11509).

Promise: see what you missed, and what to do about it, with less guesswork.

## Status

In progress, not released. Tested in the simulator on both clients.

- Seen in the game on Classic Era 1.15.9 and WoW Forever 1.60.1 (71619) (2026-12-26): `plans/missedthat.yaml` passed 11 of 12 steps on both clients (reload, open from minimap, what is shown first, search and filter, hide and undo, settings, theme, window in a fight, and a whisper staying out). The last step (errors) could not be judged on either client because CheckThat's list of blocked actions was full of older entries; its error and blocked lists do not mention MissedThat. The plan was changed after both runs so that a full list no longer blocks that step; the changed step has not run in the game yet.
- Seen in the game on both clients (2026-12-26): capture, sender names, the history window keeping its place, and LibThatThat shared notices from LibThatThat's own test addon (event notices with their urgency and with the results shown and cancelled).
- Tested in the simulator only: sorting notices into drawers (Alerts, Errors, Replies, Chatter, and Guesses; "Where it goes"; "While I was busy"), toasts for captured lines (`MissedThat/Toasts.lua`, `tests/test_toasts.lua`, on both clients), second click closing filter and rule menus, smaller sender icon or letter on lines in an opened group, exact local date and time in details (last five repeats), hovering an age for the exact time, 30-second age refresh, and the "On screen" settings page (with the embedded LibThatThat candidate on both clients).
- Not yet proven in the game: sorting notices into drawers, toasts for captured lines, the game-error filter, muted, waiting, and skipped results or normal-addon notices from LibThatThat, and the "On screen" settings page.
- Dungeons, long busy chat, and protected text through LibSink and pop-ups are not tested in the game (see [docs/RESEARCH.md](docs/RESEARCH.md)).

## What it does

MissedThat keeps a local history of notices from other addons. In the history window you can:

- See an unread count and a "since you last looked" summary for Alerts (only Alerts count as new).
- View notices sorted into drawers — **Alerts**, **Errors**, **Replies**, and **Chatter** — plus a **Guesses** list across them, by time or by addon.
- Search and filter across all drawers by addon, type, urgency, category, or **"While I was busy"** (notices that arrived during a fight or while away).
- See why each notice is in its drawer, move lines like it with one undo, or open details to set rules (**"Where it goes"**: Automatic, Alerts, Errors, Replies, Chatter, or Hide; **"Also show it as a toast"**: Automatic, Yes, or No; group repeats; urgency; category) for the whole addon or only lines like it.
- Get toasts for captured lines: an addon that uses a notice library decides itself what is worth a toast, and the rubric is the fallback for all others (LibThatThat notices are never judged or shown twice and the rubric leaves chat lines from addons registered with shared notices alone; LibSink-2.0 lines with the `ChatFrame` output carry the `notice` clue, go to Alerts, and are a clear reason for a toast, while any other output — on screen, `None`, `MissedThat`, or the default — gets no automatic toast; LibToast-1.0 is already on screen and never repeated; and once an addon is seen using LibSink or LibToast in this session, the rubric leaves its other lines alone). For all other addons, the rubric picks clear Alerts reasons (mostly with a game event — one line of the kind is enough for loot, money, quests, skills, and world, while at least two are needed for combat, group, and supplies because those events come so often that one can be a coincidence — the `notice` clue, first time at login without showing automatically when it comes again later, moved to Alerts by you, or sent as urgent; guesses, a link alone, sums of money, replies, errors, routine login lines, and on-screen sources stay quiet), with a 5-minute pause per addon and reason (including `notice`) starting only after an automatic toast is accepted by LibThatThat (not after a toast you chose), and only lines sent as urgent skip the pause (not lines whose urgency you raised). Your choice always wins over all of this, has no pause, and has one undo: clicking Toast in a row (when the list is at least 420 wide) saves an explicit Yes or No, while Automatic is chosen in the details. Lines of one addon within half a second become one toast (an automatic line does not replace one you chose in the same burst), combat lines wait unless urgent, and at a login only lines chosen themselves, first at login, or urgent ones show.
- Use "Show hidden" to inspect muted notices and notices hidden by your rules (command replies are in Replies, no longer hidden).
- Open the separate settings window from the gear in the history window, a right-click on the minimap button, `/mst settings` or `/mst settings <page>` (or `/missedthat settings` / `/missedthat settings <page>`), or the game's own AddOns settings. The short slash command `/mst` does the same as `/missedthat`, and the CLI tab in settings lists `/mst` first and `/missedthat` as "The same as /mst."

The settings window is built with LibThatThat's `NewSettingsWindow`, with the same frame, page order, and themes as the sibling addons (SellThat, KeepThat, Attune Endgame). Its pages in order are Home, Sources, On screen, Appearance, Advanced, and About, in three groups: Setup (Home, Sources), Display (On screen, Appearance), and Addon (Advanced, About with a CLI tab). There is no Profiles page, because MissedThat has no profiles: settings and rules are for all characters. Under Sources, the switch for LibThatThat notices is listed whenever the loaded library has shared notices (including the embedded candidate). Under Display, **On screen** (`/missedthat settings screen`) configures where and how LibThatThat shared notices show: Size (with Move on screen, Show a sample, and Reset position), Lines from chat ("Show lines from chat as toasts", "Choose toasts for me", and "See what I chose" to view chosen lines in the history), Quick layouts (One group, Combat in the center, and Quiet corner, with Undo the quick layout; these change only groups, keep mutes, urgency limits, and the main group's position, and bring detached addons back to the main group), By category (with a count of separate and muted ones; each closed row has a toast group list and an On screen switch, and opening it shows Size and Background when it has its own group—both following the main ones until changed, with Reset—along with Urgency limit and Move on screen), Stack (Most notices at once, Stack direction, Background), and By addon (pick an addon to mute it or give it another category, plus "More choices for each addon" when LibThatThat offers `OpenSettings`). Giving a category a group shows a temporary sample there, Show a sample shows one in each group, samples and toasts from chat are sent through a temporary source so neither is saved again, and MissedThat is not listed as an addon that sends. Move on screen moves one group at a time. With no addon sending shared notices, the page says so and the choices can still be made. With settings from a newer library, the page shows them without changing them. MissedThat calls `NoticeSettings("MissedThat")` once after its data loads and never writes the library's saved tables itself. Under Appearance, the theme is saved for all characters as `MissedThatDB.theme` (black by default) and used by every MissedThat window.

Closing the history window, or logging out while it is open, marks everything as read. Window place and size (`window`), the minimap button (`minimapAngle`, `noMinimap`), the toast switches (`noToasts`, `noAutoToasts`), rule choices (including `toast`), the theme (`theme`), account-wide familiarity and clue counts (`known` with per-kind `seen` tables, saved as numbers, never as text), and per-clue right and wrong counts including choices against the toast rubric as `toast.<reason>.wrong` (`judged`, on this computer only) are saved for all characters in `MissedThatDB`.

MissedThat includes an unpublished LibThatThat release candidate for 1.0.21 (minor 21, commit `348ac2b`) for its windows, so you do not need to install LibThatThat separately. It must be replaced by the published 1.0.21 before MissedThat is released. This candidate has shared notices ([wow-libthatthat issue #110](https://github.com/NullStatBonus/wow-libthatthat/issues/110)), so the listener in `MissedThat/Sources/LibThatThat.lua` works with it and its switch is listed under Settings > Sources (tested in the simulator on both clients in `tests/test_shared_notices.lua`; event notices with urgency and shown or cancelled results from LibThatThat's test addon are seen in the game on both clients, while muted, waiting, and skipped results and notices from a normal addon are not yet seen in the game; no released LibThatThat has shared notices yet). The first version does not include per-addon code. An addon that uses a notice library decides itself what is worth a toast, the rubric is the fallback for all others (not offered for sources already on screen), and your choice always wins (tested in the simulator on both clients, not tested in the game).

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
