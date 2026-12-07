# Recording the host: each wait on the model

- **Each wait on the model.**
  The `awk` that splits each agent's time (see [Recording the host: each agent's time, split in three](time-splits.md)) also gives each wait on the model that ended in the reading's seconds, after the reading before and by this one.
  A wait starts as the agent comes to wait on the model, with a `prompt`, or a `post` that leaves no tool running, and ends as it stops waiting, with a `pre`, an `ask`, a `start` or a `stop`.
  As the file is replayed from its start, a wait that began before the reading keeps its real start, and one that spans readings is written once, by the reading it ends in.
  One that ends where no reading is taken, as while the machine sleeps, or has not ended by the last reading, as when the agent's tab is closed while it waits, is not written.
  Its work is the split's.

  Each wait is a row of the table `model_waits`, in the same transaction as its reading:

  | Column | What it holds |
  |---|---|
  | `card`, `phase`, `step` | The agent's work, as its split names it |
  | `started`, `ended` | When the wait started and ended, in seconds since 1970, to the millisecond |
