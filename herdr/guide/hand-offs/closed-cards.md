# Hand-offs: cards closed before they are built

A card can end before its build phase, once you close it.
At define, plan or breakdown, you can tell the write-up agent that the card is done, as when other cards have built what it asks.
You can tell it to cancel the card instead, as when it is not wanted any more.
A card researched before its write-up ends the same way once you close it, or once you tell its agent to cancel it, at `research` or at a write-up step after it (see [Tasks: research before the write-up](../../../guide/tasks/research-cards.md)).

- **The step ends the card there.**
  The agent writes nothing more on the card and hands off `done` with `next: merged`, from the step it is at, with a summary that says you closed the card and why.
  Its block says how you closed it in its `closed:` line: `closed: done` when you said the card is done, or `closed: canceled` when you said to cancel it.
  `task log` shows that line under the end's row, and `--json` gives each step a `closed`, `"done"`, `"canceled"` or null.
  Nothing merged, so `task log` shows that end as `plan  done, then closed`, the card as closed, and its `word` as `Closed`, not `Merged`.
  The card stands on no step, so it is in no count of the Step counts, and it is not running, so it is not Stuck in Agents (see [Hand-offs: stuck and stopped agents](stuck-agents.md)).
  `ocnus usage` counts it among the week's cards, but not among the merged ones.
- **Recording the end moves the card to Done in Linear**, its team's first completed status, as a merge does, with `closed: done` or with no `closed:` line.
  With `closed: canceled` it moves the card to its team's first canceled status, such as Canceled, from whatever status it is in, and never to Done.
  With archiving on, it then archives the card and the other closed cards of the space's teams (see [Setting up a machine: archiving](../../../guide/setting-up/archiving.md)).
  When ocnus cannot move the card, as with a key that cannot write, or a team with no canceled status for a cancel, the end is recorded all the same, and the hand-off's flags say that the card was not moved, and why, so that `task log` shows it under the end's row.
  A cancel that cannot be made never moves the card to Done in its place.
  The agent tells you too, and the card stays where it is in Linear until you move it.
- **Its session is put away by itself.**
  `task handoff` starts `task close --write-up` for the card in herdr-core, detached, or `task close` for a researched card, as `task start` does once the build tab is open (see [Tasks: `task close`](../../../guide/tasks/task-close.md)).
  Once the agent's turn ends, its Claude session ends with `/exit` and its tab closes, so the agent says everything in the turn that records the end and runs nothing after it.
  A card closed during its write-up has no task, so nothing else is removed; a researched card's research task is thrown away before its tab closes.
- **Nothing more is recorded for it.**
  `task handoff` refuses any block for the card after its end, saying that the card is closed already.
- **Only such an end takes the `closed:` line.**
  `task handoff` refuses it, and records nothing, on any other block, such as pr's merge or a `needs-human` one, and with any value but `done` or `canceled`.
  A store made before the line has no column for it: `task log` reads it as it is, changing nothing, and the next hand-off recorded in it adds the column.
