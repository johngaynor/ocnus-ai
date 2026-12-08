# Hand-offs: Claude Code sessions

- **The store records each agent's Claude Code session.**
  `task new` and `task build` choose the ID of the session they start `claude` in, give it as `--session-id=<ID>`, the last flag before the first message, and record it, with the card, its phase (`write-up` or `build`) and the harness, in the store's `sessions` table, which the first such start makes.
  A build agent started again gets a session of its own, and a row.
  Another harness gets no flag, and its row has no session.
  A session that cannot be recorded, with no `sqlite3` or a store that cannot be written, is a note, and the agent starts all the same.
  `task build --continue` continues the card's newest build session by its ID, with `--resume=<ID>`, while Claude Code keeps its transcript, and records no row; with none recorded it is given `--continue`, as before.
  `task resume` continues the card's newest session of the phase it is in the same way, its write-up session or its build session, in the card's tab, which it opens again, and records no row; with none recorded, or with its transcript gone, it refuses (see [Tasks: `task resume`](../../../guide/tasks/task-resume.md)).
  `task restart` ends the card's session of the phase it is in and starts a fresh one in its tab, which records a row of its own, so that the fresh session is the newest of its phase, and the old one's transcript is kept (see [Tasks: `task restart`](../../../guide/tasks/task-restart.md)).
  `task log <space> <card> --json` gives the card's `sessions`, oldest first, each with its `session` ID, its `phase` and `at`, when it was started, for the rows that have a session: `[]` for a card with none, with no store, and for a store made before sessions were, which `task log` leaves as it is.
  The list with no card has none.
- **Each session notes the profile it started on.**
  A row's `profile` is the SHA-256 of the phase profile's file in `~/.claude/agents` as the agent starts on it: `ocnus-write-up.md`, `ocnus-research.md` for a research card, or `ocnus-build.md`.
  The first start that records it gives a store made before it the column.
  `task build --continue` and `task resume` set the row of the session they continue to the hash of the profile as it is then, since `claude` starts on it again, and `task restart` records its fresh session with the hash of the profile it starts on.
  Another harness, which starts with no profile, is recorded with none.
  `task log` marks a card out of date while an agent is in its tab, the newest session of the phase it is in holds a hash other than the one its profile has now, and `task restart` would start it afresh (see [Tasks: `task log`](../../../guide/tasks/task-log.md)).
  The hash is of the profile's text, so a profile written again as it was, as npm writes every file at each `ocnus update`, marks nothing.
  A row with no hash, recorded before ocnus recorded it, is never marked, and `task log` adds no column to a store it reads.
