# Recording the host: each test run

- **Each test run.**
  The build phase's skills run every test command through `ocnus tests run`, whole suite or part, as in `ocnus tests run npm test`, in ocnus and in every other repo of a space.
  It runs the command as it is: its output goes straight through, it gets the stdin, and it exits as the command did.
  On macOS it keeps the Mac awake while the command runs, recorded or not (see [Tasks: keeping the Mac awake through a test run](../tasks/keeping-the-mac-awake.md)).
  While recording is on, with a card named and in one of the space's repos, it records the test run.
  Otherwise, or without `sqlite3`, `perl` or macOS's `time`, it runs the command and records nothing.
  - **Its card and repo.**
    `task build` names the card and the space to its agent, as `OCNUS_CARD` and `OCNUS_SPACE`, so that every command the agent runs has them; the env file cannot set them.
    The repo is the one whose git common dir the folder it runs in has, so a run in the task's worktree, in the repo's own checkout or in a worktree made to check a test on the default branch is that repo's, named by its folder.
  - **What it measures.**
    It runs the command under macOS's `time -l`, as a job, which says how long it took, to 0.01 s, the CPU it and everything it waited for used, and the largest process's peak memory, whatever the run's length, so a run between two readings is there too.
    While the job runs, `ps` every second adds up the memory of all its processes, and the most it held at once is the larger of that and time's peak.
    bash leaves Ctrl-C ignored in a job it starts, so `perl` puts it back, and the job stops as the command run alone would.
  - **The fingerprint of its command.**
    Before the job starts, `/usr/bin/shasum -a 256` hashes the command's arguments, each ended by a NUL, and the first 15 hex digits of the hash, as a number, are the run's `cmd`.
    The same arguments give the same number, and the command's text cannot be read back from it.
    It is all that is kept of the command line.
    `shasum` runs as part of watching the run, so its CPU is in the run's `watch_secs`; without it, `cmd` is empty and the run is still recorded.
  - **Its row** goes in the table `test_runs` as it starts, and gets its end and its figures when the job ends, or on Ctrl-C, `TERM` or a hangup, which go on to the command first.
    A run whose process has gone with no end, as after `kill -9`, is ended by the recorder at its next reading, as cut short, with the CPU the recorder counted of it as its CPU, or none when it counted none.
  - **A run sent to another machine**, with `OCNUS_TEST_ON` (see [Setting up a machine: test runs on another machine](../setting-up/test-runs-on-another-machine.md)), gets its row too, with the machine it ran on.
    It goes in as the run starts there, and gets its end and its seconds when it ends there or is stopped.
    It has no CPU, memory or fingerprint, since the run used the other machine's.
    The recorder gives it no share of a reading here, and when the `tests run` that sent it has gone with no end written, as after `kill -9`, ends it as cut short, with no CPU.
    The report sums such runs up apart from the repo's own (see [Recording the host: `host report`](host-report.md)).
    A run the other machine did not take, which never started there, has no row of that machine's: it runs here instead, and gets a row of its own, as a run here does.

  | Column | What it holds |
  |---|---|
  | `card`, `repo` | The card, as `LAB-150`, and the repo, by its folder's name |
  | `started`, `ended` | When it started and ended, in seconds since 1970; no end while it runs |
  | `secs` | How long it took, to 0.01 s |
  | `cpu_secs` | The CPU its command, and everything that command waited for, used; for a run cut short, what the recorder counted of it, and empty when it counted none |
  | `mem_mb` | The most memory its processes held at once |
  | `watch_secs` | The CPU watching it used, which counts as recording's own |
  | `pid` | Its job's process, by which the recorder tells a run that has gone |
  | `cut` | 1 when the recorder ended it, 0 otherwise |
  | `cmd` | The fingerprint of its command; empty in a run from before they were kept |
  | `machine` | The machine it was sent to and ran on; empty for a run here |
