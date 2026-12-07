# Tasks: working on ocnus itself

To work on ocnus itself, clone the repo and run `cli/ocnus install` from the clone instead.
A clone also writes the dev profiles, the `ocnus-reviewer` and `ocnus-verifier` subagents, from [.claude/profiles/](../../.claude/profiles/) into `~/.claude/agents`, with the model and effort the settings file names for the reviewer and the verifier, so a session can start them by name to review a change or check what the reviewer found; see [CLAUDE.md](../../CLAUDE.md#reviewing-a-change).
It writes them again at each `update`, and at each `profile set` for one of them, and replaces or removes only a file it wrote: one of your own of the same name is left alone, and `ocnus status` lists each as written, stale, missing or skipped.
Run the CLI's tests with `npm test`.
A run shows only the cases that fail, each with all it printed, and ends with how many cases passed and how many failed, such as `683 passed, 3 failed`.
The cases run side by side, one per processor.
Test runs going at the same time on one machine share its processors, through `test-runs` in `~/.config/ocnus`, so that together they still run one case per processor, or, after `ocnus tests queue`, go one at a time, each waiting its turn (see [Setting up a machine: test runs](../setting-up/test-runs.md)).
`OCNUS_TEST_JOBS=<n> npm test` runs n at a time however many other runs are going, though it still waits its turn when they go one at a time, and `OCNUS_TEST_JOBS=1 npm test` runs the cases one at a time.
`OCNUS_TEST_TIMES=<file> npm test` also writes a line to the file for each case, with its wall, user and sys times, whether it passed, its area and its name; [test/TIMES.md](../../test/TIMES.md) says where a whole run's time goes.
Once a pull request merges, `scripts/after-merge <name>`, run from the clone, removes the Claude Code worktree under `.claude/worktrees/` that the work was done in, deletes its branch and updates the clone; see [CLAUDE.md](../../CLAUDE.md#after-a-pull-request-merges).

A git worktree of the repo, such as the one `task start` makes for one of ocnus's own cards, holds a copy of the CLI that is a change being built.
Its `./cli/ocnus` runs only the commands that read:

- `approval` alone or with `--json`
- `billing` alone or with `--json`
- `chain` alone or with `--json`
- `channel` alone or with `--json`
- `help`
- `host` alone or with `--json`
- `host report`
- `linear archive` alone or with `--json`
- `linear moves <team>`
- `profile ls`
- `space ls`
- `space team <name>`
- `stack` alone or with `--json`
- `status`
- `task asks`
- `task events`
- `task findings`
- `task log`
- `task ls`
- `task report`
- `task stack` alone or with `--json`
- `tests` alone or with `--json`
- `tests ls` alone or with `--json`
- `usage` alone or with `--json`

Any other command stops before it does anything, says that it is a worktree's copy, and gives the command that runs it for real: `OCNUS_LIVE=1 ./cli/ocnus …`, for that one run.
The installed `ocnus` is never stopped, whatever folder it is run from, so an agent in the worktree records its hand-offs with it.
