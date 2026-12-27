# How MissedThat sorts lines from addons it does not know (proposal, not built)

## Evidence (2026-12-27)

- 19,637 lines that addons can print were found in the source of 254 popular addon repositories. A sample of 480, at most three per repository, was sorted by two AI judges on their own. They agreed on the kind for 89%, on the topic for 90% and on both for 80%.
- Of the 428 with the same kind: 54% answers to a click or command, 26% problems, 14% the addon about itself, 4% news about the game, 2% something the player should do. This counts lines in source code, not how often players see them.
- The CurseForge category of an addon matched the topic in 8% of the cases where it said something, because most lines are about the addon itself. Without those lines it matched in 32%.
- Words in the line said something for 44% and were then right for 78%.
- One player's recorded lines formed 162 kinds. A lookup made from the saved sources matched 31, and most of the matches that were read were wrong. Most of these lines come from addons that are not in the saved sources.
- Not measured: how well the signs from the running game work. The recorded lines do not hold them.

## Method

1. Shape. Codes, links, numbers and versions are taken out of a line. Lines of one addon that share the rest are one kind. The player always sees the newest real line, never the shape.
2. Drawer: Alerts, Errors, Replies or Chatter. The topic (loot, quests and so on) is a second, optional mark.
3. Signs, strongest first: the player's own choice; what the sender says through LibThatThat; a lookup by addon and exact shape for popular addons; a typed command or a click in an addon window; where and in what color the line came; how often it comes, such as once after each login; what the game did at that moment (loot, mail, quest, skill); links in the line.
4. No clear sign: the line stays in Alerts and is marked as a guess. It is never hidden for being unknown.
5. The reason is always shown. One move changes all past and later lines of that kind and can be undone.
6. Toasts can be turned on for any kind, in any drawer.
