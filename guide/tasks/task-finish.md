# Tasks: `task finish`

Once a task's pull requests have merged, one command ends it.
ocnus's watch runs it once it has recorded the merge, and no agent runs it (see [Tasks: ocnus's watch on the merges](merge-watch.md)).
So you run it only for a task the watch left, such as one it refused.
A pull request closed without merging leaves the task too.

```sh
ocnus task finish <space> <card>
```

- **ocnus's watch ends an idle agent first.**
  When the agent in the task's tab is idle, its turn over, the watch ends it as `task close` ends one (see [Tasks: `task close`](task-close.md)): `/exit`, then up to 30 seconds for the tab's own shell to come back.
  It never kills an agent, and never waits on one that has started a turn since it looked.
  Once no agent runs in the tab, it runs `task finish` as below, with the Herdr app open or closed.
  With the tab closed, or the agent already exited, it sends nothing.
  When the agent does not exit, has started a turn, or a program in the tab reports no status and is not the card's own agent at rest there (see [Tasks: the turn hooks](turn-ends.md#an-agent-that-reports-no-status)), or when `task finish` refuses, the task is left as it is, and the merged row's flags say what is in the way, as `task not finished: its agent did not exit` or `task not finished:` followed by what `task finish` named, its lines joined by `; `.
  So `task log <space> <card>` shows it under the row.
  The watch does not try again: run `task finish` yourself once you have dealt with it.

- **It removes what `task start` made**: each of the task's worktrees, the task's branch in each repo, and the task's folder with its `CLAUDE.md` and `AGENTS.md` links.
  Then it closes the task's tab, the one named after the task in its space.
- **It deletes the card's wip ref from origin**, `refs/ocnus/wip/<branch>`, where a hand-off of the build phase left one (see [Tasks: `task handover` and `task pickup`](task-handover.md#the-card-in-linear-at-every-hand-off)), so that no wip ref outlives its task.
  The repo's pre-push hook does not run for it, and when the delete fails, it says so and finishes all the same.
  It leaves one at a commit that neither the task's branch nor the default branch has, as one a take left, which holds work nothing else does, and says how to look at it and delete it.
- **Run it anywhere, the task's own tab included.**
  It works from the space's folder, so it can remove the worktree it was run in.
  Closing the tab is the last thing it does, so from the task's own tab everything else is done, and said, before the tab closes.
  When it is the space's last tab, Herdr asks first, since closing it closes the space.
  When `jq` is missing or no such tab is open, it says so and leaves the tab.
- **With the Herdr app closed, it ends the task's terminals** in herdr-core instead: each live one labelled `ocnus.space=<space>` and `ocnus.tab=<task>`, as `task start` labels it, with `hc kill`, and the one it runs in last (`$HC_TERMINAL_ID`), since ending that one ends the command.
  It names each one as it ends it.
  When none is labelled for the task, or `hc` or `jq` is missing, it says so and ends nothing.
- **It finds the task from the card**, as the folder `tasks/<card>-…` that `task start` made, without asking Linear.
  A card with no task on this machine stops it, and nothing is changed.
- **It checks every repo of the task before it removes anything**, and removes nothing when that would lose work.
  It names every problem in every repo in one go, then says that nothing was removed:

  | It stops for | It names |
  |---|---|
  | Changes that are not committed: staged, unstaged or untracked | each file, as `git status` shows it |
  | Commits on the branch that are neither in the remote's default branch nor in the head of its pull request as it merged, pushed or not, such as a fix pushed to the branch after its pull request merged | each commit |
  | Git-ignored files that the repo's setup does not make again (see [What a repo provides](../../herdr/guide/what-a-repo-provides.md)), such as `.env` or notes in an ignored `docs/` | each file |
  | Anything in the task folder outside its worktrees | each one |
  | A worktree that is locked, or not on the task's branch | the worktree |

- **Merged means in the default branch's history, or in the head of the branch's merged pull request, as the forge says.**
  A merge commit puts a pull request's commits in the default branch's history, and a squash or a rebase leaves them out.
  So when a worktree's commits are not all there, it asks the forge, in one call for every repo of the task, about the newest pull request of each such branch, and for each that has merged it fetches its head, as it merged, from the ref where the forge keeps it: `refs/pull/<number>/head` on GitHub, and `refs/merge-requests/<iid>/head` on GitLab.
  It names only the commits that are in neither, so a task whose pull requests merged by squash or rebase, by ocnus or on the forge's own page, is finished as one merged with a merge commit is, and a commit pushed after the merge, or never pushed, is still named.
  A pull request merged into the slice below's branch counts as merged once the pull request below has taken its work into the default branch, by a merge commit, a squash or a rebase, as [Tasks: stacking slices](stacking-slices.md) says.
  When the pull request has not merged, the forge cannot be asked, as with its command line tool not installed, or that head cannot be fetched, it names every commit that is not in the default branch, with why when it is not that the pull request has not merged.
- **It fetches each repo first.**
  A repo that cannot be fetched is checked against what is local, with a warning, which can only make it refuse.
- **Ignored files the repo's setup makes again**, such as `node_modules`, are removed with the worktree without a word.
  Without `just`, or in a repo with no `made-by-setup` recipe, every ignored file counts as work, and it says why.
- **What gpui-shell writes into a mod's folder goes too**, in any repo, with or without `just`: each ignored `gpui-kit.d.ts`, which gpui-shell rewrites on every run, and an ignored `jsconfig.json` while it is still the one gpui-shell wrote, saying so, with a `gpui-kit.d.ts` beside it.
  gpui-shell writes that one only once and leaves it to you after, so a `jsconfig.json` you wrote or changed is still counted as work.
- **It forces nothing.**
  `git worktree remove` keeps git's own refusal, and the branch is deleted only while it is still on the commit that was checked.
- **It leaves the rest alone**: the branch on the remote, the card in Linear and the card's hand-offs, so `task log` still shows the card.
- **To record the merge as well**, for a card whose merge ocnus's watch did not see, run [`task merged`](task-merged.md) instead: it records the merge, moves the card to Done and finishes the task as the watch would have.
- **To throw away a task it refuses**, remove it by hand: in each repo run `git worktree remove --force <space folder>/tasks/<task>/<repo>` and `git branch -D <branch>`, then delete the task's folder and close its tab.
