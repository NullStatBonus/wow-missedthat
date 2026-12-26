# Research notes

Checked on 2026-12-26. Step A (issue #7: `Store.lua` and `Main.lua`) and Step B (issue #9: `Sender.lua`, `Capture.lua`, and `Sources/`) now exist in `MissedThat/`, **tested in the simulator** on both clients (Step B with the real libraries), **not tested in the game**. The earlier capture prototype (`prototypes/capture-probe`, not the Step B code) ran briefly in the game on WoW Forever (see below). Statements below are marked **decided**, **proposed**, **tested in the simulator**, or **not tested in the game**.

## Addon survey (issue #3, `research/addon-survey-2026-12-26`)

268 addons were inspected. The shared capture methods reach 230 of them.

| Capture method | Addons reached |
| --- | --- |
| Chat | 223 |
| Pop-ups | 109 |
| AceConsole | 54 |
| Error text | 48 |
| Raid warnings | 12 |
| LibSink | 4 |
| LibToast | 0 |

Conclusion: shared message areas reach most addons, while LibSink and LibToast alone cover very few.

## Capture prototype results (issue #1, `prototypes/capture-probe`)

- **Simulator tests** (**tested in the simulator**, **not tested in the game**): 29 focused simulator tests passed across both clients (WoW Forever 16001 and Classic Era 11509).
- **In-game prototype test on WoW Forever (not the Step B addon code)**:
  - Ran on WoW Forever 1.60.1 build 71619 for about 2 minutes in the open world.
  - 11 of 11 self-test kinds right.
  - 5 hooked functions stayed secure, 0 errors, 0 blocked actions.
  - The owner used action bars, bags, and the map during a fight and everything opened normally.
  - 21 of 23 real addon notices named from 11 addons.
  - About 22 microseconds to read the stack and find the sender; 0.1 microseconds to skip player chat.
- **Sender detection**: reads the call stack and skips library files, because a shared library lives in the folder of whichever addon loaded it. When unsure, it says `unknown`.
- **Late-loading libraries** (**tested in the simulator**, **not tested in the game**): handled by scanning again when an addon loads.
- **Load test on Lua 5.1, without the game's own `debugstack` call** (**tested in the simulator**, **not tested in the game**):
  - Naming the sender takes 11 microseconds with a 5-line stack and 77 microseconds with a 45-line stack.
  - An entry uses about 450 bytes of memory and 160 bytes saved.
  - 5,000 entries use about 0.8 MB saved, load in 13 ms, and search in 9 ms.
- **Still needs testing in the game** (**not tested in the game**):
  - The Step B addon code itself (`MissedThat/Sender.lua`, `MissedThat/Capture.lua`, `MissedThat/Sources/`, issue #9), which is **tested in the simulator** on both clients with the real libraries.
  - Classic Era (interface 11509).
  - Dungeons and long busy chat.
  - Protected text through LibSink and pop-ups.
  - Command reply detection in the game.
- **Known privacy gap**: an addon that repeats a whisper later in its own words cannot be recognized.

## History window mockup (issue #5, `prototypes/history-window`)

The owner approved the history window mockup prototype on 2026-12-26 (**decided**, **not tested in the game**).

## Earlier small sample in one public pack

Source: [github.com/luhao007/WoW-Classic-Addons](https://github.com/luhao007/WoW-Classic-Addons), last commit 2025-11-22. The pack holds about 120 addon folders and includes Retail addons.

Folders whose Lua files name each library:

| Library | Addon folders |
| --- | --- |
| LibToast-1.0 | 0 |
| LibSink-2.0 | 2 |
| AceConsole-3.0 | 11 |
| AceEvent-3.0 | 11 |
| LibDataBroker-1.1 | 25 |
| LibNotify-1.0 | 0 |

Folders that use shared output calls:

| Call | Addon folders |
| --- | --- |
| `print(` | 53 |
| `DEFAULT_CHAT_FRAME:AddMessage` | 18 |
| `StaticPopup_Show` | 32 |
| `UIErrorsFrame:AddMessage` | 9 |
| `RaidNotice_AddMessage` | 3 |

Limit: this was an earlier text-search sample, later followed by the 268-addon survey above.

## Library behavior

### LibThatThat shared-notice bus (`NullStatBonus/wow-libthatthat#110`)

- Moved into version 1 on 2026-12-26 (**decided**).
- The bus is not in a LibThatThat release yet. Until it ships, it can only be tested against a development copy (**not tested in the game**).
- On the unreleased development branch, the listener receives `callback(result, record)` with fields `id`, `sequence`, `source`, `sourceTitle`, `type`, `key`, `title`, `detail`, `image`, `urgency`, `requested`, `at`, `count`, and `result`; `category` is planned. No sender detection is needed. A new listener receives up to 100 stored events during the `ObserveNotices` call.
- Gap: `category` is planned but not yet in a release, and each addon chooses its own `type` names, which do not match MissedThat's decided types.

### LibToast-1.0

Source: [github.com/Torhal/LibToast-1.0](https://github.com/Torhal/LibToast-1.0), commit `ea3b33e`. Last in priority for version 1 (**decided**).

- Shared tables `active_toasts`, `queued_toasts`, `templates`, and `embeds` sit on the library object.
- Each active toast holds `title`, `text`, and `addonName`.
- The library copies `Spawn` onto embedding addons as `SpawnToast`, so a hook must cover both the library and entries in `embeds`.
- License limit: marked All Rights Reserved. Read for behavior only; never copy code.

### LibSink-2.0

- `Pour` finds its target in the public table `sink.handlers` at call time.
- `RegisterSink` adds an output that a player can choose.
- Step B (issue #9) records LibSink at its `Pour` function, whatever output the player chose, without changing what it shows, and registers an output named `MissedThat` (**tested in the simulator** on both clients with the real library, **not tested in the game**).
- Do not use `SetSinkOverride`, because it replaces every addon's choice.
- Protected text passing through LibSink is **not tested in the game**.

### AceConsole-3.0

- `Print` normally starts the line with the addon's own name in color, then calls `AddMessage` on the chat frame.

## Shared message areas and sender detection

- A hook on the chat frame's `AddMessage` can inspect the call stack for an `Interface/AddOns/<folder>` path and skip library files. Step B (issue #9) implements this in `MissedThat/Sender.lua`, `MissedThat/Capture.lua`, and `MissedThat/Sources/` (**tested in the simulator** on both clients with the real libraries, **not tested in the game**).
- In Step B (**tested in the simulator**, **not tested in the game**):
  - One line shown in two chat windows in the same frame is one notice.
  - No text of a notice is compared or searched until the next frame, when it is known that no player chat came in the same frame.
  - The display name comes from the addon list; an addon object's own name is used only when the folder is unknown.
  - Text from chat, AceConsole, or LibSink that a typed command prints while it runs is saved as type `reply`; text that comes later, such as after a server answer, is not recognized as a reply; pop-ups stay `question`.
  - Each source has its own switch, saved as `MissedThatDB.off[method]` for all characters (no settings page yet).
- Earlier prototype check (not the Step B code): ran on WoW Forever 1.60.1 build 71619 for about 2 minutes in the open world and named 21 of 23 real addon notices from 11 addons (about 22 microseconds to read the stack and find the sender, 0.1 microseconds to skip player chat).
- Limit: the Step B code itself, Classic Era, dungeons, and long busy chat are **not tested in the game**.

### Classic Era, from Blizzard's interface source

Status: **documented elsewhere, not measured in the game**.

- Raid warnings use the global `RaidNotice_AddMessage` in `Blizzard_FrameXMLUtil/Classic/RaidWarning.lua`.
- Game errors reach `UIErrorsFrame` through `SYSMSG`, `UI_INFO_MESSAGE`, and `UI_ERROR_MESSAGE` in `Blizzard_UIErrorsFrame/Classic/UIErrorsFrame.lua`.
- Pop-ups go through the global `StaticPopup_Show(which, text_arg1, text_arg2, data, ...)` in `Blizzard_StaticPopup/StaticPopup.lua`.
- MissedThat's hooks use these same entry points.

## Protected values on WoW Forever

- WoW Forever inherits Retail's protected values ("secret values").
- Sources describe chat as protected in instances, encounters, and PvP matches.
- Limit: what WoW Forever protects in the open world, and how protected text behaves through LibSink and pop-ups, are **not tested in the game**.

## Boss mods and other public hooks (later, not version 1 — decided)

- DBM (`DBM:RegisterCallback`, `"DBM_Announce"`) and BigWigs (`BigWigsLoader.RegisterMessage`) let other addons listen. Both handle protected values in their own code.
- Other public hooks noted for later versions (**decided** not in version 1):
  - `Questie.API.RegisterForQuestUpdates`
  - SilverDragon announcements, which also use LibSink
  - `Auctionator.API.v1.RegisterForDBUpdate`
  - Gargul has internal award events, which are not a promised API.

## Auction sale detection on Classic (later, not version 1 — decided)

- The game's "auction sold" chat line is reported as unreliable on Classic. Mail is the safer proof of a sale.

## Existing addons and demand

CurseForge download counts seen on 2026-12-26 across all game versions:

| Addon | Downloads |
| --- | --- |
| Toaster | 32,850 |
| LS: Toasts | 1,311,148 |
| AddOnQuietLogin | 1,208 |
| Clean Start | 443 |

- Closest product: BazNotificationCenter, listed for Retail. A search result showed about 49.9K downloads, and its CurseForge page returned "not found" on 2026-12-26.
- Demand: forum searches found no players asking for this product. Demand is unproven.

## Project name check

- Checked on 2026-12-26: no addon or GitHub repository named MissedThat was found.
- Limit: the CurseForge page check was blocked, so confirm the name on CurseForge before publishing there (**not tested**).
