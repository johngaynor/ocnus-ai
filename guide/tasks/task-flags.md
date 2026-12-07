# Tasks: `task flags`

A hand-off's flags say what you should know but were not asked, and some of them name work outside the card the step was for, such as a test that fails as the hour turns or a doc that has gone stale.
Once the card closes, nothing reads them again.
A sweep reads them, and the `sweep-flags` skill proposes a card for each piece of work they name that still needs doing, asks you once which to make, and makes those.
Each card it makes is related in Linear to every card whose hand-off flagged its work, so that you see from it each card that ran into that work.
Start it yourself, by its name, in any Claude Code session, as in `/sweep-flags my-space`: Claude never starts it on its own (see [Skills](../skills.md)).

`task flags` lists the flags a sweep reads, and `task swept` records that a sweep is done.

## `task flags`

```sh
ocnus task flags my-space
```

```
Flags in 'my-space' since its last sweep, through hand-off 412 on 2026-12-01 09:30, oldest first:
  #418  2026-12-02 14:05  ABC-131  build done
    flags: The clock test fails as the hour turns, which is outside this card.
  #431  2026-12-03 10:12  ABC-135  review done
    flags: vibe.svg still shows the old layout.
2 hand-offs with flags, through hand-off 437. Once the human has answered, record the sweep with: ocnus task swept my-space 437
```

It lists every hand-off of the space that has flags and was recorded after its last sweep, oldest first, each with its number, when it was recorded, its card, its step and how the step ended, and its flags under it.
On a space's first sweep, it lists every one the space has.
Then it gives the number of the space's newest hand-off, which the sweep is recorded through.

With no flags since the last sweep, it says so, as `No flags in 'my-space' since its last sweep, …: nothing to propose.`, and still gives that number, since a sweep with nothing to propose is recorded too.

With `--json`, it prints the same as one line for programs, which the skill reads:

- `space`, the space's name.
- `since`, the last sweep, with `through`, the last hand-off it read, and `at`, when it was recorded, in UTC, or `null` on the first sweep.
- `through`, the number of the space's newest hand-off.
- `flags`, each hand-off with flags, oldest first, with its `id`, `at`, `card`, `step`, `status`, `next`, `summary` and `flags`.

`task flags` only reads the hand-off store, so it changes nothing, and a worktree's copy of ocnus runs it too.

## `task swept`

```sh
ocnus task swept my-space 437
```

It records that the space was swept through the hand-off it names, the number `task flags` gave, so that the next `task flags` lists only the hand-offs recorded after it.
The skill runs it once you have answered its question, whether you approved all of the cards, some or none, and never before: a sweep you stop before your answer records nothing, and the next sweep reads the same flags again.

The number is the newest hand-off when `task flags` read them, not the time of the sweep, so a hand-off recorded while you read the proposals is read by the next sweep.
A number below the last sweep's, or above the space's newest hand-off, is refused, and nothing is recorded.

The sweeps are kept in the hand-off store, `ocnus.db` in ocnus's folder, in a table that the first sweep makes.
`task swept` changes the store, so a worktree's copy refuses it.
