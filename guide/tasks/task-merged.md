# Tasks: `task merged`

ocnus's watch on the merges records a card's merge once every one of its pull requests has merged (see [Tasks: ocnus's watch on the merges](merge-watch.md)).
When the watch never sees the merge, as for a card it left alone because Linear said another machine held it, nothing records it: the card stays waiting in `task log`, stays In Review in Linear and keeps its task.
`task merged` records that merge as the watch would have.

```sh
ocnus task merged <space> <card>
```

- **It records the merge as the watch records one**: your answer, `merged on GitHub, recorded with ocnus task merged`, so `task log` shows how long the pull requests waited on you, then `done` with `merged` next, whose summary names each pull request and ends with the words `Recorded with ocnus task merged`.
  `task log` then shows the card as merged.
- **It does what the watch does after it**: it brings the card's attachment in Linear up to date, moves the card to Done in Linear, or where its team's map puts it at merged, finishes the task as the watch finishes one, ending an idle agent in its tab first, and starts the cards the merged card was blocking that are ready.
  What still needs you, such as a card that could not be moved or a task `task finish` refused, goes in the merge's flags, as the watch's does.
- **It does not ask Linear which machine holds the card**, so it records the merge whichever machine Linear names.
- **It asks GitHub about the pull requests of the task's branches**, in one call, as a pass of the watch asks.
- **It refuses, saying why, and records and removes nothing**, when:
  - the card's latest hand-off is not the pr step's wait on its merge, `pr` `needs-human` or `pr` `checking`, as once its merge is recorded;
  - the card has no task on this machine, or a worktree of its task is not on a branch;
  - a pull request is open, closed without merging, in conflict with its default branch, or merged into the branch below it with its work not in the default branch yet, as [Tasks: stacking slices](stacking-slices.md) says, naming each one;
  - GitHub could not be asked, saying why;
  - GitHub has no pull request on any of the task's branches;
  - the card's agent is at work in its tab, as when it is working or blocked: run it again once its turn is over or it has exited;
  - Linear's rate limit holds, saying when it resets, as the watch waits it out too: run it again once it resets.
- **To finish a task without recording a merge**, as for one whose pull request was closed, run [`task finish`](task-finish.md) instead.
- **A worktree's copy of ocnus refuses it**, as it changes the machine (see [Tasks: working on ocnus itself](working-on-ocnus.md)).
