# MissedThat roadmap

**Direction agreed with the owner on 31 December 2026.** Details marked **open** still need a decision. `docs/SPEC.md` states current behavior.

## The promise

**To players**

> **You were busy. MissedThat shows you what you missed, and what still needs you.**

**To addon authors**

> **Send it once. MissedThat makes sure the player sees it, at the right moment, and can find it again.**

Every capability must **catch** something the player didn't see, **explain** it, or help **finish** it. If it does none of these, we leave it out.

## How it feels

1. A fight starts. Notices pause. Only urgent ones still show.
2. The fight ends. One reminder: **"6 notices during the fight. 1 needs you."**
3. The player clicks it. A narrow panel slides in with only those six.
4. They act on one, keep one for later, and close the rest with one click.
5. What they kept stays under **Still needs you** until it is done.

## Phases

| | Phase | The player or author can say |
| --- | --- | --- |
| 1 | Pause and catch up | "Nothing got in my way, and I lost nothing." |
| 2 | Still needs you | "I can see what is left to do." |
| 3 | The open door | "I added my addon in five lines." |
| 4 | The game's own moments | "It told me the summon ran out." |
| 5 | It knows my addons | "It works with what I already use." |
| 6 | Get my attention, once | "I noticed it, and it didn't nag." |
| 7 | Proven in the game | "It works in a real dungeon." |
| 8 | Release, and invite authors | "I found it, and I can join." |

A tick means built, and tested in the simulator on both clients. Nothing is published yet, so there is one play test: in Phase 7, after Phases 1 to 6 are in place. Until then, each phase needs focused simulator tests and browser checks on Era and Forever.

---

### Phase 1 · Pause and catch up

**Pause**
- [x] In a fight, notices pause. `high` and `emergency` still show. Lines from chat already work this way
- [ ] Notices sent through LibThatThat pause too. Today it holds only `low` and `very_low`, so this needs a library change (see below)

**Remind**
- [x] One reminder after the fight, in place of a row of late notices. It gives the number, and names the most urgent one
- [x] It waits a moment, so a second pull does not trigger it. A new fight takes it away, and the count goes on
- [x] Nothing worth telling means no reminder
- [x] The same reminder after being away, and after login
- [x] Setting: always, only when something matters, or never

**The slide-out**
- [x] A narrow panel at the screen edge where the player's notices are. It shows only the notices from that fight or absence
- [x] It opens only on a click. It never opens by itself
- [x] Most urgent first. Repeats share one row. Each row says which addon sent it
- [x] On each row: **Keep** or **Dismiss**. At the bottom: **Clear all** and **See all in history**
- [x] It closes with Escape, and by itself when a new fight starts
- [x] Closing it marks only these notices as read
- [x] "3 whispers came in": only the number. No name, no text, nothing saved
- [x] On Forever, it says when the game did not let addons read messages

**Underneath**
- [x] Each notice remembers which fight or absence it belongs to. Today it only remembers that the player was busy
- [x] The five private link types that no test names (#34), because text now shows in one more place

**Done when** a simulated fight with ten notices gives one reminder, and the panel shows exactly those ten on both clients.

**First step:** an interactive mockup of the reminder and the slide-out, for the owner to approve before any Lua.

### Phase 2 · Still needs you

- [x] A short list on top of the slide-out and the history. It stays after everything is read
- [x] Two ways in: the player presses **Keep**, or an addon asks for it
- [ ] **Open:** a question that closed without an answer. We see a pop-up open, but cannot tell for certain whether it was answered, so this could nag about finished things
- [x] Three ways out: the player ticks it off, the addon says it is done, or it expires
- [x] Expiry shows as time left, then as "Ran out"
- [x] Kept notices survive a reload, and the 7-day limit
- [x] The minimap button counts these apart from new ones
- [x] The full saved format goes in here, with room for everything Phase 3 needs, so it never has to be changed later

**Done when** a kept notice survives a reload and a full history, and leaves the list in each of the three ways.

### Phase 3 · The open door

This makes MissedThat a place that addons join. Four ways in, from no work to full use:

| Way in | The author does | The player gets |
| --- | --- | --- |
| **Nothing** | Nothing | Chat lines, pop-ups and errors are caught and named. Works today |
| **LibThatThat** | Sends shared notices | The same, with exact urgency and category. Works today |
| **Describe** | Lists its own chat lines | Those lines are sorted exactly, without guessing |
| **Send** | Five lines, no library | Everything, also "Still needs you", time left and an Open button |

A first sketch. Names are **open**:

```lua
-- In the TOC: ## OptionalDeps: MissedThat
if MissedThat and MissedThat.Register then
    local notices = MissedThat.Register("MyAddon", {
        title = "My Addon",
        open = function(key) MyAddon.Show(key) end, -- the Open button
    })
    notices.Send({ type = "won", key = "a1", title = "You won Arcanite Bar", category = "money", needs = true, expires = time() + 86400 })
    notices.Done("a1")
end
```

**What we promise authors**
- [x] The addon works the same without MissedThat
- [x] The same field names as LibThatThat, so there is one thing to learn
- [x] A notice sent both ways shows once
- [x] An error on our side never reaches their addon, and theirs never breaks ours
- [x] A version number. Version 1 keeps working

**What we promise players**
- [x] Every sender can be muted, limited, or moved. The player's choice always wins
- [x] An addon can't send as another addon, or flood the screen
- [x] No addon can read another addon's notices. Only the unread count is public
- [x] Marked as private: shown, never saved

**What makes it easy**
- [x] One guide page with an example to copy
- [x] A small sample addon
- [x] A command that shows an author what MissedThat received from their addon, and what was wrong with it
- [x] An offline test that authors can copy
- [x] An unread count for bar addons such as Titan Panel, through LibDataBroker

**Done when** the sample addon uses every field on both clients, and someone who didn't write the code joins an addon with the guide alone.

### Phase 4 · The game's own moments

Built on the Phase 3 door, so we are its first user.

- [x] Summon and resurrection offers, with time left, then "A summon ran out". Never save who sent it. No resurrection notice in Hardcore
- [x] Mail about to be deleted, learned at the mailbox. Save only a count and a date
- [x] Auctions sold, won, expired or outbid, when the game tells it. The same text counts as one notice, different ones do not yet. Players report missing "sold" notices, so we promise nothing before Phase 7. SellThat keeps the sales ledger
- [x] Each kind has its own off switch

### Phase 5 · It knows my addons

- [x] Rares from SilverDragon, through its public callback. This is the model for other addons
- [x] Known lines for popular addons, by exact match (#2). Start from the 24 proposed lines from 15 addons
- [x] One simple file format for these, so that anyone can offer lines for an addon they know (#29)
- [ ] Exact send times, so busy chat loses no notices (#25). Waits for LibThatThat 1.0.22

### Phase 6 · Get my attention, once

- [x] Notices stay 50% longer or more, by urgency, with a slider from 25% to 200%. Built and tested in the simulator, not merged
- [x] The reminder can stay until it is clicked. Other notices cannot: LibThatThat shows one for at most 15 seconds
- [x] One sound for everything that comes together. Off by default. A choice per category is left out until players ask
- [x] Flash the taskbar for urgent notices while the game is in the background. Off by default
- [x] Urgency shown by shape or icon as well as color

### Phase 7 · Proven in the game

One session per client, for everything above. Classic Era stays passive play.

- [ ] Pause, reminder and slide-out in real fights and dungeons
- [ ] Capture in dungeons, fights and long busy chat (#1)
- [ ] Forever: what stays readable in a dungeon, and whether sound and flash work in a boss fight
- [ ] Whether auction results arrive away from the auction house
- [ ] How often sorting is right (#2). Today's counter needs the player to move a notice, and no one has
- [ ] Forever patch 1.60.2

### Phase 8 · Release, and invite authors

- [ ] An addon page that opens with the promise and one picture of the slide-out
- [ ] 0.1.0 on GitHub, then CurseForge and Wago. Each needs the owner's approval
- [ ] A page for authors, and a list of addons that work with MissedThat
- [ ] Ask one outside author to join before we call version 1 of the door final

## What we need from LibThatThat

Its own project decides on these. We only ask.

| Need | For |
| --- | --- |
| A player setting for which notices wait during a fight | Phase 1 |
| A player setting for how long all notices stay | The slider covers only what MissedThat shows itself |
| "Needs you", expiry and an Open button on a shared notice | Phase 3 |
| Exact send times (wow-libthatthat#142) | Phase 5 |

## Left out on purpose

| Idea | Why |
| --- | --- |
| Whisper toast with a name (#31) | The game already plays a sound and flashes, several Forever addons do it, and Forever can hide the sender |
| Ready check and group invite toasts | The game already shows a window, plays a sound and flashes |
| Loot and achievement toasts | LS: Toasts covers both clients |
| Bags, durability, ammo, rested, talents, friend online | The game or a small addon already shows nearly all of these |
| Cooldown and low health alerts | Forever can hide these values from addons |
| Hooking toasts that other addons draw (#29) | Breaks when they change. Callbacks and the open door are safer |
| Boss mod details | Forever restricts boss data most. Look again after Phase 7 |
| Hiding lines that addons print at login | It changes what another addon shows |
| Daily counts, timed snooze, written summaries | No evidence that they help a player catch up |

## Rules this changes

| Rule today | Change |
| --- | --- |
| `docs/SPEC.md`: game events come after version 1 | Phase 4 comes before the first release |
| `docs/SPEC.md`: the game's own pop-ups are never saved | Phase 4 saves our own words about them, never a name |
| `AGENTS.md`: no code for single addons in version 1 | Phase 5 adds it, in one place |
| `AGENTS.md`: a play test before each pull request | Decided: one play test in Phase 7. Phases 1 to 6 merge on simulator and browser results, each with the owner's approval |

## Issues

| Issue | Phase |
| --- | --- |
| #34 Private player links | 1 |
| #2 Known lines, sorting accuracy | 5 and 7 |
| #25 Notices lost in busy chat | 5 |
| #29 Toasts other addons draw | 3 and 5 |
| #1 Dungeons, combat and busy chat | 7 |
| #31 Whisper toast and other ideas | Answered here. Can be closed |

Phases 1 to 4, 6 and 8 need new issues.
