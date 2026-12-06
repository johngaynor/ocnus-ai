# Hand-offs: `task log`

- **With no card, `task log` lists the space's cards.**
  `task log <space>` shows every card in the space that has hand-offs, newest first by its latest one, with where it stands (waiting on you, failed, the step it finished and the one that comes next, merged once its pull requests have, or closed once you closed it before it was built, as [Hand-offs: cards closed before they are built](closed-cards.md) says), for how long, and what its agents have used in all (see [Hand-offs: what each step used](usage-per-step.md)).
  A card with no hand-offs is not listed: `task ls` lists the cards in Linear.
  With `--json`, each card also has what the card list shows of it, among them `close`, whether its row in Agents has Close, and `closing`, whether a close waits for the card in herdr-core (see [Hand-offs: stuck and stopped agents](stuck-agents.md)).
  Among them too is its `below`, the card it is built on, which is the slice below a stacked slice and `null` for any other card, so that the card list can draw it under that card.
  `task log --all` lists every space's cards at once, each card's line starting with its space's name, and leaves out a space with none.
  With `--json` it prints one line, `{"spaces": [...]}`: each space's part is what `task log <space> --json` prints, with `"space"` put first in each card, or `{"space", "error"}` for a space that could not be read (see [Tasks: every space at once](../../../guide/tasks/every-space-at-once.md)).
