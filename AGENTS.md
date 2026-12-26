# Agent guidelines

Planning only. No addon code exists yet.

## Before you start

- Read [docs/SPEC.md](docs/SPEC.md) and [docs/OPEN-QUESTIONS.md](docs/OPEN-QUESTIONS.md) first.
- Document each piece of work in a GitHub issue before or as you work on it.

## Scope and client rules

- Support both WoW Forever (interface 16001) and Classic Era (interface 11509).
- Do not add per-addon code in the first version. Broad passive support comes first.
- Keep [docs/SPEC.md](docs/SPEC.md) in step with actual behavior whenever behavior changes.

## Code and legal rules

- Never copy code from LibToast-1.0. It is marked All Rights Reserved. Read it for behavior only.
- Make all new interface text translatable.

## Privacy and protected values

- Never store or log values the game marks as protected ("secret values"). Never compare or search them.
- Never store or log whispers by default.
- Never include character names in shared logs.

## Testing and tooling

- Run focused tests during development.
- Run heavy test suites on the test machine, never on the main computer.
- Pin CheckThat to its newest published release by full commit SHA.

## Releases

- Do not publish a release without explicit approval.
