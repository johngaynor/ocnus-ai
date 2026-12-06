# Tasks: `task close`

Once the build tab is open, `task start` puts the card's write-up session away, so finished write-up sessions do not pile up.
For a sub-issue it is the session of the card it was sliced from, whose tab it was written up in.
It starts `task close` for that card in herdr-core, detached, with no tab:

```sh
ocnus task close my-space ABC-122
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
See [herdr/guide/putting-the-write-up-away.md](../../herdr/guide/putting-the-write-up-away.md).
