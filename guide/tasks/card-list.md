# Tasks: the card list

On the `vibe` layout, the card list, at the top of the middle column, shows the cards of the space that is showing in two views.
Agents lists the cards that are running, those whose tab ocnus opened is open with their phase still going on, the ones that need you first: Stuck, then Permission, Approve? and Asking, then Merge?, then Working.
Each row has the card's parent, a bar for its eight steps, its status, how long it has been so and the tokens its agents have used.
Linear lists every open card under its parent card, with Start for a card not approved yet, Held and what it waits on for one that is held, and the rest as `task log` has them.
In Linear, a slice in a stack says under its title which slice it is built on, whether its pull request is in a stack on GitHub and whether a change below is on its way up, and the slice whose pull request can be merged now says so, in green (see [Tasks: stacking slices](stacking-slices.md)).
A click on a running card opens its agent on the right.
In Agents, a card in its write-up phase, or a research card, has Close once it is Stuck or its agent's turn has ended, as when it waits on your answer or your approval.
Close ends the agent's Claude session with `/exit` and closes the card's write-up tab, with `ocnus task close <space> <card> --detach` (see [Tasks: `task close`](task-close.md)), and changes nothing else.
It never ends an agent whose turn goes on: herdr-core waits for that turn to end, and the button reads Closing… until the tab has closed.
When ocnus cannot put the session away, a notification shows what it said, and the row stays.
It draws what `task ls` and `task log` give, and updates on its own.
See [herdr/guide/mods/card-list.md](../../herdr/guide/mods/card-list.md#the-card-list).
