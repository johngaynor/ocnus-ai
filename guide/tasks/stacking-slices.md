# Tasks: stacking slices

With stacking on, a slice does not wait for the slice below it to merge.
The slice below is the slice it needs that itself needs every other slice it needs, since `ocnus linear slices` has each slice blocked by the slices it needs, which need not be the slice before it.
A slice waits for each slice it needs, or is stacked on it, so the slice below's branch holds the work of every slice the slice above needs.
Once the slice below's review step hands off with `next: pr`, recording the hand-off wakes the watch, which asks Linear for the cards that slice blocks, and starts the slice above with `task start`, as the chain starts a card, whether the chain is on or off.
The slice below no longer holds it then, nor does a slice it needs that the slice below needs too and that has passed its review step, whose work the slice below's branch holds.
Every other card that blocks it still has to be done first, and a card under another parent never stacks: it waits for the cards that block it to be done, with stacking on or off.
A slice that needs two or more slices, none of which needs all the others, has no slice below, since a branch cut from one of them would lack another's work: it waits for them all to be done, with stacking on or off.
To tell, `task start` and the watch ask Linear what blocks each slice it needs that has passed its review step, and where Linear cannot be asked, they say so and start nothing, and the watch asks again at a later pass.
A slice it needs counts whether or not it is archived, as `task ls` counts it, and a slice in Linear's trash, which has been deleted, counts as none.
`task start` cuts the slice's branch in each repo from the branch of the nearest slice down that has commits of its own there, as that slice's task has it, and from the default branch in a repo that no slice below has changed, and records the stack:

```sh
ocnus task stack my-space ABC-102      # the slice below, and each repo's base, its slice and commit (--json for programs)
ocnus task restack my-space ABC-102    # rebase each stacked branch onto the newest commit of its base
ocnus task restack my-space ABC-102 --onto-default   # rebuild the slice on its default branch, without the slice below's work
```

The nearest such slice is the slice below where the slice below has changed the repo, and else one further down.
A slice opens a pull request only in a repo it changed, so GitHub never gets the branch of a slice that did not change the repo, and a pull request into it could not open: the slice skips each such slice, and its pull request in that repo goes into the branch of the slice it sits on there.
So in each repo a slice sits on a slice of its own, which `task stack` names beside the repo's base, while the slice has one slice below, which `task stack`, the card list and the chain name.
In a repo that no slice below has changed, the slice starts from the default branch, and its pull request there goes into the default branch.

On the `vibe` layout, the card list's Agents view draws a running stacked slice under the slice below it while that slice is running too, and names the slice below on its row otherwise, so that you can see which agents a change to a slice reaches (see [The card list](../../herdr/guide/mods/card-list.md#the-card-list)).

The slice's refresh step checks its Plan against the slice below's branch, and its pull request goes into that branch, not as a draft, so that it shows only the slice's own commits.
`task restack` brings its branches up to date by a rebase, never a merge: the slice's own commits go on top of the newest commit of its base, the branch on GitHub of the slice the repo sits on, or the default branch once that slice has merged.
It pushes a branch GitHub has with `--force-with-lease`, against the commit this machine last saw there, so GitHub refuses the push when the branch has moved there since: the only push ocnus ever forces.
A rebase that conflicts stops there, under way, for the slice's agent to settle, and once it has, `task restack` again pushes the branch and records where it sits.
When what the agent changed to settle it alters what a step of Try it tells you to do or see, the pr step rewrites that step in every open pull request of the card, though `task restack` pushed the branch already (see [Tasks: the pr step](pr-step.md)).
A change pushed to the branch a repo sits on after the slice started, such as one you asked for in that slice's tab, reaches the slice at the watch's next pass, whatever step the slice is in, and every slice above it the same way, from the bottom of the stack up.
So does a change in a repo the slice started on the default branch: once a slice below commits there, the slice below or one further down, the watch, or `task restack`, stacks the repo on the branch of the nearest slice down that has, rebasing the slice's own commits onto it, pushes it with lease once GitHub has that branch, moves its open pull request there, and `task stack` names that branch as its base from then on.
A repo on the branch of a slice further down than the slice below moves the same way onto the branch of a nearer slice, once that slice commits there, so that it always sits on the nearest slice down that has.
Where its pull request is in a stack on GitHub, the move takes it off that stack, and the watch puts it in a stack with the nearer slice's pull request once that one is open, holding the nearer slice's pull request back from the old stack until the move has taken it apart.
A repo whose pull request has merged is left as it is.
The watch runs while a stack is open, whether or not a card waits on its merge, and rebases each slice onto the newest commit of the slice below it as `task restack` does, pushing a branch GitHub has with lease.
It never does so while the slice's agent is at work, or in a worktree with changes not committed: the agent takes the change in its own turn, with `task restack`, which the pr step of a stacked slice begins with, as the build step and the review step do until its branch is on GitHub.
A change below wakes the slice's agent only when the rebase conflicts with the slice's work: the watch leaves the worktree as it was and wakes the agent once, to settle it with `task restack`, and the agent asks you when settling it would change a Done when item.
When the slice's own branch has moved on GitHub since this machine last saw it, GitHub refuses the push, and the watch leaves the branch as it was, there and here.

A slice starts once the slice below has passed its review step, not once it has opened its pull request, so the slice's pr step may come first.
`sdlc-pr` then reads the pull request below each repo from `ocnus pr check`, that of the slice the repo sits on, and while one is not open, it pushes nothing, opens no pull request and records a wait, `pr` `waiting`, which asks you nothing: `task asks` does not list it, Needs you does not show it, and the card list does not say Asking for it.
A repo where the slice it sits on has no commits of its own counts for nothing in the wait, since that slice opens no pull request there, and `ocnus pr check` says `no pull request to wait for` for it.
The slice's session is put away then, as a parked card's is, and its task stays as it is.
Once the pull request below each repo shows open, the watch's next pass resumes the slice, once, or tells its agent when it is idle in its tab, and its pr step runs from the top: `task restack`, the push, and in each repo a pull request into the branch it sits on that links the one below.
Once the merge below is recorded, the wait is over too, and the watch runs on until it has woken the slice for it, though no stack is open any more.
A waiting slice that another machine has taken since, or holds in Linear, is that machine's: the watch asks Linear who holds it at each pass, with the cards that wait on their merge, and here it brings no change below into the slice, and neither resumes nor tells it anything, as [the machine a card was taken from](task-handover.md#the-machine-a-card-was-taken-from) says.
While the slice waits, a pull request below closed without merging gets you the question below, whether to rebuild the slice or to cancel it, the watch resuming the slice to ask it.
When the slice below has failed, as its latest hand-off says, or has no task on this machine, its pull request may never open, so the slice asks you what to do instead of waiting: `task handoff` refuses the wait then, and the watch resumes a slice that waits already, once, to ask you.

Once the pull request below has merged and the watch has recorded its merge, the watch rebases each stacked branch above it onto the default branch, pushes it with lease, and moves its pull request into the default branch with `gh pr edit --base`, at that pass or the next, but for one in a stack on GitHub, as below.
So a stack of any height merges from the bottom up, without your moving or updating a pull request.
The watch never does so while the slice's agent is at work, or in a worktree with changes not committed: it waits for a later pass.
A rebase that conflicts there, or a push GitHub refuses, leaves the worktree as it was, and wakes the agent once, to bring it up to date with `task restack`.
A pull request merged into the slice below's branch is not the slice's merge: the watch records a slice as merged, moves it to Done and finishes its task only once its work is in the default branch.
Its work is there once the commit at its head is in the default branch's history, or once the pull request below, whose branch took it, has merged into the default branch, whether by a merge commit, a squash or a rebase, with that commit in its head as it merged.
On GitLab, whose merge after a rebase makes each commit of the branch below again before it keeps that head, a commit there that makes the same change as that commit counts too, as `git patch-id` tells, so a merge into the slice below's branch by a merge commit does not.
The watch follows such merges down a stack, up to 10 slices, so a slice merged into the slice below, that one into the one below it and so on, counts once the bottom one has merged into the default branch.
It does not count while the pull request below is open, once it is closed without merging, or when it merged before the slice's pull request merged into its branch, which leaves the slice's work out of the default branch.

Where the repo lets GitHub stack pull requests, the watch puts each stacked slice's pull request in a stack on GitHub with the pull request below it, at the first pass that sees both open: a new stack of the two, when the one below goes into the default branch, or on top of the stack of the one below.
`task stack` says so of each slice in the stack, and of the slice at the bottom, whose branch sits on the default branch.
Where GitHub refuses, as where stacks are not turned on for the repo, the watch says why, notes it and asks no more, and the pull request goes into the slice below's branch as it is, to be moved as above.
A stack on GitHub is one line of pull requests, each into the branch of the one below it, so where two slices sit on one slice below, as two that each need only that slice do, GitHub stacks the pull request the watch sees open first, and refuses the other, which goes into the slice below's branch as it is.
Once the pull request below merges, GitHub itself rebases the branch above onto the default branch, pushes it and moves its pull request there.
Once it has recorded the merge below, the watch takes the branch as GitHub pushed it into the slice's worktree, with anything of the slice's own that GitHub's lacks on top, and records it on the default branch, with no rebase, push or move of its own; till GitHub has moved it, the watch waits.
Merging a pull request higher in a stack on GitHub merges each open one below it too, from the bottom, whether you merge on GitHub or answer `merge` with `task answer`, which merges one in a stack with GitHub's asynchronous merge and waits for it to merge.
The watch's next pass records the merge of each card it brought in, moves each to Done and finishes each task.
Before it finishes one, it moves the worktree to the head GitHub merged when GitHub rewrote the branch after the worktree last took it, and the worktree holds nothing of its own beyond it.
A stack on GitHub merges only while each branch in it sits on the newest commit of the one below, so once the default branch moves ahead, the watch rebases the bottom slice's branch onto it and pushes it with lease, then each slice above onto that, in the same pass.
It never does so while the slice's agent is at work, or in a worktree with changes not committed.
When it cannot, as for a rebase that conflicts or a push GitHub refuses, it wakes the bottom slice's agent once, to bring it up to date with `task restack`, which does the same.
GitHub never brings a pull request in a stack up to date by a merge of the default branch, nor a slice's pull request into the slice below's branch.
The bottom slice of a stack not on GitHub goes into the default branch, so where the default branch blocks a pull request that is behind it, the watch has GitHub bring it up to date by a merge, as any other (see [Tasks: ocnus's watch on the merges](merge-watch.md)), and each slice above takes that change at the watch's next rebase, as for any change pushed below.

With the forge on GitLab, slices stack as they do on GitHub where the repo does not let GitHub stack pull requests (see [Setting up a machine: the forge](../setting-up/forge.md)).
GitLab makes no stacks of merge requests that ocnus can link, so a stacked slice's merge request goes into the slice below's branch, and `task stack` and the card list never say that it is in a stack.
Once the merge request below has merged and the watch has recorded its merge, the watch rebases the slice's branch onto the default branch, pushes it with lease, and moves its merge request into the default branch with GitLab's `mergeRequestUpdate`, as `task restack --onto-default` moves it when it rebuilds the slice.
When GitLab has moved it there already, as GitLab moves the merge requests into the branch of one that merged with its source branch deleted, the watch leaves it as it is.
A move that GitLab refuses is made again at the watch's next pass, as one GitHub refuses is, and the watch says GitLab's words.
What a stack on GitHub gives is not there:

- `task answer`'s `merge` never merges the merge requests below a slice's, and merges none of a slice's own while one goes into the slice below's branch, since it merges by squash: it says to merge the slice below first, and once the watch has moved it into the default branch, it merges it there.

Closing a slice's pull request without merging it keeps its branch, on GitHub and in its task: ocnus deletes neither.
At each pass, the watch's one call to GitHub also asks about the branch below each slice whose stack is open, and the branches below that one, so it sees the closed pull request whatever the closed slice's own agent is doing.
It then tells the agent of each slice above the closed one, once for that pull request and only while the agent is not at work, to stop where it is, in whatever step, and ask you whether to rebuild its slice or to cancel it.
A slice whose pr step waits for that pull request to open is resumed to ask you, though its tab is closed; any other slice whose tab is closed is told once its tab is open.
Nothing of the slice is rebased, pushed or moved before you answer.
When you answer rebuild for the slice right above the closed one, or for a slice with a repo that sits on it, further down than its slice below, its agent runs `ocnus task restack <space> <card> --onto-default`, which rebuilds the slice on its default branch without the closed slice's work.
It does so though the slice below has merged, while a repo sits on a slice further down whose pull request was closed.
In each repo that sits on a slice whose pull request GitHub shows closed without merging, it takes the slice's pull request off its stack on GitHub, where it is in one, rebases the slice's own commits onto the default branch, pushes a branch GitHub has with the same `--force-with-lease`, to the slice's own branch alone, and moves its pull request into the default branch with `gh pr edit --base`.
A repo on a slice whose pull request is open stays there, with that slice's work, and the watch never stacks a rebuilt repo on the closed slice's branch again.
Once no repo is left on a slice, it drops its stack record, so that `task stack` says the slice is not stacked.
GitHub takes every pull request that has not merged off a stack at once, so the others leave that stack too, and the watch puts those still stacked in a new stack at a later pass.
A rebase that conflicts stops there, under way, for the agent to settle, and `task restack` then takes it up, pushes the branch and moves its pull request.
The agent then goes back to the refresh step, since the slice's Plan was written for work built on the closed slice's.
Once the slice is built and reviewed again, the pr step rewrites each step of Try it the new work alters, in every open pull request of the card, though `task restack` pushed the branch already.
When you answer rebuild for a slice further up, it stays on the slice below it, and the watch brings it onto that slice's rebuilt branch, as it does any change pushed below, so that it loses the closed slice's work then.
When you answer cancel, the agent closes the slice's pull request with `ocnus pr close`, keeping its branch, moves the card to Canceled in Linear with `ocnus linear move <card> canceled`, and ends its run, and the slice's task stays.
The cancelled slice's pull request is closed then, so the watch asks the slice above it in turn.

The card list shows each stack in its Linear view: each slice's row says which slice it is built on, whether its pull request is in a stack on GitHub and whether a change below is on its way up, and the row of the slice whose pull request can be merged now, the lowest open one of the stack, says so (see [The card list](../../herdr/guide/mods/card-list.md#the-card-list)).
It reads them from the `stack` that `task ls --json` gives each card (see [Tasks: `task ls`](task-ls.md)).

A stack goes to another machine whole: `task handover` of any slice hands over every slice of the stack that has not ended, and `task pickup` of any slice there picks them all up, where `task stack` shows each as it was and that machine's watch keeps the stack lined up, as [handing a stack over](task-handover.md#handing-a-stack-over) says.

`ocnus stack off` turns stacking off: a slice already started on the slice below's branch stays there, and `task restack` still brings it up to date.
See [Setting up a machine: stacking](../setting-up/stacking.md) for the setting.
