# Tasks: `task shells`

Claude Code tells Herdr that its terminal is working for as long as a background shell its session started still runs, even once the agent has ended its turn.
So a card whose agent asked you a question and ended its turn can read as working for hours, and [`task close`](task-close.md) and [`task restart`](task-restart.md), which both wait for the turn to end, wait as long.
[`task log`](task-log.md) and the card list name such a card as `agent still working since it asked` once 10 minutes have gone by since the question (see [Hand-offs](../../herdr/guide/hand-offs/stuck-agents.md)).
`task shells` names what holds it, and ends one shell, and nothing else.

```sh
ocnus task shells <space> <card> [--json]
ocnus task shells <space> <card> --end <pid>
```

The Orchestrate chat runs it for such a card when you ask what is stuck, and ends the shell once you say yes (see [Tasks: the Orchestrate chat](the-orchestrate-chat.md)).

- **It finds the card's agent as `task close` does**, in the tab of the phase the card is in: the tab named after the card until the work starts, then its task's tab.
  The agent is the program in the foreground of that tab's terminal, as herdr-core says.
- **A shell is one of Claude Code's Bash shells under the agent**: a process whose arguments hold `/shell-snapshots/snapshot-`, as Claude Code starts each command of its Bash tool, and that is not under another such shell.
  Anything else the agent runs, such as a process a shell started, or a program that is no shell, is not listed.
- **It lists each shell with its pid, how long it has run and its command**, the one it `eval`s, oldest first.
- **It says whether the agent's turn has ended**, from the [turn hooks](turn-ends.md):
  - **ended**, when the turn file says `stop`, written from that terminal since the card's latest hand-off, or `start`, written from that terminal, since a session takes no turn before its first prompt;
  - **going on**, when it says `go`, written from that terminal, since the agent took a prompt or called a tool after its last stop;
  - **not known**, for anything else, as for a session started without the turn hooks.
- **It says so when no agent runs**: no tab of the card's is open, or its terminal holds only its own shell.
- **`--json` gives one object**: `space`, `card`, `tab`, `terminal`, `turn` (`ended`, `going on` or `not known`, and null with no agent running) and `shells`, a list of `{pid, seconds, for, command}`.

## Ending a shell

`--end <pid>` ends one shell that the list has, and every process under it, and no other process.

- **It sends TERM, then KILL to what still runs 3 seconds later**, as `task close` stops what a session left running once its agent has exited.
  It checks each process's start as well as its pid, so a process given that pid since is never hit.
- **It refuses a pid the list does not have**, such as the agent itself, a process under a shell, or one that is not under the agent at all.
- **It refuses while the agent's turn is known to go on**, since the shell may be the command the agent waits on.
  It ends a shell while the turn has ended, or while that is not known.
- **It says what it stopped**, and exits non-zero, saying so, when something still runs after KILL.

Once the last shell has ended, Claude Code tells Herdr that the terminal is idle.
The card then goes on as for any agent whose turn has ended: the close that parks a card that waits on you puts its session away, and ocnus's watch records its merge once its pull requests have merged.

## In a worktree

A worktree's copy of ocnus runs `task shells <space> <card>` alone or with `--json`, which only read, and refuses `--end`, which ends a process (see [Tasks: working on ocnus itself](working-on-ocnus.md)).
