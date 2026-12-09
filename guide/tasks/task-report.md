# Tasks: `task report`

`task report` says how much of your time the cards merged in a period took, from the hand-offs their agents recorded.
For each card, it gives the rounds of the review step the card took to pass, the risk tier the review step set, the questions it asked you, the time it waited on you for your answers and the misses recorded on it, then the totals for the period.
So a change to how cards are built can be shown to save your time, not move it, and not at the cost of bugs, by a report on a period before the change and one after it:

```sh
ocnus task report my-space
```

```
Cards merged in 'my-space' from 2026-11-06 12:00 to 2026-12-06 12:00 (30d), newest first:
  ABC-131  merged 2026-12-04 16:20  not reviewed      no risk tier  1 question    waited 2m 00s
  ABC-122  merged 2026-12-02 10:41  2 review rounds   high risk     2 questions   waited 15m 00s
    miss: api/app/orders/export.py:31, fixed by ABC-131, in https://github.com/acme/api/pull/212
In all, 2 cards:
  review rounds to pass  2 over 1 reviewed card, 2.0 per reviewed card
  questions              3, 1.5 per card
  waiting on the human   17m 00s, 8m 30s per card
  misses                 1, 0.5 per card
```

The period comes after the space, in the words `host report` takes: `<n>d` or `<n>h` back from now, like `7d` or `12h`, a day, like `2026-11-29`, or two days and every day between, like `2026-11-01..2026-11-29`.
With none, it is `30d`, the 30 days back from now.
A day is a local one, and a period that reaches now ends now.

## What it counts

A card is in the report when it merged in the period: when ocnus's watch recorded the merge of its pull requests, or, for a card that was sliced, the merge of its last slice.
A merge another machine recorded, as one that came with a [stack handed over](task-handover.md#handing-a-stack-over) for the slice below it, is in that machine's report, not this one's.
A card you closed before it was built did not merge, and is not in it.
Each card's numbers are those of all its hand-offs up to its merge, from its write-up on, whenever they were recorded:

- **Review rounds.**
  How many times the review step checked the card's work until it passed it, the pass included: 1 when it passed the first time, and one more for each time it sent the work back to the build step.
  A round after the pass, such as one after the default branch was merged in before the push, counts for nothing.
  A card with no review step of its own, such as a card that was sliced, whose slices each have theirs, is `not reviewed`.
- **Risk tier.**
  The tier its review step set from the files the change touches, `high risk`, `normal risk` or `low risk`, as the last of its `done` hand-offs with a `risk:` line recorded it (see [Tasks: a repo's `REVIEW.md`](review-md.md)).
  A card with none, such as one that was not reviewed or was reviewed before the review step set a tier, has `no risk tier`.
- **Questions.**
  Every question its agents asked you, as `needs-human`, from every step, and those ocnus's watch asked about it.
- **Waiting on the human.**
  The time from each question to your answer, all added up, as `task log` shows each one as `waited`.
- **Misses.**
  Each miss recorded on the card with [`task miss`](task-miss.md), whenever it was recorded, on a line of its own under the card's, oldest first.
  Each `miss:` line gives where the bug was, the card that fixed it or the commit that reverted it, and the pull request the bug came in by, when the miss has one.
  A card with none has no such line.

The totals give how many cards merged, the review rounds to pass per reviewed card, over the cards that had a review step, and the questions, the waiting and the misses in all and per card.

A period with no card merged in it says so: `No card merged in 'my-space' from 2026-12-05 00:00 to 2026-12-06 00:00 (2026-12-05).`

## Every space at once

With `--all` in the space's place, `ocnus task report --all` covers every space `ocnus space ls` lists, as one report: each card's line starts with its space's name, and the totals are those of every space.
With no card merged in any space in the period, it says `No card merged in any space`, and the period.

## With `--json`

With `--json`, it prints the report as one line of JSON for programs, so that a program can compare two periods:

- `spaces`, the spaces it covers, `period`, as it was given, and `from` and `to`, the period's first second and the second it ends at, in UTC.
- `cards`, newest merge first, each with its `space`, `card`, `merged`, the time of its merge, `rounds`, `null` for a card not reviewed, `risk`, `high`, `normal`, `low` or `null` for none, `questions`, `waited_seconds` with `waited` in words, and `misses`.
  `misses` is a list, oldest first, `[]` for none, and each miss has `at`, when it was recorded, `repo`, `path`, `line`, `fix`, the card that fixed it, or `revert`, the commit that reverted it, the other `null`, and `pull`, the pull request the bug came in by, or `null`.
- `totals`, with `cards`, `reviewed`, `rounds`, `rounds_per_reviewed`, `questions`, `questions_per_card`, `waited_seconds`, `waited`, `waited_per_card_seconds`, `waited_per_card`, `misses` and `misses_per_card`.
  A number per card, or per reviewed card, is `null` when there is no card to divide by.

With no card merged, `cards` is `[]`, and the totals are 0.

`task report` only reads the hand-off store, so it changes nothing, and a worktree's copy of ocnus runs it too.
