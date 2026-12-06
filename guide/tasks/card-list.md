# Tasks: the card list

On the `vibe` layout, the card list, at the top of the middle column, shows the cards of the space that is showing in two views.
Agents lists the cards that are running, those whose tab ocnus opened is open with their phase still going on, the ones that need you first: Stuck, then Permission, Approve? and Asking, then Merge?, then Working.
Each row has the card's parent, a bar for its eight steps, its status, how long it has been so and the tokens its agents have used.
A card built on another running card, as a stacked slice is on the slice below (see [Tasks: stacking slices](stacking-slices.md)), has its row under that card's, further right, so a stack stays together, where its most urgent card would be, and a card built on one that is not in Agents has a row of its own that names it, as `on LAB-297`.
Linear lists every open card under its parent card, with Start for a card not approved yet, Held and what it waits on for one that is held, and the rest as `task log` has them.
A click on a running card opens its agent on the right.
In Agents, a card has Close once it is Stuck or its agent's turn has ended, as when it waits on your answer or your approval, or on you to merge its pull requests, whether it is in its write-up phase, a research card or in its build phase.
Close ends the agent's Claude session with `/exit` and closes its tab, the card's write-up tab or, once the work has started, its task's tab, with `ocnus task close <space> <card> --detach` (see [Tasks: `task close`](task-close.md)), and changes nothing else: the task of a card in its build phase stays as it was, for `task finish` or for you.
It never ends an agent whose turn goes on: herdr-core waits for that turn to end, and the button reads Closing… until the tab has closed.
When ocnus cannot put the session away, a notification shows what it said, and the row stays.
It draws what `task ls` and `task log` give, and updates on its own.
See [herdr/guide/mods/card-list.md](../../herdr/guide/mods/card-list.md#the-card-list).
