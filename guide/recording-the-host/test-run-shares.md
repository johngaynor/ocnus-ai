# Recording the host: each test run's share

- **Each test run's share.**
  With each reading go the shares of the test runs going then, one each.
  The recorder reads the test runs with no end from `test_runs` before it walks the processes, and a run's share is the CPU and memory of its job and every process under it, worked out as a terminal's share is.
  A process is under the first run that reaches it, and only a process under a terminal counts, so a run's share is part of its agent's share, never beside it, and a run with no process under a terminal has no share.
  A process that exited counts once: its time is taken away again from the run only when the process that waited for it is in that run.
  - **The rest of a run that ended.**
    A run that ends between two readings used CPU after the first of them, and by the second none of its processes is left to show it.
    So the reading after its end gives it the rest: the CPU its row says it used, less what the readings counted of it, never below 0, with the most memory it held at once as its memory.
    It gets the rest once, and a run that starts and ends between two readings gets all its CPU that way.
    A run that was going at the reading before with nothing counted of it, as one under no terminal, gets no rest.
  - **What was counted** of each run going is kept in the recorder's sample file until the next reading, as numbers: what the readings gave it, on top of what its processes had used by the first sample that saw them, when that gave no reading, as the first of the recorder's run does.
    A run that was going before the recorder started does not count that time in the reading after its end.
    A run the recorder cuts short gets what was counted of it as its CPU.

  Each run's share is a row of the table `run_shares`:

  | Column | What it holds |
  |---|---|
  | `at` | The `at` of its reading |
  | `run` | The `id` of its run in `test_runs` |
  | `cpu` | The share of all cores' time its processes used, as `cpu_agents` counts it; in the reading after its end, the rest of its CPU |
  | `mem_mb` | The memory its processes held; in the reading after its end, the most it held at once |
