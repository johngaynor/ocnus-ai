# Hand-offs: `task log`

- **With no card, `task log` lists the space's cards.**
  `task log <space>` shows every card in the space that has hand-offs, newest first by its latest one, with where it stands (waiting on you, failed, the step it finished and the one that comes next, or merged once its pull requests have), for how long, and what its agents have used in all (see [Hand-offs: what each step used](usage-per-step.md)).
  A card with no hand-offs is not listed: `task ls` lists the cards in Linear.
  With `--json`, each card also has what the card list shows of it, among them `close`, whether its row in Agents has Close, and `closing`, whether a close waits for the card in herdr-core (see [Hand-offs: stuck and stopped agents](stuck-agents.md)).
  Among them too is its `below`, the card it is built on, which is the slice below a stacked slice and `null` for any other card, so that the card list can draw it under that card.
