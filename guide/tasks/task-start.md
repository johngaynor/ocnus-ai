# Tasks: `task start`

`task start` starts the work, once you have approved the card.
It takes the card too, makes a branch and a git worktree of it in every repo of the space, opens a tab for it, and starts the agent there that runs the build phase.
The write-up phase runs it as soon as you approve the card:

```sh
ocnus task start my-space ABC-122
```

As with `task new`, the Herdr app does not have to be open.
With the app open, the app opens the task's tab, as it always has; with it closed, `task start` starts the tab's terminal in herdr-core itself, in the folder the tab would start in, and says how to attach to it, and opening Herdr later shows it as a tab named after the task.
When herdr-core is not running, `task start` starts it; when Herdr is not installed, or herdr-core does not start, it stops before it makes anything.
See [herdr/guide/starting-the-work/the-tab-and-agent.md](../../herdr/guide/starting-the-work/the-tab-and-agent.md).

`task start` holds a card while a card that blocks it, or the card it was sliced from, is not done yet in Linear.
It makes no branch, worktree or tab, leaves the card in Todo, names each card that holds it, with its status, and exits non-zero.
ocnus's watch starts the card once those cards are done, unless the chain is off, as the watch's paragraphs in [Tasks: the chain](the-chain.md) say.
When Linear is not asked, as when the card's type and title are given with no key saved, it starts the card with a note that its blockers were not checked.
