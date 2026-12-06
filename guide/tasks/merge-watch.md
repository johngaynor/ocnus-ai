# Tasks: ocnus's watch on the merges

ocnus's watch on the merges is the only watch on the pull requests: one for every card that waits on its merge, in a herdr-core terminal called `ocnus-merges`.
No agent runs one of its own, so it goes on when the agent exits or its tab closes, and whatever the agent is doing:

```sh
ocnus task merges [--once | --wake]
```

Recording the agent's question with the pull requests' links wakes it, and so do `task new`, `task start`, `task build` and `ocnus update`, which wakes it for the cards that were waiting before it was there.
So does the launchd agent that `install` and `update` write (see [Setting up a machine](../setting-up/install.md)), which runs `ocnus task merges --wake` every minute: after a restart, the watch is back within a minute of herdr-core starting, whether the Herdr app, the phone or an `ocnus` command started it, and a watch that died comes back the same way.
`--wake` only wakes it, and says nothing.
It starts only while a card waits on its merge, or once its half-hourly look for ready cards is due, as in [Tasks: the chain](the-chain.md), and herdr-core is running; it never starts herdr-core, and never runs twice.
Every minute, it asks GitHub about the pull requests of every card whose latest hand-off is the pr step's question, in any space and however long ago, in one call, with `gh api graphql`, however many cards wait and in however many spaces and repos; past 100 worktrees, it asks in calls of 100.
It names each worktree's repo by its `origin`, `https://github.com/<owner>/<name>` or `git@github.com:<owner>/<name>`, and its branch.
Only the branch's newest pull request counts, and an open one that GitHub says conflicts with its default branch is in conflict; while GitHub is still working that out, it is open.
A repo that GitHub answers with an error, or a worktree whose origin is not on GitHub, leaves only its own card as it is, and `task log` says why; the other cards are answered all the same.
With `gh` signed out, or its token refused, no card's pull requests can be seen, and the watch says to run `gh auth login`.
Once every pull request of a card has merged, it records the merge: your answer, so `task log` shows how long the pull requests waited on you, then `done` with `merged` next, which moves the card to Done in Linear.
It does so when the task's tab is closed, when the agent has exited and left its shell, and when the agent is idle in the tab, its turn over, without a turn from it.
So the merge is recorded within a few minutes, with the Herdr app open or closed, while herdr-core is running.
It leaves the card for a later pass while the agent is busy, and records nothing while a pull request is open, closed without merging or in conflict; it pushes nothing.
Once it has recorded the merge, it finishes the task, which no agent does: an agent idle in the task's tab is ended first, as `task close` ends one, with `/exit` and up to 30 seconds for its shell to come back, never killed, then `task finish` (see [Tasks: `task finish`](task-finish.md)) removes the task and closes its tab, with the Herdr app open or closed.
When `task finish` refuses, as for work it would lose, or the agent does not exit, the task is left as it is, and `task log` shows why, as `task not finished: …` in the merge's flags; run `task finish` yourself once you have dealt with it.
Then it starts the cards the merged card was blocking that are ready, as the chain's paragraphs in [Tasks: the chain](the-chain.md) say.
It ends once no card waits, and `--once` checks once.
Once a card's merge is recorded, `task handoff` refuses any other block for it, saying the merge is recorded already, so it is recorded once.
Then the agent records nothing more and runs no `task finish`.

When a pull request is closed without merging, or comes into conflict with its default branch, such as when you merge other pull requests overnight, the watch wakes the card's agent, within a few minutes.
An agent idle in the task's tab is told what was seen, in a message that starts with `ocnus-merges:`, and to bring it up to date, or to ask you whether to stop.
One that has exited, leaving the tab's shell in the foreground, is started again there with `ocnus task build <space> <card> --continue '<message>'`.
The agent then brings the pull request up to date, or asks you about the closed one; the watch itself records and pushes nothing for it.
It wakes the agent once for each closed or conflicting pull request, and not again while it stays so: a pull request seen again in another state, such as brought up to date, can wake it again later.
It never wakes it for one the agent saw itself and is asking you about.
A busy agent, or a closed tab, is woken at a later pass, once it is idle or has exited.
What it woke each card's agent for is kept in `~/.config/ocnus/merges/<space>/<card>.woke` while the card waits.
For `task log`, each pass also leaves when it began, in `~/.config/ocnus/merges/.alive`, and what it saw of each card's pull requests, in `~/.config/ocnus/merges/<space>/<card>`.
For `task asks`, it keeps each pull request it saw, with its state, in `~/.config/ocnus/merges/<space>/<card>.pulls`.
For `ocnus status`, a pass whose call to GitHub failed leaves when, whether `gh` needs signing in, and `gh`'s words, in `~/.config/ocnus/merges/.gh`, which the next pass whose call works, or that asks GitHub nothing, removes.
All of them go once no card waits.
When the watch last looked for ready cards stays, in `~/.config/ocnus/merges/.ready`.
