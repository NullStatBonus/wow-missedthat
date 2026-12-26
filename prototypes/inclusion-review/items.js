// [group, name, what happens, example, why, the catch, who decided]
const items=[
 [
  "open",
  "Command replies",
  "hidden",
  "“Available slash commands…” after you type /cell",
  "Text an addon prints because you just typed its slash command. You are already looking at it, so you did not miss it.",
  "You would switch on a filter to see them. A reply that arrives later still shows as a normal notice.",
  "My suggestion. Not tested in the game yet."
 ],
 [
  "open",
  "The game’s own errors and pop-ups",
  "never",
  "“Not enough mana”, “Delete this item?”",
  "They come from the game, not an addon, and there are many in every fight.",
  "A game message you did want, such as “Inventory is full”.",
  "My suggestion. The probe does this now."
 ],
 [
  "open",
  "Addon lines that land with player chat",
  "never",
  "An addon repeats a whisper the moment it arrives",
  "It stops an addon from copying a whisper into your history.",
  "A few real notices, mostly in busy cities. The in-game check will count them.",
  "My suggestion. The probe does this now."
 ],
 [
  "open",
  "Combat log window",
  "never",
  "“Your Fireball hits Defias Thug for 212”",
  "Thousands of lines a night, and watching it costs time in every fight.",
  "Any addon that prints only to that window.",
  "My choice in the probe. You have not seen this one before."
 ],
 [
  "open",
  "Muted addons",
  "hidden",
  "You mute an addon that greets you at every login",
  "Saved but hidden, so you can check what a mute caught and undo it.",
  "Muted lines still count toward the size cap.",
  "My suggestion. The spec does not say."
 ],
 [
  "open",
  "Entries over 5,000 per character",
  "never",
  "The oldest entry goes when a new one arrives",
  "About 0.8 MB saved per character. Entries also go after 7 days.",
  "Older notices on a very busy character.",
  "My suggestion, from offline measurements."
 ],
 [
  "never",
  "Player chat and whispers",
  "never",
  "Say, party, guild, whispers, Battle.net",
  "Your privacy rule.",
  "Known gap: an addon that repeats a whisper later, in its own words, can still get through.",
  "You decided"
 ],
 [
  "never",
  "Protected values",
  "never",
  "Text WoW Forever hides from addons",
  "Never compared, searched or saved.",
  "Some notices in dungeons and raids on Forever.",
  "You decided"
 ],
 [
  "never",
  "Lines marked as chat",
  "never",
  "ElvUI and Prat drawing player chat themselves",
  "They carry a chat number that normal notices do not.",
  "A rare addon that adds that number to its own notices.",
  "Follows from your privacy rule"
 ],
 [
  "never",
  "Status text",
  "never",
  "“Gold: 1,204” on a Titan or Bazooka bar",
  "It is a reading, not a notice.",
  "Nothing that was ever announced.",
  "You decided"
 ],
 [
  "later",
  "Boss alert details",
  "later",
  "DBM and BigWigs timers and warnings",
  "They stay where they are. A plain line they send to a raid warning may still be recorded.",
  "Their colour and priority.",
  "You decided"
 ],
 [
  "later",
  "Addons that draw their own toasts",
  "later",
  "Spy, XLoot, Hardcore and others",
  "Each one needs its own code. There is no shared place to listen.",
  "Those toasts, unless the addon also prints to chat.",
  "You decided: no per-addon code yet"
 ],
 [
  "later",
  "Game events",
  "later",
  "Mail, auctions, loot, skill gains, deaths",
  "Planned as a later step.",
  "These in “what I missed” for now.",
  "You decided"
 ],
 [
  "later",
  "Showing toasts",
  "later",
  "Pop up a notice from a sender you promote",
  "The first version only records.",
  "",
  "You decided"
 ],
 [
  "later",
  "LibThatThat notices",
  "later",
  "Notices from your own addons’ shared bus",
  "Waits for wow-libthatthat #110.",
  "",
  "You decided"
 ],
 [
  "later",
  "SellThat summary and daily counts",
  "later",
  "“3 sold, 2 expired”",
  "Planned as a later step.",
  "",
  "You decided"
 ],
 [
  "later",
  "Themes guessed from words",
  "later",
  "“roll” means loot",
  "Only about 1 in 10 guesses was right, and words change with language. Your rules set the theme.",
  "Themes start empty.",
  "Survey result; you agreed roughly"
 ],
 [
  "later",
  "Sound and taskbar flash",
  "later",
  "An addon flashes the game icon",
  "They carry no text. Could later hint at urgency.",
  "",
  "My suggestion"
 ],
 [
  "in",
  "Chat lines from addons",
  "in",
  "“3 auctions sold”",
  "The biggest source.",
  "",
  "223 of 268 addons"
 ],
 [
  "in",
  "Pop-up questions from addons",
  "in",
  "“Reset all settings?”",
  "Saved as a question. Not marked “needs action”, because many are only “Are you sure?”",
  "",
  "109 of 268 addons"
 ],
 [
  "in",
  "AceConsole messages",
  "in",
  "Most Ace addons’ own print",
  "Gives a reliable addon name.",
  "",
  "54 of 268 addons"
 ],
 [
  "in",
  "Error text from addons",
  "in",
  "Red or yellow text near the top of the screen",
  "",
  "",
  "48 of 268 addons"
 ],
 [
  "in",
  "Raid warnings from addons",
  "in",
  "Large text in the middle of the screen",
  "Starts with a higher urgency.",
  "",
  "12 of 268 addons"
 ],
 [
  "in",
  "LibSink messages",
  "in",
  "SilverDragon rare alerts",
  "Also lets a player pick MissedThat as the output.",
  "",
  "4 of 268 addons"
 ],
 [
  "in",
  "LibToast messages",
  "in",
  "Toasts from the shared library",
  "Moved to last, as you agreed. Already works in the probe.",
  "",
  "0 of 268 addons"
 ],
 [
  "in",
  "Addon status and updates",
  "in",
  "“A new version is available”, “Frames locked”",
  "Shown with its own type, so you can filter or mute it.",
  "",
  "You agreed roughly"
 ]
];
