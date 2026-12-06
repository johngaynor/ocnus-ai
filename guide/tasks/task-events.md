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
  When its output went to a file, or it ran in the background, they are read from the first command after it that read the file and printed them.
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
See [herdr/guide/hand-offs/task-events.md](../../herdr/guide/hand-offs/task-events.md).
