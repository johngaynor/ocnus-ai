# Tasks: `task brief`

To catch up on a card's agent without going to its tab, ask for its brief: the one the `brief` skill gives in the tab, with the original task, what has happened so far and what the agent is doing now, in no more than five lines.

```sh
ocnus task brief my-space ABC-122
```

It leaves the agent alone.
`task new` and `task build` give `claude` the ID of the session they start it in, and record it as the card's, so `claude` makes the brief in a copy of the card's newest session: its build agent's once `task build` has started one, the one started last, or else its write-up agent's.
The copy has no tools and is never saved, and nothing is sent to the agent's tab, so an agent in the middle of a turn keeps working, and a question it is waiting on, in a hand-off or on a permission prompt, stays unanswered.
The brief says what the agent was doing or asking when the copy was made.
It is given whatever the agent is doing, with its tab open or closed, and once the card has merged and its task is finished, for as long as Claude Code keeps the session's transcript.

A new brief is a model call, so it runs on `haiku` at low effort, since it reads the agent's whole conversation (`OCNUS_BRIEF_MODEL` picks another model), and it is paid for as the agents are: on your Claude subscription, or on the saved Anthropic key when `ocnus billing` is on `api`, where it stops before the call with no key saved.
So ocnus keeps the last brief of each card.
Asked again before another hand-off is recorded for the card, or another agent is started on it, it gives the kept one, saying when it was made, and makes no model call.
`--refresh` makes a new one.
`--json` gives the brief as one line for programs, with when it was made and whether it is the kept one.

A card gets no brief when no session of its agent is recorded, as when no agent was started on it, or only before ocnus recorded sessions, when its agent runs in another harness, and when Claude Code no longer keeps the session's transcript.
The command then says why and exits non-zero, as it does when Claude Code could not make the brief.

## In detail

- **`task brief` gives the brief of a card's agent, without a word to it.**

  ```sh
  ocnus task brief <space> <card> [--json] [--refresh]
  ```

  The card's newest session, its latest row in `sessions`, is the agent's: `claude` makes the brief in a copy of it, as `claude -p --resume=<ID> --fork-session --no-session-persistence --tools= --strict-mcp-config --model=haiku --effort=low --output-format=json`, run in the space's folder, where it finds the session whatever folder the agent ran in, the task's included once `task finish` has removed it.
  The copy is a session of its own, with no MCP servers either, so the agent's transcript is left as it was too.
  Its prompt, on stdin, starts `/brief ocnus task brief <space> <card>`, which the `brief` skill's section for such a copy reads, then what the agent would read for a brief in its tab, read by ocnus: `task log <space> <card>`, `ocnus linear read` for the card and for its parent, and `git log --oneline <default branch>..HEAD` in each of the task's worktrees while its folder is there.
  A part that cannot be read says why, and the brief is still made.
  `claude` starts as the agents do, without `ANTHROPIC_API_KEY` and `ANTHROPIC_AUTH_TOKEN`, with the `apiKeyHelper` on `api` (see [Setting up a machine: billing](../setting-up/billing.md)), and without the variables of a Claude Code session that ran the command.
  ocnus takes the text after `**Task:**`, `**So far:**` and `**Now:**` out of the answer, each part one line, and drops what comes before Task and after Now's line, such as the agent's question asked again.
  It keeps the card's last brief in the store's `briefs` table, with the hand-off and the session it was made at; a brief that cannot be kept is still given, with a note.
  In words it prints a line naming the card, its agent's phase, when the brief was made and whether it is the kept one, then `Task:`, `So far:` and `Now:`, a line each.
  `--json` prints one line, with `space`, `card`, `phase` (`write-up` or `build`), `session`, the session's ID, `at`, when the brief was made, in UTC as `task log --json` gives times, `kept`, true for the kept brief, `task`, `so_far`, `now` and `why`.
  With no brief, `task`, `so_far`, `now` and `at` are null, `why` says why, and the command exits 1, as it does in words, with the reason on stderr.
  Besides the reasons above, and billing on `api` with no key saved, it gives none when the `brief` skill is not installed, when `OCNUS_BRIEF_MODEL` is not a model, and when Claude Code could not make it: when `claude` exits non-zero, marks its answer as an error or gives no brief with all three parts, with what it said.
  Each of them but the last is found before any model call.
  A worktree's copy of ocnus refuses `task brief`, since it is a model call and keeps the brief.
