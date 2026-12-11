# Tasks: `task screen`

`task screen` prints what a card's agent's terminal shows now, as text, as you would see it in the card's tab in Herdr.
The web page's view of a card shows it, so that you can follow the agent away from the Mac (see [Tasks: the web page](the-web-page.md)).

```sh
ocnus task screen <space> <card> [--json]
```

- **It finds the card's agent as [`task shells`](task-shells.md) does**, in the tab of the phase the card is in: the tab named after the card until the work starts, then its task's tab.
  The agent's terminal is the one whose status Herdr shows for the tab, or, with none reporting a status, its first live one.
- **It reads the screen with `hc read`**, which gives Herdr's own text of it, with no escape sequences and none of the history above it.
  Any control character left in it but a tab and a line break is left out, so it is text whatever the program in the terminal drew.
- **It says where the agent is and what it is doing**, as [`task log`](task-log.md) reads it from Herdr: whether it is idle, working, blocked and waiting on you, done with its turn or stopped on an error, or that Herdr cannot tell, then prints the screen as it is.
- **It reads no screen when no agent runs**: no tab of the card's is open, as for a parked card, or its terminals hold their own shell alone, as once the agent has exited.
  It says so, and exits 0.
- **`--json` gives one object**: `space`, `card`, `tab`, `terminal`, `seen` and `text`.
  `seen` is what Herdr says the agent is doing: `idle`, `done`, `working`, `blocked`, `error` or `unknown`, or `closed` or `none` when no agent runs.
  `tab`, `terminal` and `text` are null when no agent runs.
- **It exits non-zero, saying why**, when hc is not installed, Herdr cannot list the space's tabs, or hc cannot read the screen, as when the terminal has closed since its tab was read.

It only reads: it types nothing into the tab and changes nothing.
A terminal can show what nothing else of ocnus shows, such as a file's contents or a command's output, so the web page's server gives it only to the Mac's own Tailscale login, or to the Mac itself (see [Tasks: the web page](the-web-page.md)).

## In a worktree

A worktree's copy of ocnus runs `task screen <space> <card>`, alone or with `--json`, since it only reads (see [Tasks: working on ocnus itself](working-on-ocnus.md)).
