# Work with MissedThat

**Send it once. MissedThat makes sure the player sees it, at the right moment, and can find it again.**

Your notice waits while the player fights, comes back in one reminder, stays in the history for seven days, and can stay under **Still needs you** until it is done. Your addon works the same without MissedThat.

Version 1. Not released yet, so details can still change.

## Five lines

In your TOC file, so that MissedThat loads first when the player has it:

```
## OptionalDeps: MissedThat
```

In your addon:

```lua
local notices = MissedThat and MissedThat.Register("MyAddon", { open = function(key) MyAddon.Show(key) end })
if notices then
    notices.Send({ key = "ring", title = "You won a ring. Trade it within 2 hours", category = "loot", needs = true, expires = time() + 7200, open = true })
end
-- later
if notices then notices.Done("ring") end
```

`"MyAddon"` must be the name of your addon's folder. Call `Register` from a file of your addon, not from a library. MissedThat checks who calls.

## Send(notice)

Returns `true`, or `nil` and a reason.

| Field | What it does |
| --- | --- |
| `title` | Required. What happened, in a few words |
| `detail` | More words, for the history |
| `category` | `combat`, `group`, `loot`, `money`, `quests`, `world`, `skills`, `supplies`, `addons` or `other` |
| `urgency` | `very_low`, `low`, `normal` (the start value), `high` or `emergency`. `high` and `emergency` show during a fight |
| `type` | `event`, `question`, `error`, `status` or `update`, or your own word |
| `image` | A texture path or file number |
| `key` | Your own name for this matter. The same key again takes the place of the old notice |
| `needs` | `true`: it stays under **Still needs you** until it is done. Needs a `key` |
| `expires` | When it runs out, as `time()` gives it. At most 30 days ahead |
| `open` | `true`: the player gets an **Open** button, which calls the `open` function of `Register` with the key. Needs a `key` |
| `private` | `true`: shown, never saved. Cannot have `needs` or `open` |

## Done(key)

Ends a matter. Returns `true`, or `false` when there was none. When the player presses **Done** themselves, the same key does not come back for 30 days. Use a new key for a new matter.

## Release()

Ends your registration. What you sent stays.

## Reasons

| Reason | Meaning |
| --- | --- |
| `caller` | The name is not the folder of the addon that called |
| `title`, `detail`, `key`, `type`, `category`, `urgency`, `expires`, `private`, `notice`, `id` | This value is missing or wrong |
| `protected` | The game marks the text as secret. It cannot be saved |
| `flood` | More than 10 at once. After that, one each second |
| `off` | The player turned this off |
| `released` | You called `Release`, or registered again and used the old handle |
| `loading`, `error` | MissedThat is not ready, or failed. Your addon goes on |

## What players can count on

- The player can mute, sort or limit every sender. Their choice always wins.
- Nobody can read what another addon sent. `MissedThat.UnreadCount()` gives a number only.
- Player chat is never saved. Do not send chat or whispers. A notice that arrives in the same frame as player chat is not saved either.

## Do you use LibThatThat?

Notices that you send through LibThatThat reach MissedThat without any change. Use this page only for `needs`, `expires` and `open`. When you send one both ways with the same `key`, it is kept once.

## See what arrived

`/mst check MyAddon` tells how many notices came in this session, and why others were refused.

## Sample and test to copy

- Sample addon: [ProbeJoin](../prototypes/capture-probe/addons/ProbeJoin/ProbeJoin.lua)
- Offline tests: [test_api.lua](../tests/test_api.lua), for [CheckThat](https://github.com/NullStatBonus/wow-checkthat)

## Bars such as Titan Panel

When a LibDataBroker library is loaded, MissedThat offers a data source named `MissedThat` with the number of new notices.
