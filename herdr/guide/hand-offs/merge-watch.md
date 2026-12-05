# Hand-offs: ocnus's watch on the merges

- **ocnus's watch records the merge.**
  It is the only watch on the pull requests: no agent runs one of its own.
  It is one terminal in herdr-core, called `ocnus-merges`, running `ocnus task merges`; `hc attach ocnus-merges` shows it.
  It has no labels, so the app shows no tab for it and the host recorder does not count it as an agent, and no parent, so it goes on when the tab that woke it closes.
  `task handoff` wakes it once it records a `pr` `needs-human`, and `task new`, `task start`, `task build` and `ocnus update` wake it too, the last for cards that were waiting before it was there.
  So does a launchd agent, `~/Library/LaunchAgents/com.johngaynor.ocnus.merges.plist`, which `ocnus install` and `update` write and load: launchd runs `ocnus task merges --wake` once it is loaded, as at login, and every minute after, so after a restart the watch is back within a minute of herdr-core starting, however herdr-core was started, and a watch that died comes back the same way.
  herdr-core cannot bring it back itself: `--keep` puts a shell in place of a lost program and never runs it again.
  Each wake starts it only while a card waits on its merge, or once its half-hourly catch-up is due (see [The chain](../the-chain.md)), and herdr-core is running: it never starts herdr-core, and while one runs a second is not started.
  Every minute, it reads the store for each card, in any space, whose latest hand-off is `pr` `needs-human`, however long ago, and asks GitHub about the pull requests of every such card in one call, with `gh api graphql`, however many cards wait and in however many spaces and repos (past 100 worktrees, in calls of 100).
  It names each worktree's repo by its `origin` on GitHub, and only a branch's newest pull request counts.
  The same call asks whether each can be merged and what its checks came to, which is how a pass knows that a card is ready to merge (see [The Step counts section](../mods/step-counts.md#the-step-counts-section)).
  A repo that GitHub answers with an error, or a worktree whose origin is not on GitHub, leaves only its own card as it is, and `task log` says why.
  It records the card's merge, as your answer (`merged on GitHub, seen by ocnus's watch`) and then `done` with `merged` next, naming each pull request, once every one has merged and the agent is not busy: the task's tab is closed, its shell is back in the foreground, or its agent is idle, its turn over, which needs no turn from it.
  It leaves the card alone while a pull request is open, closed without merging or in conflict, and while the agent is busy or runs a program that reports no status, which a later pass looks at again; it pushes nothing.
  Recording the merge moves the card to Done, and a card that could not be moved is added to the merge's flags, so `task log` shows why.
  Then it finishes the task, which no agent does: it ends an idle agent in the tab with `/exit`, as `task close` does, never killing it, then runs `task finish`.
  A task it cannot finish is left as it is, with `task not finished: …` on the merge's flags (see [Finishing a task](../finishing-a-task.md)).
  Then it starts each card the merged card was blocking that is ready, and adds each card it started, and each one it left with why, to the merge's flags (see [The chain](../the-chain.md)).
  It runs itself again after each minute, so each check runs the ocnus the machine has then, and ends once no card waits.
  `ocnus task merges --once` checks once.
  A worktree's copy of ocnus refuses it, since it records.
- **ocnus's watch wakes an agent for a closed or conflicting pull request.**
  When a pull request of a card waiting on its merge is closed without merging, or in conflict with its default branch, a pass wakes the card's agent.
  A closed one comes first.
  What it does depends on what is in the task's tab: an agent that is idle, or whose turn is done, is sent a message with `hc send`, which starts with `ocnus-merges:`, names the pull request and what was seen, and tells it to bring it up to date, or to ask you whether to stop, as `sdlc-pr` says; with the agent exited and the tab's own shell in the foreground, the shell is sent `ocnus task build <space> <card> --continue '<message>'`, which starts `claude` again on the card's build session, with its build profile, model and effort.
  A busy agent, a program that reports no status, and a closed tab get nothing: a later pass looks again.
  The agent then brings the pull request up to date, or asks you about the closed one, as `sdlc-pr` says; the watch records nothing and pushes nothing for it.
  It wakes the agent once for each closed or conflicting pull request, noting each wake that hc took, a line each (`conflict <url>` or `closed <url>`), in `~/.config/ocnus/merges/<space>/<card>.woke`; a send hc refuses is made again at the next pass.
  Later passes that see it still so wake no one.
  A line is dropped once its pull request shows another state, and the file goes once the card no longer waits, as once the agent has recorded what it was woken for: so a new conflict, after the pull request was brought up to date, wakes it again.
  It never wakes the agent for a pull request it saw itself and is asking you about: one it recorded the `pr` step's answer for, `closed on GitHub, …<url>` or `in conflict on GitHub, …<url>`, since the card's latest hand-off of another step.
  A card that was waiting before this came in is woken the same way, once `ocnus update` wakes the watch.
- **Nothing is recorded after the merge.**
  Once a card's merge is recorded, `task handoff` refuses any block for the card, saying that the merge is recorded already, until `task new` starts the card again.
  The check is part of recording the row, so the merge is recorded once, and the agent records nothing more and runs no `task finish`.
