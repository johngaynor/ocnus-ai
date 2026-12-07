# Tasks: `task findings`

`task findings` lists the findings the review step recorded on the cards of a space in one repo, newest first, so that the review step can tell a finding of a kind an earlier card had too:

```sh
ocnus task findings my-space api
```

```
Findings recorded on cards in the repo api of 'my-space', newest first:
  ABC-131  2026-12-04 15:02  Critical   SQL built from user input
  ABC-131  2026-12-04 15:02  Minor      comment names the wrong file
  ABC-97   2026-11-20 10:41  Important  unescaped CSV field
```

Each line gives the card, the time of the review step's round that found it, the finding's grade, Critical, Important or Minor, and its class of bug.
They come from the `findings:` line of the review step's `done` hand-offs, which gives each finding of its round as `<Grade> <repo>: <class of bug>`, separated by ` | ` (see [Tasks: the review step](review-step.md)).
A class of bug a card found in two rounds is listed once, at the later round, and the findings of one round are listed most severe first.
The repo is a folder's name, as the findings give it, and the findings of other repos and of other spaces are not listed.
With none recorded in the repo, it says `No findings recorded on any card in the repo api of 'my-space'.`, as it does on a machine whose hand-offs were all recorded before the review step gave its findings.

## What the review step does with it

Once its defect passes have reported, the review step runs `task findings` for each repo with a finding of its round, and judges whether each finding is the same kind of mistake as one an earlier card had.
When it is, the Review gives it a line under **Seen before:**, and the hand-off's flags repeat it: the earlier card, and the line for the repo's `REVIEW.md`, the lint rule or the test that would catch its kind from now on (see [Tasks: a repo's `REVIEW.md`](review-md.md)).
The review step adds none of them itself, since it changes no code: you add the one you want, on a card of its own.

`task findings` reads the hand-offs alone and changes nothing, so a worktree's copy of ocnus runs it too.
