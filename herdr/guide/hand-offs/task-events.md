# Hand-offs: `task events`

- **`task events` lists what a card's agents did, step by step.**

  ```sh
  ocnus task events <space> <card> [--step <step>] [--json]
  ```

  It reads three things and writes nothing: the card's steps, from the store through the view `task log` reads, its sessions, from the `sessions` table, and each session's transcript, the `<ID>.jsonl` Claude Code keeps for it, found as `task build --continue` finds it, with `jq`.
  A step is each time the card was in it, as `host report --card` has it: hand-offs of one step in a row, from the hand-off before the first to the last, the step under way running to now; `new` and `start` have none.
  An entry of a write-up session, a line of its transcript, goes in define, plan or breakdown, and one of a build session in refresh, build, review or pr, of the run the session started in: the first of those steps that ends at or after the entry's second, else the last.
  So the command that records a hand-off is in the step it ends, and the write-up agent's `task start` is under breakdown.
  A step is recorded when a transcript has an entry in it, and so is the step under way once the newest session of its phase has a transcript.
  The events are read from the main conversation, a subagent's left out: an edit is an `Edit` or `Write` call that worked; a test run a `Bash` call whose command, without its heredocs' bodies, runs `ocnus tests run`, with its totals from the last line it printed with `<n> passed`, and `<n> failed` from that line, or, when its output went to a file or it ran in the background, from the first command after it that names the file and printed such a line; a commit a `Bash` call that worked, runs `git commit` and printed git's own `[<branch> <hash>] <subject>` line or a `git log --oneline` line for it; a question an `ocnus task handoff` call that worked with `status: needs-human`, its `question:` line; an answer a prompt with `origin.kind` `human`, but for the transcript's first, one that starts `ocnus-merges:`, and `brief`; and a command any other `Bash` call, its `description`, or `Ran <program>` with none.
  `--step` gives one step alone, each time the card was in it.
  In words it prints a line naming the card, then each step with its start, then a line an event with its time, its kind and its text, or `not recorded`, or `nothing to list` for a recorded step with no event.
  `--json` prints one line, with `space`, `card` and `steps`, oldest first.
  A step has `run`, as in `task log --json`, `step`, `start` and `end`, in UTC as `task log --json` gives times, `open`, true for the step under way, `recorded`, and `events`: null when `recorded` is false, else a list, oldest first.
  An event has `at` and `clock`, as a row of `task log --json` has them, `kind`, one of `edit`, `test run`, `command`, `commit`, `question` and `answer`, and `text`, one line of at most 200 characters.
  An edit has `files`, each once, and `count`; a test run has `passed`, `failed` and `running`, true while it is still going, a total that is not known being null; a commit has `hash` and `subject`.
  A card with no hand-offs has `"steps": []` and exits 0, as `task log --json` does.
  A space that does not exist, a card that is not a card ID, a `--step` that is not define, plan, breakdown, refresh, build, review or pr, and an option it does not know are refused on stderr, with exit 1 and nothing on stdout.
  A worktree's copy of ocnus runs it, since it only reads.
