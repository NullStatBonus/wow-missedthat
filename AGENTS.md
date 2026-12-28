# MissedThat

Shows players the addon notices they missed, and little else. Clients: Classic Era (11509) and WoW Forever (16001).
`docs/SPEC.md` states current behavior. Change it, and any other doc it affects, together with the code.
Never log character names or chat text.

## Never
- Save, log, compare or search protected ("secret") values.
- Save player chat or whispers. If unsure whether text is private, drop it.
- Put character, realm or account names, saved variables or raw logs in Git, issues, PRs or prompts to other tools. Anonymize fixtures.
- Change, delay or break what another addon shows, or repeat it outside the toasts that `docs/SPEC.md` allows and the player can turn off. Hook after the fact and contain our errors.
- Merge, tag or release without the owner's explicit approval.
- Loosen a check, raise a limit or add an exception to get a green run. Ask.

## Design rules
- A wrong sender is worse than an unknown one. Unknown data is nil, never 0 or false.
- Decide what matters from how and when a line arrives, not from its words. No per-addon code in version 1.
- Nothing is hidden silently: search finds it, and the player can undo it.
- Choose game API paths by checking that the function exists, not by client name.
- Protected actions always need a real player click.
- Optional addons and libraries may be missing, old or replaced while running. Resolve LibThatThat with `ns.LTTProvider` at use and handle `nil, reason`.
- Saved data: add fields, migrate forward, and never delete what cannot be rebuilt.
- Player text is one whole sentence in `L["..."]`. Never name AI tools in it.

## Interface
- Use public LibThatThat controls. Match the sibling addons (SellThat, KeepThat) in look, page order and themes. Settings: Home first, then feature pages, Appearance, Advanced, Profiles if any, About.
- A new visual design needs an interactive mockup and owner approval before Lua.
- Request missing shared controls in the LibThatThat repository. Do not patch or copy them here.

## Evidence
- A fix needs a test that failed first for the right reason. Test affected player flows on simulated Era and Forever.
- The simulator is not the game. Label results as simulated, seen in the game, or documented elsewhere.
- Before asking for play testing, use saved data and earlier runs. Ask only for what they cannot show, one action per step.
- If two fixes fail, stop guessing: report the likely cause and what would prove it.
- During edits, run only affected cases. Maintainers use linux-build. For privacy changes start with the capture path.
  Set `CT_BIN` to the pinned `tools/ct` executable. For whispers run
  `make stage && "${CT_BIN:?}" test build/stage/MissedThat --tests tests --client both --name "player chat and whispers"`.
- Confirm a match on both clients. After a failure, rerun just the failed and affected cases.
- Stage fresh. Time staging separately from one named test after a test edit and an addon edit before proposing reuse.
- Save the test exit code before printing log excerpts. Wait on the existing job. Keep missing results pending.
- Once the change is complete and focused tests pass, run `make check test plan CT="${CT_BIN:?}"` once.
  Repeat only on request or for a required gate. Keep live evidence separate.

## Work
- Track each piece of work in a GitHub issue and link its PR.
- Pin CheckThat to its newest release by full commit SHA, the same in CI and release.
- New files go in both TOC files in the same order.
- Before an authorized install, back up the addon and its saved variables. Then verify the installed files.
