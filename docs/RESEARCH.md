# Research notes

Checked on 2026-12-26. No addon code exists yet, and none of the hook or capture approaches below have been tested in MissedThat.

## Library use in one public pack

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

Limit: this is one sample from a text search, not a survey.

Conclusion: library hooks alone give little coverage. Shared game message areas are needed for broad passive support.

## Library behavior

### LibToast-1.0

Source: [github.com/Torhal/LibToast-1.0](https://github.com/Torhal/LibToast-1.0), commit `ea3b33e`.

- Shared tables `active_toasts`, `queued_toasts`, `templates`, and `embeds` sit on the library object.
- Each active toast holds `title`, `text`, and `addonName`.
- The library copies `Spawn` onto embedding addons as `SpawnToast`, so a hook must cover both the library and entries in `embeds`.
- License limit: marked All Rights Reserved. Read for behavior only; never copy code.

### LibSink-2.0

- `Pour` finds its target in the public table `sink.handlers` at call time.
- `RegisterSink` adds an output that a player can choose.
- Observing handlers can capture messages without changing the player's chosen output.
- Do not use `SetSinkOverride`, because it replaces every addon's choice.

### AceConsole-3.0

- `Print` normally starts the line with the addon's own name in color, then calls `AddMessage` on the chat frame.

## Shared message areas and sender detection

- A hook on the chat frame's `AddMessage` can inspect the call stack for an `Interface/AddOns/<folder>` path.
- Limit: long call stacks can be cut, and the detected sender can be wrong. Accuracy is not tested.

## Protected values on WoW Forever

- WoW Forever inherits Retail's protected values ("secret values").
- Sources describe chat as protected in instances, encounters, and PvP matches.
- Limit: what WoW Forever protects in the open world is not confirmed (not tested).

## Boss mods and other public hooks

- DBM (`DBM:RegisterCallback`, `"DBM_Announce"`) and BigWigs (`BigWigsLoader.RegisterMessage`) let other addons listen. Both handle protected values in their own code.
- Other public hooks noted for later versions (not in the first version):
  - `Questie.API.RegisterForQuestUpdates`
  - SilverDragon announcements, which also use LibSink
  - `Auctionator.API.v1.RegisterForDBUpdate`
  - Gargul has internal award events, which are not a promised API.

## Auction sale detection on Classic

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
- Limit: the CurseForge page check was blocked, so confirm the name on CurseForge before publishing there.
