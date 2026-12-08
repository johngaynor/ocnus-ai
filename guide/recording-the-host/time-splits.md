# Recording the host: each agent's time, split in three

- **Each agent's time, split in three.**
  While recording is on, `task new` and `task build` start `claude` with Claude Code hooks in `--settings=`, which mark the agent's time, for the first start and for `task build --continue`.
  They are in the one `--settings=` that holds the agent's `statusLine` (see [The Usage section](../../herdr/guide/mods/usage.md#the-usage-section)), and on `api` its `apiKeyHelper` too.
  Each hook runs `cli/host-mark <mark> <file>`, which appends one line, `<mark> <time>`, to the file, with the time in seconds since 1970, to the millisecond, from `perl`'s `Time::HiRes`.
  The file is `~/.config/ocnus/host/marks/<space>/<card>.<phase>`, one for each card's phase, which every session of that phase appends to; the space's folder is made with the flag.
  Another harness gets no hooks, and neither does an agent while recording is off or with no `perl`.

  | Mark | Claude Code's hooks | What follows it |
  |---|---|---|
  | `start` | `SessionStart`, as the session starts or is continued | The rest, with no tool running |
  | `prompt` | `UserPromptSubmit` | Waiting on the model, with no tool running |
  | `pre` | `PreToolUse` | On the host, while one tool or more runs |
  | `post` | `PostToolUse`, `PostToolUseFailure` | Waiting on the model, once no tool runs |
  | `ask` | `PermissionRequest` | The rest, until the next tool's end: the human is asked |
  | `stop` | `Stop`, `StopFailure`, `SessionEnd` | The rest, with no tool running |

  - **`host-mark` holds nothing of the work.**
    It never reads its stdin, where Claude Code gives a hook the prompt, the reply, or what a tool was called with and gave back, so none of it can reach the file.
    It prints nothing, since what a `SessionStart` or `UserPromptSubmit` hook prints goes into the agent's context, and it always exits 0, since a `PreToolUse` hook that exits 2 stops the tool.
    It writes only while the file's folder is there, so after `host off` it writes nothing, and only the six marks above.
    One run takes about 10 ms.
  - **The split.**
    With each reading, for each terminal whose agent is open and has a card and a phase, one `awk` replays that phase's marks file from its start, so the recorder keeps nothing between readings, and splits the seconds the reading covers.
    Each `pre` raises a count of tools running, and each `post` lowers it, never below 0: while it is above 0, the agent is on the host.
    At 0, from a `post` or a `prompt`, it waits on the model.
    An `ask` is the rest until the next tool's end, and `start` and `stop` are the rest.
    A `prompt`, `start` or `stop` puts the count at 0, so a session ended in the middle of a tool leaves none running.
    The step is the share's, and the rest is the reading's seconds less the other two, so the three add up to the time the agent was open.
    An agent with no marks file, as one started in another harness or while recording was off, has no split, nor does a tab that holds its shell alone.
  - **Known limits.**
    No hook marks a permission being given, so a tool that asked for one is the rest from the ask to its end.
    Auto mode's check on a tool call counts as time on the host, and so does all the time a subagent works, which is one tool call of its agent's.
    A tool whose end is never marked counts as on the host until the next `prompt`, `start` or `stop`.

  Each split is a row of the table `splits`:

  | Column | What it holds |
  |---|---|
  | `at` | The `at` of its reading |
  | `card`, `phase`, `step` | The agent's work, as its share names it |
  | `host_secs` | The seconds of the reading the agent was on the host, to the millisecond |
  | `model_secs` | The seconds of the reading it waited on the model, to the millisecond |
