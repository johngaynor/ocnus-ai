# Tasks: the turn hooks

ocnus waits for an agent's turn to end before it puts the agent's session away, as when it parks a card whose agent has asked you something (see [Tasks: `task close`](task-close.md)).
It reads what hc says the agent is doing, and Claude Code tells hc that its terminal is working for as long as a background shell its session started still runs, even once the agent has ended its turn.
So a card whose agent asked you something and then ended its turn, with such a shell left running, was never parked: the close that parks it waited on a turn that had already ended, for as long as the shell ran.
The turn hooks tell ocnus when the turn has ended, whatever hc says.

## What the hooks write

Every agent that `task new`, `task build`, `task resume` and `task restart` start is given Claude Code hooks, in the same `--settings=` as the hook behind its [permission prompts](permission-prompts.md) and the [rules hook](rules-hook.md), whether the host is recorded or not.
Each runs `cli/turn-mark`, which writes one line to the turn file of the card's phase, `~/.config/ocnus/turns/<space>/<card>.<phase>`, in place of what was there.
The phase is `write-up` or `build`, and a researched card's agent writes the `write-up` file.
The line is a mark, the time in whole seconds since 1970, and the herdr-core terminal the agent runs in, from `$HC_TERMINAL_ID`, as `stop 1796745600 t7`:

- **`go`**, when a session starts or is continued, when the agent takes a prompt, and before each tool call, as when a turn starts without a prompt.
- **`stop`**, when a turn ends, or ends on an error.

Claude Code ends the turn when the agent has written its reply, whatever shell it left running, so the file says `stop` while hc still says working.
The terminal is left out when `$HC_TERMINAL_ID` is not set, or holds anything but the letters, digits and `.`, `_`, `/` and `-` of a terminal's address.
The hook never reads what Claude Code gives it on its standard input, such as the prompt or what a tool was called with, prints nothing, and always exits 0, so that it never stops a tool call.
It writes nothing once the space's folder of turn files has gone, and makes no folder: `task new` and `task build` make it as they start the agent.

## When a turn has ended

The turn of the agent in a terminal of the card's tab has ended when the turn file of the session's phase says `stop`, written from that terminal, at or after the time of the card's latest hand-off, and no earlier than hc says that terminal's status last changed.
The agent has then ended a turn after it recorded where the card is, as its `needs-human` hand-off, and has taken no prompt and called no tool since, and no other program has started in its terminal since.
The merge that ocnus's watch records does not count as the card's latest hand-off here, since no turn of the agent's follows it.
`task close` and `task restart` read that terminal, which hc says is working, as one whose turn has ended:

- The close that parks a card sends `/exit` and closes the tab, as it does once hc says the agent is idle.
  It looks again each time `hc wait` comes back: when hc says the turn has ended, and otherwise once hc's `wait_timeout` has passed, 3 minutes unless you set another.
- The card list's Close puts the session away at once, without leaving a wait to herdr-core.
- `task restart` ends the session with `/exit`, then starts the fresh one, as it does once hc says the agent is idle.

While the card waits on its agent's question, or on the pull request below, as `pr waiting`, every other part of ocnus that looks in the card's tab reads that terminal as idle too:

- ocnus's watch on the merges records the merge of a card whose pull requests have all merged, ends the agent with `/exit` and finishes its task (see [Tasks: ocnus's watch on the merges](merge-watch.md)).
- `task log` and the card list show the card waiting on you, as with an agent idle in its tab, never as an agent still working since it asked, and its row has Close (see [Hand-offs](../../herdr/guide/hand-offs/stuck-agents.md)).
- `task answer` types your answer into that terminal, and counts it as taken once the turn file no longer says the turn has ended.
- The stack pass and the watch's wake for a pull request closed without merging or in conflict send their message to that terminal.
- `task resume` leaves the session as it is, since its agent still runs in its tab.

Anything else is a turn that goes on, which is waited on as before:

- A file that says `go`, as for an agent running a command in the foreground after its hand-off.
- A `stop` older than the card's latest hand-off, as for an agent still writing its reply after its hand-off.
- A `stop` written from another terminal, or from none, as for a second agent in the card's tab, which the file does not speak for.
- A `stop` older than hc's last change of the terminal's status, as for a session started there since without the hooks, such as with a plain `claude --resume`.
- No file, as for a session started before the hooks were given, or in a harness other than `claude`.
- A file `cli/turn-mark` did not write, or the hand-off store not there.

Outside `task close` and `task restart`, a card under way on a step is read as hc says, so an agent that ended its turn to wait for a command it started in the background, which Claude Code wakes it from once the command ends, is still working.

## What it cannot see

- The sessions that were started before the hooks were given, until they are started again.
  The card list shows such a card as Stuck once it still reads as working 10 minutes after its agent asked (see [Hand-offs](../../herdr/guide/hand-offs/stuck-agents.md)).
- The shell itself.
  The hooks only tell that the turn has ended, and stop nothing.
  Once the session is put away, by `task close` or by ocnus's watch as it finishes a merged card's task, the shell is stopped (see [Tasks: `task close`](task-close.md)).

The hooks need `perl`, which macOS ships.
On a machine without it, an agent starts without the hooks, and a close waits on it as before.
