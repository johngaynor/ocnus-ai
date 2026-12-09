# Tasks: the subagent hooks

A card's agent may start a subagent in the background and end its own turn while it runs, as the review step does with its defect pass.
Claude Code tells hc that the agent's terminal is working for as long as such a subagent runs, so the card showed as Working, with nothing to say that it only waited, or on what.
The subagent hooks tell ocnus which subagents an agent runs, and whether its own turn has ended while they do, so that `task log` and the card list can say so.

## What the hooks write

Every agent that `task new`, `task build`, `task resume` and `task restart` start is given Claude Code hooks, in the same `--settings=` as the [turn hooks](turn-ends.md), whether the host is recorded or not.
Each runs `cli/agent-mark`, which writes in the card's folder for its phase, `~/.config/ocnus/subagents/<space>/<card>.<phase>`.
The phase is `write-up` or `build`, and a research card's agent writes the `write-up` folder.
Each file is one line, with the time in whole seconds since 1970 and the herdr-core terminal the agent runs in, from `$HC_TERMINAL_ID`:

- **`agent.<id>`**, written as a subagent starts, with its type first, as `ocnus-defects 1796745600 t7`, and removed as that subagent ends.
- **`turn`**, the agent's own turn: `go` as a session starts or is continued and as the agent takes a prompt, and `stop` as its turn ends, or ends on an error.

As a session starts or is continued, the hooks remove every `agent.<id>` and write `go`, since no subagent of an earlier session runs on in it.
A session that goes on after `/clear` or a compaction keeps them, since its subagents go on too.
The folder's `turn` is not the turn hooks' file: a background subagent's tool calls fire the session's hook before each tool call too, which writes `go` there, and Claude Code fires no prompt or stop hook for a subagent.
The hook reads what Claude Code gives it only as a subagent starts or ends, which holds no prompt.
It keeps only the subagent's id, when it is letters, digits, `_` and `-` alone, and its type, or `subagent` for a type that holds anything but letters, digits, `.`, `_`, `:` and `-`.
The terminal is left out when `$HC_TERMINAL_ID` is not set, or holds anything but the letters, digits and `.`, `_`, `/` and `-` of a terminal's address.
It prints nothing, always exits 0, and writes nothing once the card's folder has gone: `task new` and `task build` make it as they start the agent.

## Delegating

While a step is under way, a card's agent is delegating when all of these hold:

- hc says the agent in the tab the card's agent is looked for in is working.
- The folder's `turn` says `stop`, written from that agent's terminal, at or after the time of the card's latest hand-off, and no earlier than hc says that terminal's status last changed, as the turn hooks' file is read (see [When a turn has ended](turn-ends.md#when-a-turn-has-ended)).
- The folder holds a record of a subagent started from that terminal.

`task log` then says `running` and the subagents' types in place of where the card stands, with how long they have run, from when the first of them started:

```
ABC-122    running general-purpose, ocnus-defects ×2   for 5m 12s, 1.2M tokens, ≈$2.10 at API prices
```

Each type comes once, in the order they started, with `×2` after a type that runs twice.
The card's own log ends with the same, as `now: running ocnus-defects, for 3m 05s`.
With `--json`, its `agent` has the state `delegating`, with that `label`, `for` and `seconds`.
The card list shows the card as Delegating, in Working's colour and at Working's place in the order of need, with the label under its title and the time at the end of its row, and with no Close, as a Working card has none (see [The card list](../../herdr/guide/mods/card-list.md#the-card-list)).
The Step counts section marks it working, the Steps and Cards panels do not mark it as stuck, and the Orchestrate chat does not name it as stuck (see [Hand-offs: stuck and stopped agents](../../herdr/guide/hand-offs/stuck-agents.md)).

Anything else shows as it did before the hooks:

- No record left, as once its subagents have ended: Working while the agent carries on, and Stuck, as `agent stopped without handing off`, once hc says its turn has ended.
- The tab closed, or its shell back in the foreground, with records left by a session that has gone: Stuck, as `agent not running`.
- A `turn` that says `go`, as once the agent has taken a prompt, or a `stop` older than the card's latest hand-off, written from another terminal, or older than hc's last change of that terminal's status: Working.
- Records written from another terminal alone: Working.
- A subagent that runs while the agent's turn goes on, as one in the foreground does: Working.
- No folder, as for a session started before the hooks were given, or in a harness other than `claude`: Working.

## Past 30 minutes

A subagent that hangs would keep its card Delegating for as long as it ran, so nothing would show the stall.
So once the first of the subagents an agent waits on has run for 30 minutes, by when it started, the card is stuck instead, with all else as for delegating:

```
ABC-122    subagent running for over 30 minutes: ocnus-defects   for 31m 05s, 1.2M tokens, ≈$2.10 at API prices
```

The card's own log ends with the same, as `now: subagent running for over 30 minutes: ocnus-defects, for 31m 05s`.
With `--json`, its `agent` has the state `overdue`.
The card list shows the card as Stuck, with Close, the Step counts section marks it stuck, the Steps and Cards panels mark it as stuck, and the Orchestrate chat names it as stuck.
Its Close, as any `task close` of its session, puts the session away at once, ending the subagent with it, as for an agent whose turn has ended, though hc says the agent is working and the subagent's tool calls write `go` in the turn hooks' file for as long as it hangs (see [Tasks: `task close`](task-close.md)).

## What it cannot see

- A subagent that hangs, for its first 30 minutes, while its card shows as Delegating.
- The sessions that were started before the hooks were given, until they are started again.

The hooks need `perl`, which macOS ships.
On a machine without it, an agent starts without them, and its card shows as it did before them.
