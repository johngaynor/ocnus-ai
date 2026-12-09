# Tasks: `task build`

Then the task's tab runs this as its command, after `just setup` when setup runs, so the agent starts once the checkout is ready, and nothing is typed into a shell, by you or by ocnus:

```sh
ocnus task build my-space ABC-122
```

`task build` starts the agent for the build phase in the harness, `claude` unless `OCNUS_HARNESS` names another, with the `ocnus-build` phase profile on the `build` profile's model and effort, and a first message that has it check the card's Plan against what has merged since it was written with the `sdlc-refresh` skill, build the card with the `sdlc-build` skill, check that work with the `sdlc-review` skill, and then put it up as a pull request with the `sdlc-pr` skill.
If the agent stops, run the same command again in the tab.
It runs only in the card's own task folder.
With `--continue <message>` after the card, it continues the card's build session instead, with that message, on the build profile, model and effort as they are now, which a bare `claude --continue` would not give it.
That is the session of the build agent `task build` started last, by the ID it gave `claude`, or `claude`'s last session in the task when none is recorded, as for an agent started before ocnus recorded sessions.
It starts `claude` with the same code as [`task resume`](task-resume.md), which opens a card's tab again and continues the session of the phase the card is in, write-up or build.
ocnus's watch runs it to wake an agent that has exited (see [Tasks: ocnus's watch on the merges](merge-watch.md)).
Another harness refuses `--continue`.
When a phase profile is not linked, `task new` and `task build` stop before they start anything, and say to run `ocnus update`.
Both start the agent on the account `ocnus billing` sets, the subscription unless it is `api`; on `api` with no Anthropic key saved they stop before they start anything, and say to run `ocnus billing key`.
Another harness, named by `OCNUS_HARNESS`, starts as it always has, with no profile, model or effort.
When the task has one repo and Claude Code has not trusted that repo yet, `task start` says so: Claude Code asks once in the tab, and not again for that repo.
`task log` shows when the work was started and, under it, each note `task start` printed that still needs you, such as that one or a card it could not move in Linear, whoever ran it.

See [herdr/README.md](../../herdr/README.md#tasks) for the details.

Then the build step reads the card's Plan, as [the refresh step](refresh-step.md) left it, makes the change in the task's worktrees, runs the tests and commits on the task's branch.
Since setup is off, it first installs into each worktree what the tests need, the way that repo's own docs say.
It installs only: it starts no app, server or database, and asks you when the tests need one running.
It runs the tests once its change is done, not before: the test areas the repo's docs map the task's changed files to, or the whole suite where they cannot tell (see [Tasks: test areas](test-areas.md)).
A round after a send-back runs only the areas that round's changes touch, with those of each test the Review found failing (see [Tasks: test areas](test-areas.md#a-round-after-a-send-back)).
A test that fails then and that the change does not explain, it runs on the commit the task started from, to tell one it broke from one that was broken already.
It pushes nothing and opens no pull request: that comes after the review step.
Like each step of the write-up phase, it records how it ended, and `task log` shows it: `done` only when the tests pass, `needs-human` with a question, or `failed` with the reason.
A card with no Plan is not built.

Each skill also runs on its own in any Claude Code session, as `/sdlc-refresh ABC-122`, `/sdlc-build ABC-122`, `/sdlc-review ABC-122` or `/sdlc-pr ABC-122`.
