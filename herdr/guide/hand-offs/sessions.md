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
