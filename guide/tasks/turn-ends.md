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

- **`start`**, when a session starts, is continued or is cleared, before it has taken a prompt.
- **`go`**, when the agent takes a prompt, and when a session is compacted, which may be in the middle of a turn.
- **`pre`**, before each tool call, as when a turn starts without a prompt, Claude Code's `PreToolUse` hook, which writes `go`, as above, so that everything here reads it so.
  It also adds a line to `<card>.<phase>.tools` beside the turn file: `pre`, then the same time and terminal, as `pre 1796745600 t7`.
- **`post`**, when a tool call ends, Claude Code's `PostToolUse` hook, or fails, `PostToolUseFailure`.
  It adds `post`, the time and the terminal to the `.tools` file, as `post 1796745612 t7`, and leaves the turn file as it was.
- **`batch`**, once every tool call of a batch has ended, failed or been denied, before Claude Code calls the model again, its `PostToolBatch` hook, which writes `go`, as above.
  It also adds `batch`, the time and the terminal to the `.tools` file, as `batch 1796745613 t7`.
  A subagent's batch adds no line, since the main thread's tools may still run then: Claude Code gives the hook an `agent_id` on its standard input only in a subagent.
- **`stop`**, when a turn ends.
- **`fail`**, when a turn ends on an API error, Claude Code's `StopFailure` hook, which writes `stop`, as above, so that everything here reads the turn as ended.
  Beside the turn file it writes `<card>.<phase>.error`, the error's type, then the same time and terminal, as `server_error 1796745600 t7`, which ocnus's watch reads to retry the agent (see [Tasks: retrying an agent that hit an error](retries.md)).
  The type is the `error` field of what Claude Code gives the hook on its standard input, and `unknown` when there is none or it is not a word of lower-case letters and underscores.
  A `stop` removes the `.error` file, and the count of retries beside it, `<card>.<phase>.retries`.

`start`, `go`, `stop` and `fail` remove the `.tools` file, since no tool of the session's runs as it starts, as it takes a prompt, or once its turn has ended.
Each `pre`, `post` and `batch` line is added with one write, so two tool calls that end at once never mix their lines.
A tool of a terminal runs while that terminal's `pre` lines outnumber its `post` lines, counted in order and never below none, so that tool calls made side by side count each, whichever ends first.
A `batch` line of the terminal's sets its count back to none, since a tool call that a hook, a rule or you deny gets no `post`.
That tells an agent waiting on a long command, a test run or a subagent in the foreground from one whose call to the model has stopped, which [`task log`](task-log.md) shows as hung.

Claude Code ends the turn when the agent has written its reply, whatever shell it left running, so the file says `stop` while hc still says working.
The terminal is left out when `$HC_TERMINAL_ID` is not set, or holds anything but the letters, digits and `.`, `_`, `/` and `-` of a terminal's address.
The hook never reads what Claude Code gives it on its standard input, such as the prompt, what a tool was called with or what it gave back, but for the error's type at `fail` and whether an `agent_id` is there at `batch`, and keeps nothing else of it.
It prints nothing, and always exits 0, so that it never stops a tool call.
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

Once it has sent `/exit`, a close, a restart, a handover or ocnus's watch counts a turn begun on it only from a `go` written from that terminal since it was sent, in place of the line the file held just before, as by an agent that took `/exit` as a message, since hc says the agent started on `/exit` while such a shell runs, and while Claude Code asks whether to stop it.
It reads that `go` from the [subagent hooks](subagents.md)' turn file where the session has one, since a background subagent's tool calls write `go` into this file too.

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

## An agent that reports no status

Herdr may report no status at all for a card's Claude Code agent, as it did for LAB-467's once its session was continued in its tab with `--resume` and no prompt: the tab's title showed Claude Code idle, but hc said nothing of it.
Such a terminal used to read as a program whose doing is not known, so `task answer`, Needs you, `task restart` and `task close` refused the card, and the only way on was to type into the tab.
The turn hooks tell such an agent apart from any other program in the tab.
The agent in a terminal of the card's tab is at rest when all of these hold:

- hc reports no status for the terminal, and a program other than its own shell is in its foreground.
- That program's command line, as hc gives it, carries the card's turn hooks for the session's phase: a `--settings=` whose `Stop` hook writes the card's turn file.
- The turn file says `start` or `stop`, written from that terminal, at or after the time of the card's latest hand-off.

Then the terminal reads as one whose agent is idle:

- `task answer`, and so Needs you, types the answer into it, and the answer counts as taken once hc says the agent is working, or once the turn file says `go`, written from that terminal since the answer was sent (see [Tasks: `task answer`](task-answer.md)).
- `task restart` ends the session with `/exit`, then starts the fresh one, whatever the step, as `task close` does (see [Tasks: `task restart`](task-restart.md)).
- `task close`, and so the card list's Close, ends the session with `/exit` and closes the tab (see [Tasks: `task close`](task-close.md)).
- `task log` and the card list read it as idle, as they read an agent that reports idle.
  With a step under way, a `stop` is no rest, as for an agent hc says is working, so the card is neither stopped nor offered Close: its agent can't be read, as for any program that reports no status (see [Tasks: `task log`](task-log.md)).
  A `start` is rest whatever the step, since the session has taken no prompt since it began.
- [ocnus's watch on the merges](merge-watch.md) records the card's merge and finishes its task, ending the session with `/exit`, and wakes it for a pull request closed or in conflict.

Anything else in such a terminal is still not known, and each of them refuses it, types nothing into it and ends nothing:

- A program whose command line lacks the card's turn hooks, such as an editor or a command you run in the tab, whatever the turn file says.
- A `claude` given another card's turn hooks, or those of the card's other phase.
- A turn file that says `go`, as in a turn, or whose mark was written from another terminal, or is older than the card's latest hand-off.
- No turn file, as for a session started before the `start` mark was given, until it is started again.

## What it cannot see

- The sessions that were started before the hooks were given, until they are started again.
  The card list shows such a card as Stuck once it still reads as working 10 minutes after its agent asked (see [Hand-offs](../../herdr/guide/hand-offs/stuck-agents.md)).
- The shell itself.
  The hooks only tell that the turn has ended, and stop nothing.
  Once the session is put away, by `task close` or by ocnus's watch as it finishes a merged card's task, the shell is stopped (see [Tasks: `task close`](task-close.md)).

The hooks need `perl`, which macOS ships.
On a machine without it, an agent starts without the hooks, and a close waits on it as before.
