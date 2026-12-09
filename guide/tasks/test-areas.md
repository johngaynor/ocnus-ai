# Tasks: test areas

The build step and the review step run only the parts of a repo's test suite that a card's change can affect, its test areas, where the repo's docs say how to find them.
The pr step runs the whole suite once before the first push, on the card's final work, so a test an area run missed still stops the pull request before GitHub has it (see [Tasks: the pr step](pr-step.md)).

## How the build step picks them

Once every Done when item has its change, `sdlc-build` lists every file the task changed since the commit it started from, not only the last round's, so that a round after a send-back still covers the items an earlier round built.
It maps each file to its test areas as the repo's `CLAUDE.md`, `AGENTS.md` or `README` says, and runs the union of those areas in one command through `ocnus tests run`, as in `ocnus tests run npm test -- task-close handoff`.
Its hand-off names the areas and the tree they passed on, as in `The areas task-close and handoff passed on tree 4b825dc.`

It runs the whole suite instead in each of these cases:

- The repo's docs give no way to map a changed file to its areas, or the repo cannot run less than the whole suite.
- A file maps to no area that can be told.
- The docs say a file needs the whole suite.

A change to documentation alone, in a repo whose docs give no way to map files to areas, runs only the tests that read those files, found with `git grep -l`, as it always has.
A skill, a prompt or a template is not documentation: an agent follows it, so it maps to areas like any other file.

## How the review step counts them

`sdlc-review` counts the build step's run of the areas when the commit it checks holds the same tree and the worktree has no changes, as it counts a run of the whole suite.
When it runs the tests itself, it finds the areas by the build step's rule, and runs the whole suite only where the build step would.
Its round line on the Review says what ran and the tree.

## What a repo's docs write to take part

A repo takes part once its `CLAUDE.md`, `AGENTS.md` or `README` says how a changed file maps to the test areas it needs, how to run some areas alone, and which files need the whole suite.
A repo whose docs say none of it runs the whole suite in the build step and the review step, as before.
ocnus's own rules are in its `CLAUDE.md`, under Which test areas a change needs.
