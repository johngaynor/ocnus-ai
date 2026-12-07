# Recording the host: nothing starts with the machine

- **Nothing starts with the machine.**
  No launchd agent, login item or cron job starts the recorder, and its terminal has no `--keep`, so nothing brings it back after a restart.
  It starts again with the next agent.
  (The launchd agent that `install` writes wakes only ocnus's watch on the merges.)
