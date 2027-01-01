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
- Decide what matters from how and when a line arrives, not from its words. Known lines are data in `Known.lua`, and SilverDragon is heard through its public callback. No other per-addon code in version 1.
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
- When the code is complete, use CT Visual in a browser to test the affected notice or capture view on Era and Forever.
  Verify the changed state, clipping, overlap and expected interaction. HIGH confidence never waives this.
  Fix defects and recheck affected cases. Missing, failed or incomplete browser checks block playtesting.
  `make screens` renders Forever only. Verify the Era flow too. Keep live evidence separate.
- Until the first release there is one play test, after all build phases in `ROADMAP.md` are in place (owner, 2026-12-31).
  Before that, skip the game install and open the PR once direct and visual checks pass. Ask for merge approval each time.
- After direct and visual checks pass, prepare the final build for an authorized install.
- After owner playtest approval, open the PR. Account for the full suite once per piece of work.
  PR CI runs `make check test plan` with the pinned CheckThat on Era and Forever.
  It also runs `make package`. Keep fresh staging and both clients for affected cases.
- Record the tested commit and results in the PR. Rejoin queued or running jobs.
  Before a broad run, identify the missing check, changed inputs or explicit request.
  Reuse passing results for matching inputs and pin where allowed. Run only uncovered
  checks and required independent checks. Do not mirror CI on another host.
  For a required standalone run without CI, use `make check test plan CT="${CT_BIN:?}"`.
- Do not repeat the full suite for pushes, merges or fixes. Reproduce only the failing
  case or file, recheck affected cases, then let CI verify the fix. For a timeout,
  profile the file under the original limit. Preserve coverage and timeouts unless approved.
  Get fresh playtest approval for player-facing fixes.
  When the full result and required CI are green, ask for separate merge approval.
- For work with no playable changes, keep the applicable checks and approvals. Skip the game install and playtest.
- Repeat a full run only by request or for a mandatory gate.

## Work
- Track each piece of work in a GitHub issue and link its PR.
- Pin CheckThat to the latest stable commit on its `main` (its checks passed) by full SHA, the same in CI and release.
- New files go in both TOC files in the same order.
- Before an authorized install, back up only the saved variables. Then verify the installed files.
