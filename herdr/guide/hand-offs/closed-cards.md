# Hand-offs: cards closed before they are built

A card can end before its build phase, once you close it.
At define, plan or breakdown, you can tell the write-up agent that the card is done, as when other cards have built what it asks.
A research card ends the same way once you close it, at its one step, `research` (see [Research cards](../research-cards.md)).

- **The step ends the card there.**
  The agent writes nothing more on the card and hands off `done` with `next: merged`, from the step it is at, with a summary that says you closed the card and why.
  Nothing merged, so `task log` shows that end as `plan  done, then closed`, the card as closed, and its `word` as `Closed`, not `Merged`.
  The card stands on no step, so it is in no count of the Step counts, and it is not running, so it is not Stuck in Agents (see [Hand-offs: stuck and stopped agents](stuck-agents.md)).
  `ocnus usage` counts it among the week's cards, but not among the merged ones.
- **Recording the end moves the card to Done in Linear**, its team's first completed status, as a merge does.
  With archiving on, it then archives the card and the other closed cards of the space's teams (see [Archiving merged cards](../archiving-merged-cards.md)).
  When ocnus cannot move the card, as with a key that cannot write, the end is recorded all the same, and the hand-off's flags say that the card was not moved, and why, so that `task log` shows it under the end's row.
  The agent tells you too, and the card stays where it is in Linear until you move it.
- **Its session is put away by itself.**
  `task handoff` starts `task close --write-up` for the card in herdr-core, detached, as `task start` does once the build tab is open (see [Putting the write-up away](../putting-the-write-up-away.md)).
  Once the agent's turn ends, its Claude session ends with `/exit` and its tab closes, so the agent says everything in the turn that records the end and runs nothing after it.
  A card closed during its write-up has no task, so nothing else is removed; a research card's task is thrown away before its tab closes.
- **Nothing more is recorded for it.**
  `task handoff` refuses any block for the card after its end, saying that the card is closed already.
