# Hand-offs: `task brief`

- **`task brief` gives the brief of a card's agent, without a word to it.**

  ```sh
  ocnus task brief <space> <card> [--json] [--refresh]
  ```

  The card's newest session, its latest row in `sessions`, is the agent's: `claude` makes the brief in a copy of it, as `claude -p --resume=<ID> --fork-session --no-session-persistence --tools= --strict-mcp-config --model=haiku --effort=low --output-format=json`, run in the space's folder, where it finds the session whatever folder the agent ran in, the task's included once `task finish` has removed it.
  The copy is a session of its own that is never saved, with no tools and no MCP servers, so the agent's transcript and its tab are left as they were.
  Its prompt, on stdin, starts `/brief ocnus task brief <space> <card>`, which the `brief` skill's section for such a copy reads, then what the agent would read for a brief in its tab, read by ocnus: `task log <space> <card>`, `ocnus linear read` for the card and for its parent, and `git log --oneline <default branch>..HEAD` in each of the task's worktrees while its folder is there.
  A part that cannot be read says why, and the brief is still made.
  `claude` starts as the agents do, without `ANTHROPIC_API_KEY` and `ANTHROPIC_AUTH_TOKEN`, with the `apiKeyHelper` on `api` (see [Billing](../../README.md#billing)), and without the variables of a Claude Code session that ran the command.
  `OCNUS_BRIEF_MODEL` names another model.
  ocnus takes the text after `**Task:**`, `**So far:**` and `**Now:**` out of the answer, each part one line, and drops what comes before Task and after Now's line, such as the agent's question asked again.
  It keeps the card's last brief in the store's `briefs` table, with the hand-off and the session it was made at, and gives it again, with no model call, until the card has another hand-off or another agent, or `--refresh` is given; a brief that cannot be kept is still given, with a note.
  In words it prints a line naming the card, its agent's phase, when the brief was made and whether it is the kept one, then `Task:`, `So far:` and `Now:`, a line each.
  `--json` prints one line, with `space`, `card`, `phase` (`write-up` or `build`), `session`, the session's ID, `at`, when the brief was made, in UTC as `task log --json` gives times, `kept`, true for the kept brief, `task`, `so_far`, `now` and `why`.
  With no brief, `task`, `so_far`, `now` and `at` are null, `why` says why, and the command exits 1, as it does in words, with the reason on stderr: no session of the card's agent is recorded, its agent runs in another harness, Claude Code no longer keeps the session's transcript, the `brief` skill is not installed, billing is on `api` with no key saved, `OCNUS_BRIEF_MODEL` is not a model, or Claude Code could not make it, when `claude` exits non-zero, marks its answer as an error or gives no brief with all three parts, with what it said.
  Each of them but the last is found before any model call.
  A worktree's copy of ocnus refuses `task brief`, since it is a model call and keeps the brief.
