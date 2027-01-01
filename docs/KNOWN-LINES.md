# Known lines

Some addons write something important to chat, where it is easily missed. `MissedThat/Known.lua` lists such lines. They go to **Alerts** and can show as a notice. The player can change that for each one.

The list is only data. No addon gets code of its own.

## Add a line

```lua
["AddonFolder"] = {
    { "AddonName: bags full, deleted {item}.", "loot", "normal" },
},
```

1. The name of the addon's folder.
2. The whole line, as the addon writes it in English. Use `{text}`, `{number}` and `{item}` for what changes.
3. A category and an urgency, as in [API.md](API.md).

The whole line must fit. Another language or other words are not found, and the line is sorted like any other.

## Which lines belong here

- It tells that something happened. It does not answer a click or a command, and does not come at every login.
- Missing it costs the player something: an item, gold, a quest, a buff or time.
- It shows only in chat. What the addon already shows on the screen does not belong here.
- It is not player chat.
- Never `emergency`.

Add the line to the count in `tests/test_known.lua`. The test there checks every line.
