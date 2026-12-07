# Tasks: `task events`

To follow how a card's steps went without reading code or scrolling a terminal, list what its agents did:

```sh
ocnus task events my-space ABC-122
```

It lists each step the card has been in, as `task log` times it, with what its agent did in it, oldest first: a line an event, with its time, its kind and one line of text.
`--step` lists one step alone, such as `--step review`, each time the card was in it, and `--json` gives the same as one line for programs.
Each kind's line says this much:

- An **edit** names the files the agent edited and how many, from the folder it works in.
  Edits made one after another, with no other event between them, are one event, which names each file once.
- A **test run**, a command that runs `ocnus tests run`, says how many cases passed and how many failed.
  When its output went to a file, or it ran in the background, they are read from the first command after it that names the file and printed them.
  While it is still going, or when its totals cannot be read, it has no totals, never 0.
- A **commit** gives its short hash and its subject, as git printed them.
- A **command**, any other command the agent ran, says what it was for, as the agent described it when it ran it, or the program it ran when it gave no description.
- A **question** is what the agent asked you in a `needs-human` hand-off.
- An **answer** is what you said to the agent in its tab.
  ocnus's first message to it, ocnus's watch waking it, and asking it for a brief are not answers.

The list never gives a file's contents or a diff, whether it would come from an edit, from a command's own text or from what a command printed: of what a command printed, it gives only a test run's totals and a commit's hash and subject.
Nor does it list the files an agent read, its calls to Linear or Claude Code's permission prompts.

It reads the transcripts Claude Code keeps of the sessions `task new` and `task build` record, so while an agent works, its step lists what it has done so far, and once the card has merged and its task is finished, the list is still given, for as long as Claude Code keeps the transcripts.
A step says `not recorded` when its agent's session was not recorded, as for a card from before ocnus recorded sessions or an agent in another harness, or when Claude Code no longer keeps the transcript.
It never shows such a step as one in which the agent did nothing: a step in which it did nothing that is listed says `nothing to list`.

## In detail

- **`task events` lists what a card's agents did, step by step.**

  ```sh
  ocnus task events <space> <card> [--step <step>] [--json]
  ```

  It reads three things and writes nothing: the card's steps, from the store through the view `task log` reads, its sessions, from the `sessions` table, and each session's transcript, the `<ID>.jsonl` Claude Code keeps for it, found as `task build --continue` finds it, with `jq`.
  A step is each time the card was in it, as `host report --card` has it: hand-offs of one step in a row, from the hand-off before the first to the last, the step under way running to now; `new` and `start` have none.
  An entry of a write-up session, a line of its transcript, goes in define, plan or breakdown, and one of a build session in refresh, build, review or pr, of the run the session started in: the first of those steps that ends at or after the entry's second, else the last.
  So the command that records a hand-off is in the step it ends, and the write-up agent's `task start` is under breakdown.
  A step is recorded when a transcript has an entry in it, and so is the step under way once the newest session of its phase has a transcript.
  The events are read from the main conversation, a subagent's left out: an edit is an `Edit` or `Write` call that worked; a test run a `Bash` call whose command, without its heredocs' bodies, runs `ocnus tests run`, with its totals from the last line it printed with `<n> passed`, and `<n> failed` from that line, or from the command after it, as above; a commit a `Bash` call that worked, runs `git commit` and printed git's own `[<branch> <hash>] <subject>` line or a `git log --oneline` line for it; a question an `ocnus task handoff` call that worked with `status: needs-human`, its `question:` line; an answer a prompt with `origin.kind` `human`, but for the transcript's first, one that starts `ocnus-merges:`, and `brief`; and a command any other `Bash` call, its `description`, or `Ran <program>` with none.
  In words it prints a line naming the card, then each step with its start, then its events, a line each, as above.
  `--json` prints one line, with `space`, `card` and `steps`, oldest first.
  A step has `run`, as in `task log --json`, `step`, `start` and `end`, in UTC as `task log --json` gives times, `open`, true for the step under way, `recorded`, and `events`: null when `recorded` is false, else a list, oldest first.
  An event has `at` and `clock`, as a row of `task log --json` has them, `kind`, one of `edit`, `test run`, `command`, `commit`, `question` and `answer`, and `text`, one line of at most 200 characters.
  An edit has `files`, each once, and `count`; a test run has `passed`, `failed` and `running`, true while it is still going, a total that is not known being null; a commit has `hash` and `subject`.
  A card with no hand-offs has `"steps": []` and exits 0, as `task log --json` does.
  A space that does not exist, a card that is not a card ID, a `--step` that is not define, plan, breakdown, refresh, build, review or pr, and an option it does not know are refused on stderr, with exit 1 and nothing on stdout.
  A worktree's copy of ocnus runs it, since it only reads.
