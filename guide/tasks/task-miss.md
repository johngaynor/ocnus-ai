# Tasks: `task miss`

`task miss` records a miss: a card whose merged work turned out to need a fix or a revert, with where the bug was.
The misses are the guardrail beside the time the review step saves: `task report` gives each merged card's misses, so that a saving is not bought with bugs.

```sh
ocnus task miss my-space ABC-122 --at api/app/orders/export.py:31 --fix ABC-131
```

```
Recorded a miss on ABC-122 in 'my-space': api/app/orders/export.py:31, fixed by ABC-131, in https://github.com/acme/api/pull/212.
```

It takes three things:

- **The merged card**, after the space: the card whose work held the bug.
- **Where the bug was**, with `--at <repo>/<path>:<line>`: the repo's folder name in the space, the file from the repo's root and the line, from 1.
- **What put it right**, with `--fix <card>`, the card that fixed it, or `--revert <commit>`, the hash of the commit that reverted it, 7 to 40 hex characters.
  Give one of them, not both.

## What it checks

The card must have its merge recorded in the space, as `task report` counts one: ocnus's watch on the merges recorded the merge of its pull requests, or, for a card that was sliced, the merge of its last slice.
A card with no merge recorded is refused, saying so, since work that has not merged cannot have missed anything yet.
A card closed before it was built did not merge, and is refused too.
A merge another machine recorded, as one that came with a [stack handed over](task-handover.md#handing-a-stack-over) for the slice below it, is refused too, naming that machine, since its misses go in that machine's report.

It refuses as well, saying why, a repo that is not one of the space's, an `--at` not in the form `<repo>/<path>:<line>`, both `--fix` and `--revert` or neither, a fix that is not a card ID and a revert that is not a commit's hash.
What it refuses, it records nothing of.

## The pull request

It records with the miss the pull request the bug came in by: the one the card's merge names in that repo, whose repo is the repo's origin on the forge, in any case.
On GitHub, that is its owner and name, and on GitLab, where it is a merge request, its repo's full path, as `acme/sub/api`.
ocnus's watch names each pull request when it records a merge, as `Merged on GitHub: <each pull request>.`, or `Merged on GitLab: <each merge request>.` with the forge on GitLab, which `task log` shows.
When the merge names none in that repo, as a sliced card's merge names none, or when the repo's origin is not on the forge, the miss is recorded without one, and it says so, with why.

## Where it goes

Each miss is a row of the `misses` table of the hand-off store, `~/.config/ocnus/ocnus.db`, which the first miss makes.
[`task report`](task-report.md) lists each merged card's misses under its line, and their total.
Recording a miss twice records it twice, so each counts in the report.
[`task replay`](task-replay.md) runs the review step's defect pass again on the work each miss merged, and says which of the bugs it finds now, so that a change to the review step can be judged by the misses it catches.

`task miss` writes to the hand-off store, so a worktree's copy of ocnus refuses it, as it does every command that changes the machine.
