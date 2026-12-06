# Tasks: stacking slices

With stacking on, a slice does not wait for the slice below it to merge.
The slice below is the slice before it under the same parent, which blocks it, since `ocnus linear slices` has each slice blocked by the one before it.
Once the slice below's review step hands off with `next: pr`, recording the hand-off wakes the watch, which asks Linear for the cards that slice blocks, and starts the slice above with `task start`, as the chain starts a card, whether the chain is on or off.
The slice below no longer holds it then, but every other card that blocks it still has to be done first, and a card under another parent never stacks: it waits for the cards that block it to be done, with stacking on or off.
`task start` cuts the slice's branch from the slice below's branch, as the slice below's task has it, in each repo that task has a worktree of, and from the default branch in any other, and records the stack:

```sh
ocnus task stack my-space ABC-102      # the slice below, and each repo's base and commit (--json for programs)
ocnus task restack my-space ABC-102    # rebase each stacked branch onto the newest commit of its base
```

The slice's refresh step checks its Plan against the slice below's branch, and its pull request goes into that branch, not as a draft, so that it shows only the slice's own commits.
`task restack` brings its branches up to date by a rebase, never a merge: the slice's own commits go on top of the newest commit of its base, the slice below's branch on GitHub, or the default branch once the slice below has merged.
It pushes a branch GitHub has with `--force-with-lease`, against the commit this machine last saw there, so GitHub refuses the push when the branch has moved there since: the only push ocnus ever forces.
A rebase that conflicts stops there, under way, for the slice's agent to settle, and once it has, `task restack` again pushes the branch and records where it sits.
A change pushed to the slice below's branch after the slice started, such as one you asked for in that slice's tab, reaches the slice at the watch's next pass, whatever step the slice is in, and every slice above it the same way, from the bottom of the stack up.
The watch runs while a stack is open, whether or not a card waits on its merge, and rebases each slice onto the newest commit of the slice below it as `task restack` does, pushing a branch GitHub has with lease.
It never does so while the slice's agent is at work, or in a worktree with changes not committed: the agent takes the change in its own turn, with `task restack`, which the pr step of a stacked slice begins with, as the build step and the review step do until its branch is on GitHub.
A change below wakes the slice's agent only when the rebase conflicts with the slice's work: the watch leaves the worktree as it was and wakes the agent once, to settle it with `task restack`, and the agent asks you when settling it would change a Done when item.
When the slice's own branch has moved on GitHub since this machine last saw it, GitHub refuses the push, and the watch leaves the branch as it was, there and here.

Once the pull request below has merged and the watch has recorded its merge, the watch rebases each stacked branch above it onto the default branch, pushes it with lease, and moves its pull request into the default branch with `gh pr edit --base`, at that pass or the next.
So a stack of any height merges from the bottom up, without your moving or updating a pull request.
The watch never does so while the slice's agent is at work, or in a worktree with changes not committed: it waits for a later pass.
A rebase that conflicts there, or a push GitHub refuses, leaves the worktree as it was, and wakes the agent once, to bring it up to date with `task restack`.
A pull request merged into the slice below's branch is not the slice's merge: the watch records a slice as merged, moves it to Done and finishes its task only once its work is in the default branch.
`ocnus stack off` turns stacking off: a slice already started on the slice below's branch stays there, and `task restack` still brings it up to date.
See [Setting up a machine: stacking](../setting-up/stacking.md) for the setting.
