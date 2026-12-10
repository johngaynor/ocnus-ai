# Tasks: test areas

The build step and the review step run only the parts of a repo's test suite that a card's change can affect, its test areas, where the repo's docs say how to find them.
The pr step runs them too, on a merge, and never the whole suite (see [Tasks: the pr step](pr-step.md)).
The pull request's checks run the whole suite on GitHub, so a test an area run missed still shows on the pull request before it merges (see [Pull request checks](../pull-request-checks.md)).
In a repo with no checks on its pull requests, the whole suite runs only where the build step's rule picks it.

## How the build step picks them

On a first round, once every Done when item has its change, `sdlc-build` lists every file the task changed since the commit it started from, and a round after a send-back lists fewer (see [A round after a send-back](#a-round-after-a-send-back)).
It maps each file to its test areas as the repo's `CLAUDE.md`, `AGENTS.md` or `README` says, and runs the union of those areas in one command through `ocnus tests run`, as in `ocnus tests run npm test -- task-close handoff`.
Where the repo's docs name a command that prints the areas the changes since a commit need, as ocnus's `CLAUDE.md` names `scripts/test-areas <commit>`, it runs that command with the commit in place of listing and mapping the files.
It runs the areas the command prints, the whole suite where it prints `all`, and nothing where it prints nothing, which its hand-off says.
Its hand-off names the areas and the tree they passed on, as in `The areas task-close and handoff passed on tree 4b825dc.`

It runs the whole suite instead in each of these cases:

- The repo's docs give no way to map a changed file to its areas, or the repo cannot run less than the whole suite.
- A file maps to no area that can be told.
- The docs say a file needs the whole suite.
- The command the repo's docs name prints `all`.

A change to documentation alone, in a repo whose docs give no way to map files to areas, runs only the tests that read those files, found with `git grep -l`, as it always has.
A skill, a prompt or a template is not documentation: an agent follows it, so it maps to areas like any other file.

## A round after a send-back

When the review step sends the work back, it has seen the tests pass on the commit it checked, which its Review's round line names, but for the tests it found failing.
So the build step's next round lists only the files changed since that commit, maps each to its areas, adds the areas of each test the Review found failing, and runs those alone.
Where the repo's docs name a command that prints the areas, it runs that command with that commit in place of listing and mapping the files.
Its hand-off, as in `Round 2: the areas handoff and task-close passed on tree 4b825dc, on top of the tests at a1b2c3d.`, names the areas, the tree and the commit the run built on.
It runs what a first round runs instead in a repo whose docs give no way to map a file to its areas, or that cannot run less than the whole suite, as for a change to docs alone there, and when a file changed since that commit maps to no area that can be told or needs the whole suite, when the round line names no commit, or when that commit is no longer on the branch, as after a rebase.
The hand-off never says the whole suite passed, since it ran only those areas.

## How the review step counts them

`sdlc-review` counts the build step's run of the areas when the commit it checks holds the same tree and the worktree has no changes, as it counts a run of the whole suite.
When it runs the tests itself, it finds the areas by the build step's rule, and runs the whole suite only where the build step would.
Its round line on the Review says what ran and the tree.
On a round after a send-back, it counts the build step's narrower run together with the run it builds on, and runs no tests itself, when the commit that run built on is the one its last Review's round line names, the tests passed there but for those it found failing, and the build step's rule finds no area the run left out, in a repo whose docs map files to areas.
Otherwise it runs the tests as on a first round, so the whole run does not move to it.

## What a repo's docs write to take part

A repo takes part once its `CLAUDE.md`, `AGENTS.md` or `README` says how a changed file maps to the test areas it needs, how to run some areas alone, and which files need the whole suite.
Its docs may name a command that prints the areas the changes since a commit need instead, on one line, split by spaces, or `all` for the whole suite, or nothing when no area is needed.
The steps then run that command, with the commit their list of files would start from, rather than map each file by the docs' rules.
A repo whose docs say none of it runs the whole suite in the build step and the review step, as before, and no tests in the pr step.
ocnus's `CLAUDE.md` names `scripts/test-areas <commit>` as that command, under Which test areas a change needs.
