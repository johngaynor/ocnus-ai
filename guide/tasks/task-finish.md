# Tasks: `task finish`

Once the merge is recorded, ocnus's watch ends the task with `task finish`, so you remove nothing by hand:

```sh
ocnus task finish my-space ABC-122
```

It removes the task's worktrees, deletes its branch in each repo, deletes its folder and, last, closes its tab, the one the agent ran in.
With the Herdr app closed, it ends the tab's terminals in herdr-core instead.
It checks every repo first, and removes nothing when that would lose work: changes that are not committed, commits that never reached the default branch (pushed or not), or git-ignored files that the repo's `made-by-setup` recipe does not say its setup makes again.
It names each one, and the watch leaves the task as it is, with all it named under the merge in `task log`.
A pull request closed without merging leaves the task too.
Run the command yourself for a task ocnus's watch left, once you have kept what it named.
See [herdr/guide/finishing-a-task.md](../../herdr/guide/finishing-a-task.md).
