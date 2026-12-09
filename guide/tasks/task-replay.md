# Tasks: `task replay`

`task replay` runs the review step's defect pass again on the work each miss merged, and says which of the bugs it finds now.
A miss is a bug the review step let through, which you record with [`task miss`](task-miss.md).
So when the review step's skill, the defect pass's prompt or its model changes, a replay shows how many of the bugs it missed before it catches now, and the change is judged on that rather than on how it reads:

```sh
ocnus task replay my-space
```

```
Replaying the review step's defect pass on each miss recorded in 'my-space', oldest first:
  ABC-122  api/app/orders/export.py:31  found: Important at api/app/orders/export.py:33
  ABC-131  web/src/OrdersPage.tsx:88    missed
  ABC-140  api/app/notes/notify.py:12   not replayed: no pull request was recorded with it, so there is no merged diff to replay
Found 1 of 2 misses. 1 was not replayed.
```

Each line is printed as its replay ends, since each is a model call.

## What it says of each miss

- **found**, with the grade, the file and the line of the finding that is the bug: the defect pass reported a finding in the miss's file within 5 lines of its line.
  The file counts whether the finding gives it from the repo's root or with the repo's name before it.
- **missed**: the defect pass ran, and no finding of its report is within 5 lines of the miss.
- **not replayed**, with why: the replay could not run, as for a miss recorded with no pull request, as a sliced card's is, a pull request the forge says has not merged, one the forge gives no merge commit for, or a defect pass that failed, which gives what Claude Code said.

The last line says how many misses the defect pass found of those it replayed, and how many could not be replayed, which it counts apart.

## How each miss is replayed

1. It asks the forge for the commit that merged the miss's pull request.
   On GitHub, it asks with `gh` for its merge commit.
   On GitLab, it asks with `glab`, at the host of the merge request's link, for its merge commit, or for its squash commit when it has none, as in a repo that merges by fast-forward.
   A merge request merged by fast-forward without a squash has neither, so it is not replayed, and says that GitLab gives no merge commit for it.
2. It fetches that commit into the space's repo from its origin, when the repo does not have it yet, and makes a worktree of it, detached, in a folder of its own.
3. It runs the defect pass there, the `ocnus-defects` subagent, as the review step starts it on a change's first round (see [Tasks: the review step](review-step.md)).
   Its range is from the merge's first parent, the default branch as it was before, to the merge, or the squash commit, so that it reads all the pull request merged.
   It is given the parts of the repo's `REVIEW.md` on how to judge what it finds, as that commit has them (see [Tasks: a repo's `REVIEW.md`](review-md.md)), and nothing of the miss, so that it does not look where it was told to.
4. It removes the worktree and its folder, whatever happened, and on any exit too.

Claude Code runs it as it runs every agent ocnus starts: without the variables of a Claude Code session that ran the command, without `ANTHROPIC_API_KEY` and `ANTHROPIC_AUTH_TOKEN`, and, with billing on api, on the saved key.
Before it replays anything, it stops, saying why, when `claude` is not on your `PATH`, when the `ocnus-defects` profile is not linked, which `ocnus update` fixes, or when billing is on api with no key saved.

## Which misses

With a card after the space, as in `ocnus task replay my-space ABC-122`, it replays only that card's misses.
`ocnus task replay --all` replays the misses of every space at once, each line with its space first, and takes a card too.
With no miss recorded, it says so, as in `No miss is recorded in 'my-space', so there is nothing to replay.`, and runs nothing.

With `--json`, it prints the whole as one line of JSON for programs, once every replay has ended:

- `spaces`, the spaces it covers, and `card`, the card given, or `null`.
- `misses`, oldest first, each with its `space`, `card`, `at`, when it was recorded, `repo`, `path`, `line`, `fix`, `revert` and `pull`, as `task miss` recorded them, then `merge`, the merge commit, `outcome`, `found`, `missed` or `not_replayed`, `finding`, with its `grade`, `path`, `line` and `text`, its first line, when found, and `why`, when not replayed, each `null` otherwise.
- `found`, `replayed` and `not_replayed`, the counts of the last line.

Each replay is a model call, and it fetches into the space's repos and makes worktrees there, so a worktree's copy of ocnus refuses it, as it does every command that changes the machine.
