# Putting the write-up away

Once a card's build phase has started, its write-up session has nothing left to do.
Nor has it once `task start` has held the card for a card that blocks it: all there is to know of a held card is in Linear, its status and its blockers, and the watch opens a new build tab once it starts the card.
One command ends the session and closes its tab.
`task start` runs it itself, so you run it only for a write-up session it left open.
The card list's Close runs it too, with `--detach`, for a card in its write-up phase, or a research card, that is Stuck or whose agent's turn has ended, so that you can put such a session away from its row in Agents (see [The card list](mods/card-list.md#the-card-list)).
A research card's session, in a tab of the same name, has nothing left to do once you have closed the card, so `task handoff` runs the same command the same way once it has recorded the card's end, and the command calls it the research session (see [Research cards](research-cards.md)).
For a research card that has ended, the command also throws away the task `task new` made for it, once the research agent has exited and before it closes the tab, or at once when no tab of the card's is open.

```sh
ocnus task close <space> <card> [--detach]
```

- **`task start` runs it detached**, as `hc run --bg --no-parent --rm --name ocnus-close-<card> -- ocnus task close <space> <card>`, with the card in lower case in the name, as `ocnus-close-abc-122`, in the space's folder, once the build tab is open, or once it has held the card and said so.
  A `task start` that stops for any other reason starts none.
  Its terminal has none of ocnus's or Herdr's labels, so the Herdr app shows no tab for it and `host` counts no agent for it, and `--rm` removes it once it has ended.
  It is not a child of the tab it was started from, so it goes on when that tab closes.
  When an `ocnus-close-<card>` terminal is already waiting, hc refuses the name, and `task start` says one is already waiting.
  When it cannot be started, a note says so: close the tab yourself then.
- **It finds the card's write-up tab** as `task log` finds a card's agent (see [Hand-offs](hand-offs/stuck-agents.md)): the tab named after the card, among the terminals in herdr-core labelled `ocnus.space=<space>` and `ocnus.tab=<card>`, and among the app's tabs in the space's folder while the app is open.
  With no such tab open, it says there is nothing to put away.
  Another space's tab of the same name is not the card's.
- **It waits for the agent's turn to end.**
  For each terminal in the tab, it reads what hc says the program is doing.
  While the agent is working, it waits with `hc wait`.
  While it is blocked on a person or hit an error, it checks every 5 seconds.
  It waits however long that takes.
- **Then it ends the session with `/exit`**, sent with `hc send`, and checks every second, for up to 30 seconds, until the tab's own shell is back in the foreground with no status.
  The tab's command is the login-shell wrapper that `task new` gives it, so a shell is left there once the agent exits.
- **Then it closes the tab**, as `task finish` closes a task's: with the app open, the tab named after the card, with `tab.close`; then, with the app open or closed, each terminal still labelled for it in herdr-core, with `hc kill`, which covers a tab the app shows under another name.
  Opening the app after that shows no tab for it.
- **The clean exit archives the session in the Claude app.**
  With Remote Control on, Claude Code archives its session in the Claude app's list as it exits.
  `hc kill` hangs up and then escalates, which can skip that, so it never ends a live agent: when the agent has not exited 30 seconds after `/exit`, or a terminal in the tab runs a program that reports no status, or that hc cannot answer for, it ends nothing and leaves the tab open, saying so, and exits non-zero.
  The session's transcript is not touched, so `claude --resume` still opens it.
- **Only the card's own write-up tab** is put away.
  The build tab, other cards' write-up tabs and the terminal `task start` was run in stay open.
- **With `--detach`, it waits for nothing**, as the card list's Close runs it, since Herdr gives a mod's command 10 minutes at most and a turn can last longer.
  It makes the same checks first, and stops where they stop.
  When no agent in the tab is working, blocked or has hit an error, it puts the session away at once, in the same run, as above, but fails, leaving the tab open, when an agent has begun a turn since it checked.
  Otherwise it starts `task close` detached, as `task start` does, says so and exits 0, and herdr-core waits for the turn to end, however long that takes.
  While it waits, the card's `closing` is `true` in `task log <space> --json`, and Close reads Closing… (see [Hand-offs](hand-offs/stuck-agents.md)).
  When an `ocnus-close-<card>` terminal is already waiting, it says so and starts nothing more.
  When herdr-core cannot start it, it says why and exits non-zero.
  Whatever stops it, it says on its error output, in its own words, which the card list shows in a notification.
- **It refuses to run in the write-up tab itself** (`$HC_TERMINAL_ID` is one of its terminals), where it would wait on its own turn.
  It changes nothing then.
- **It needs `jq` and `hc`**, and stops before it changes anything without either, or when neither herdr-core nor the app can list the space's tabs.
  It changes no file on the machine, but for the task of a research card that has ended, which it throws away.
