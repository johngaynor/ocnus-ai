# The `steps` mod

The steps of the card whose tab is selected: what each did, how long it took, and how long it waited on you.
With no card's tab selected, the space's cards and where each stands.
When `task log` says what a card's agent is doing, that shows in place of where the card stands, and on a line after its steps.
It stands out when the agent is stuck or has stopped, but not when the agent waits on subagents it runs in the background, as `running ocnus-defects`, since the card is working then (see [Tasks: the subagent hooks](../../../guide/tasks/subagents.md)).
Nor does it stand out for checks still running, as `acme/api#7: checks running`, which are no stall, though a card waiting on you stands out as it always does.

## On the Dashboard

While the Dashboard shows, the list has every space's cards that have hand-offs, from `ocnus task log --all --json`, each space's under a line with its name, and leaves out a space that has none (see [The Dashboard](../the-dashboard.md)).
A click on a card shows its steps, which the panel reads with `ocnus task log <space> <card> --json` for the card's own space, and `‹ All cards` goes back to the list.
A space that could not be read has what `task log` said for it under its name.
