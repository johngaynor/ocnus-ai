# Tasks: `task close`

Once the build tab is open, `task start` puts the card's write-up session away, so finished write-up sessions do not pile up.
For a sub-issue it is the session of the card it was sliced from, whose tab it was written up in.
It starts `task close` for that card in herdr-core, detached, with no tab:

```sh
ocnus task close my-space ABC-122 --write-up
```

`task close` waits for the write-up agent's turn to end, which is the turn in which it ran `task start`.
Then it ends the agent's Claude session with `/exit`, waits for the tab's shell to come back, and closes the tab, or with the Herdr app closed ends its terminal in herdr-core, so opening the app later shows no tab for it.
The clean exit is what archives the session in the Claude app's list of sessions, with Remote Control on.
Its transcript stays, so `claude --resume` still opens it.
A live agent is never killed: when it has not exited 30 seconds after `/exit`, or the tab runs a program that reports no status, the tab is left open.
When `task start` holds the card, it puts the write-up session away too, since all there is to know of a held card is in Linear, its status and its blockers, and the watch opens a new build tab once it starts the card.
When `task start` stops, before it has made the task or without opening its tab, the write-up session stays open.
Only the card's own write-up tab is closed: the build tab, other cards' write-up tabs and the terminal `task start` ran in stay open, and a card with no write-up tab open starts as before.
When Linear cannot be asked, as with no key saved, `task start` cannot know a sub-issue's parent, so the parent's write-up session stays open then.

Without `--write-up`, `task close` puts away the session of the phase the card is in, as its latest hand-off says:

```sh
ocnus task close my-space ABC-122
```

Until the work starts, that is the write-up session, in the tab named after the card.
Once `task start` has recorded the start, it is the build session, in the task's tab: `task close` ends the build agent with `/exit` and closes that tab the same way.
The task stays as it was, with its folder, its worktrees and its branch, for `task finish` or for you, and the card stays where it is in Linear and in `task log`.
That is why `task start` gives `--write-up`, which keeps `task close` to the write-up session whatever the card's phase: by the time it runs, the card is in its build phase.

The card list's Close runs it with `--detach`, for a card that is Stuck or whose agent's turn has ended, in its write-up phase, for research or in its build phase (see [Tasks: the card list](card-list.md)):

```sh
ocnus task close my-space ABC-122 --detach
```

It makes the same checks, then puts the session away at once when no agent in the tab is working, blocked or has hit an error, so that what goes wrong comes back to the card list.
Otherwise it starts `task close` in herdr-core, as `task start` does, and returns, and herdr-core waits for the turn to end, however long it takes.
When it cannot put the session away, as when a program in the tab reports no status, or herdr-core cannot start the wait, it says why on its error output and exits non-zero, and the tab stays open.
A research card's task stays as it was, unless the card has ended.

With `--task`, it throws away the task of a quick card whose build step handed it back for the full write-up, and puts its build session away (see [Tasks: quick cards](quick-cards.md)):

```sh
ocnus task close my-space ABC-122 --task
```

`task new` starts it so, detached, once it has opened the write-up tab of a card whose latest hand-off is `build` `done, then define`.
It waits for the build agent's turn to end, which is the turn in which it ran `task new`, and ends the agent's Claude session with `/exit`.
Then it removes each of the task's worktrees, deletes the task's branch in each repo and removes the task's folder, and closes the task's tab, the one named after that folder.
It throws away work that is not committed and commits that are not merged, since you chose the full write-up, whose approval starts a new task.
It checks first, before it ends the agent, and changes nothing when a worktree of the task is locked, is not on the task's branch, or is on a branch that has an upstream or is on origin, which may be a pull request's: it says why and exits non-zero, and the task and its tab stay.
It is refused for a card whose build step has not handed it back, since such a card's task holds the work its pull requests come from.
It is refused with `--detach` too, since it waits for the build agent's turn.
It is refused with `--write-up` as well, which keeps `task close` to the tab named after the card.
See [herdr/guide/putting-the-write-up-away.md](../../herdr/guide/putting-the-write-up-away.md).
