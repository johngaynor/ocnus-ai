# Tasks

A task is one piece of work in a space, usually a Linear card.
Two commands make it, in this order: `task new`, then `task start`, which the write-up phase runs for you as soon as you approve the card: approving a card starts it.
A card you want to hold, leave unapproved.
A card that another card blocks waits by itself: `task start` holds it until every card that blocks it is done (see [Tasks: `task start`](task-start.md#holding-a-blocked-card)), and ocnus's watch starts it then (see [Tasks: the chain](the-chain.md)).
Two more, `task handoff` and `task log`, record and show how each step ended.
`task ls` lists the cards there are to start.
